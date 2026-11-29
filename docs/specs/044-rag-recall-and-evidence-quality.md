# 044 — RAG 召回质量与证据质量

> **Status**: implemented, device-verified (2026-11-05)
> **Source**: [037-rag-retrieval-data-augmentation.md](./037-rag-retrieval-data-augmentation.md)（R2–R3 已落地，R5 未做）· [ADR-0018](../adr/0018-note-evidence-provenance.md) · [ADR-0021](../adr/0021-shared-read-port-implementation-in-common.md)
> **Files affected**: `common/src/main/ets/utils/NoteRetrievalQuery.ets` · `common/src/main/ets/ports/impl/NoteSearchRanking.ets` · `common/src/main/ets/ports/impl/RdbNoteSearchAdapter.ets` · `entry/src/main/ets/services/RagQueryPlan.ets` · `entry/src/main/ets/services/RagRetrievalService.ets` · `entry/src/main/ets/services/RagNoteEvidenceSearch.ets` · `agents/src/main/ets/evidence/NoteEvidenceService.ets` · `entry/src/main/ets/debug/DebugCaptureRunner.ets` · `entry/src/main/ets/entryability/EntryAbility.ets`
> **Test files**: `scripts/arkts-lint/tests/v7-rag-retrieval.test.mjs` · `scripts/arkts-lint/tests/rag-query-terms.test.mjs`（新）· `scripts/arkts-lint/tests/rag-ranking.test.mjs`（新）· `scripts/arkts-lint/tests/rag-eval.test.mjs`（新）

## 1. Why this ticket

2026-11-05 真机验证暴露出召回问题（review 文档 §25）：

| 查询 | 库里的笔记 | 结果 |
|---|---|---|
| `一加一等于几` | `一加一等于二` | 未命中 |
| `9+9 的加法计算怎么算` | `9+9 的加法计算` | 未命中 |
| `连续性` | `函数在一点连续的定义` | 命中 |

根因是**两条召回路径都拿用户整句做字面匹配**：

- [RagQueryPlan.ets](../../entry/src/main/ets/services/RagQueryPlan.ets) 在 ≥3 字时把整句送进 `note_fts MATCH ?`（trigram 短语匹配）；
- FTS 无命中后回退的 `note_query_rag`（[RdbNoteSearchAdapter.ets](../../common/src/main/ets/ports/impl/RdbNoteSearchAdapter.ets)）用 `instr(字段, 整句)`。

因此只要用户带了疑问词或语序不同，就必然未命中。037 的验收只覆盖了「能用」（`连续性` / `极限` 两条固定查询），没有覆盖召回率，也没有评测集，改参数无法判断好坏。

**本 spec 只解决词法召回与证据质量，不做向量检索。**

## 2. What we will build

### 2.1 查询归一与关键词拆分（纯函数）

新增 `common/src/main/ets/utils/QueryTerms.ets`：

```ts
export interface QueryTermPlan {
  raw: string;        // 原句（trim 后）
  terms: string[];    // 1..N 个关键词，按长度降序；去重
  normalized: string; // 全角转半角、小写、空白折叠后的原句
}

export function planQueryTerms(query: string): QueryTermPlan;
```

规则（确定性、无模型）：

1. 全角 → 半角；英文小写；连续空白折叠
2. 剥离疑问/语气尾巴：`怎么算`、`是多少`、`是什么`、`等于几`、`等于多少`、`怎么做`、`请问`、`帮我`、`一下`
3. 按标点与停用词切分：`的`、`了`、`吗`、`呢`、`和`、`与`、`把`、`这`、`那`、`个`
4. 保留数学片段（`9+9`、`x^2`、`3x+5`），不拆运算符
5. `terms` 长度 ≥1；若拆分后为空，回退为归一后的原句
6. 去重后按长度降序，最多 3 个词

### 2.2 FTS 召回：整句优先，词 OR 兜底

`RagQueryPlan` 产出的 plan 增加 `terms`，SQL 变成两段：

```
整句命中：WHERE note_fts MATCH ?                       -- 绑定 raw
词 OR：  WHERE note_fts MATCH '"t1" OR "t2" OR "t3"'   -- 绑定 terms
```

`RagRetrievalService.search` 先跑整句，`hits.length > 0` 直接返回（**已能命中的查询行为完全不变**）；否则跑词 OR。短词（<3 字，trigram 无法匹配）走现有 LIKE。

### 2.3 工具召回对齐

`RdbNoteSearchAdapter.search` 改为对每个 term 生成一组 `instr` 条件 OR：

```sql
(instr(lower(title), t1) > 0 OR instr(lower(content), t1) > 0 OR ...)
OR (instr(lower(title), t2) > 0 OR ...)
```

`NoteSearchRanking` 扩展打分：`score = Σ(字段权重 × 命中次数)`，并新增「命中词数」权重（`distinctTermBonus = 2`），避免 `计算` 这类泛词把无关笔记顶上来。原单 needle 入口保留，避免影响既有调用方。

### 2.4 证据打包与预算

`NoteEvidenceService.build` 现在固定取 topK 并拼接全部 context。改为按字符预算打包：

```ts
export interface NoteEvidenceOptions {
  topK?: number;
  maxContextChars?: number; // 默认 2400，替代隐式上限
}
```

- 按分数降序填充，超出预算截断并写 `reason='budget-truncated'`
- 同 noteId 只保留最高分片段（避免多 chunk 重复）
- 保持 `citations` 与 `contextText` 一一对应

### 2.5 引用覆盖率校验

_answer 里出现的 `[noteId=...]` 必须落在 citations 内_（现有 `sanitizeAnswer` 已删除非法引用）。增加一条可观测指标：

```
[RAG] citations=N answerRefs=M validRefs=K droppedRefs=D coverage=K/M
```

覆盖率低于阈值只记日志，不改变回答（P0 不阻断）。

### 2.6 召回评测集（Node + 真机）

- `scripts/rag-eval/queries.json`：20–30 条 `{query, expectNoteIds[], note}`，覆盖：短句、带疑问词、公式、同义词、无答案负样本
- `scripts/arkts-lint/tests/rag-eval.test.mjs`：对纯函数（归一 + 排序）跑离线断言；
- `entry` 新增 `e2e=ragEval` 探针：读取内置评测集，逐条调用 `NoteEvidenceService.build`，输出 `hit@1 / hit@5 / miss` 汇总，作为真机验收证据。

## 3. Public surface change

| 变更 | 影响 |
|---|---|
| `QueryTermPlan` / `planQueryTerms` 新增 | 纯新增，无破坏 |
| `RagQueryPlan.terms` 新增字段 | 仅 `RagRetrievalService` 消费 |
| `NoteEvidenceOptions.maxContextChars` 新增 | 可选，默认值保持现状语义 |
| `NoteSearchRanking` 新增加权函数 | 原函数保留，`NoteQueryTools` 行为不变 |
| `e2e=ragEval` 新探针 | 仅调试入口 |

不改变：`NoteEvidencePort` / `NoteSearchPort` 契约、A2A、conversation 图结构。

## 4. Migration (atomic commits)

1. **`feat(rag): 查询归一与关键词拆分`** — 新增 `QueryTerms` 纯函数 + 单测；不改调用方
2. **`feat(rag): 整句优先、词 OR 兜底的 FTS 召回`** — `RagQueryPlan` / `RagRetrievalService` 接线；既有命中路径不变
3. **`feat(rag): 工具召回与多词融合排序`** — `RdbNoteSearchAdapter` / `NoteSearchRanking`
4. **`feat(rag): 证据预算与引用覆盖率`** — `NoteEvidenceService` + 日志
5. **`test(rag): 召回评测集与 ragEval 真机探针`** — 评测数据 + 探针 + 汇总输出

每个提交独立可回滚；1–2 完成后即可真机验证收益，3–5 不阻塞。

## 5. Test plan (TDD)

| 对象 | 新增测试 | 验证内容 |
|---|---|---|
| `planQueryTerms` | 8 | 疑问词剥离、数学片段保留、空输入回退、去重、最多 3 词 |
| `RagQueryPlan` | 4 | 整句 SQL 与词 OR SQL 的绑定参数顺序；短词走 LIKE |
| `NoteSearchRanking` | 5 | 多词加权、命中词数加成、字段权重不变、稳定排序 |
| `NoteEvidenceService` | 3 | 预算截断、同 noteId 去重、citations 与 context 对齐 |
| `rag-eval` | 1 组 | 评测集离线断言（归一后至少命中 expectNoteIds 之一） |

真机：`node scripts/device-runner.mjs e2e ragEval --wait 120`，记录 `hit@1 / hit@5 / miss`。

## 6. Reversibility

**Low。** 全部是纯函数 + SQL 拼接，且新召回只在「整句未命中」时触发；已能命中的查询路径不变。回滚任一提交不影响数据（无 schema 变更）。

## 7. Acceptance criteria

- [x] `一加一等于几` → 命中 `一加一等于二`；`9+9 的加法计算怎么算` → 命中 `9+9 的加法计算`（真机 `rank=0`）
- [x] 既有查询（`连续性` / `极限`）结果不变，`citations=7 degraded=0` 不回归
- [x] 评测集 `hit@5 = 13/13`（≥ 0.85），负样本 `falsePositives=0`
- [x] `NoteEvidenceService` 在 `maxContextChars` 内打包，citations 与 context 对齐（单测 3 条）
- [x] `node scripts/agent-gate/index.mjs` PASS（1273 单测）
- [x] 真机 `e2e=ragEval`：`total=14 hit1=11 hit5=13 miss=0 falsePositives=0 skipped=0 ms=335`

## 11. 落地记录（2026-11-05）

| 切片 | 提交内容 | 关键文件 |
|---|---|---|
| R1 | `QueryTerms` 纯函数：全角归一、边界清洗复用、疑问尾巴剥离、`的/和/与/及` 作分隔符、单字噪声过滤 | `common/utils/QueryTerms.ets` |
| R2 | 整句优先 + 词 OR 兜底 + 短词 LIKE 二次兜底 | `entry/services/RagQueryPlan.ets` · `RagRetrievalService.ets` |
| R3 | 工具召回与 FTS 共用 query plan；多词加权排序（命中词数加成） | `common/ports/impl/RdbNoteSearchAdapter.ets` · `NoteSearchRanking.ets` |
| R4 | 证据字符预算（默认 2400）+ 引用覆盖率日志 | `NoteEvidenceService.ets` · `ConversationFormatting.ets` |
| R5 | 评测集 + `e2e=ragEval` 探针 + 离线契约测试（2026-11-10 已移除 100 条自建夹具，评测改走 `scripts/rag-lab` MathNet） | `entry/debug/RagEvalCases.ets` · `DebugCaptureRunner.ets` |

**真机结果**（设备 `3XTYD24C16203663`）：`hit@1 = 11/13`、`hit@5 = 13/13`、负样本零假阳性，耗时 335ms。原先失败的两条查询（带疑问词/语序不同）都排到第 1。

**未覆盖**：超长 query（>200 字）的词表截断策略、embedding 通道（037 R5）。

## 8. Out of scope

- 向量检索 / embedding 接入（037 R5，需先解决 embedding 来源，另立 spec）
- rerank 模型、LLM 查询改写（引入延迟与非确定性，与本 spec 的确定性定位冲突）
- 95 条「有 FTS 无 chunk」旧笔记回填（与向量通道一起做）
- 工具循环（041）的超时/容错/流式问题——单独处理，不混在本 spec

## 9. Open questions

- 停用词表是否需要覆盖数学语境里的 `计算` / `求` / `证明`（视评测集结果调整）
- 证据预算默认 2400 字符是否合适（当前实测 contextChars=1603，先留余量）
- 评测集的 `expectNoteIds` 如何随笔记更新维护（先手工维护，后续可生成）

## 10. Sequencing note

本 spec 是 037 的「召回质量」补篇，不依赖向量通道；完成后 041 的工具循环也能复用同一套 query plan，避免对话前置检索与工具检索继续分叉。

## 12. 后续切片：单个实际命中块（[#255](https://github.com/YunC-GCT/MindTrace/issues/255)）

- **排序仍按笔记**：向量通道保留最高分块的 `chunkId`、同一读取快照的笔记版本和块原文，作为附带信息穿过融合。RRF 候选与权重、重排、分数和阈值不变；词法已命中同一笔记时也保留该附带信息。
- **回取校验来源**：从现有读端口回取笔记；版本一致且正文包含索引命中的原文才能认作命中块。位置 ID 可随编辑复用，不足以验源。无法定位则取存活版本的正文开头并标为「降级摘录（未定位命中块）」，不混入旧块；无可用文本不造引用。向量异步生成后在写事务内重新核对源版本，旧任务不能覆写新版本的向量。
- **先做一次直接证据预算，再判定**：按融合顺序在完整 prompt 的字符预算内保留直接候选；首条仍超预算才截其原文。判定器和生成器使用同一份已预算的摘录，不再在判定适配器里单独裁候选或裁正文。现有采用策略及判定规则不变；图谱仍由已采用的笔记扩展，仅占用剩余预算，不挤掉已判定的直接证据。
- **可追溯**：用户仍使用同一 `noteId + version` 回看，块定位不进入公开引用格式。不改切块、 schema、外部服务或真实语料效果；多块与非向量定位分别由 #256、#257 处理。
- **测试（TDD）**：SQLite 固定夹具经生产检索、判定和回复服务，捕获实际模型请求；覆盖唯一答案在第 3 块、预算导致的裁剪、回取与向量写入竞态、融合排名不变。交付验证另跑总 gate、App 冒烟及共用链路的真机 A2A 冒烟。

### #255 本地验证记录（2026-11-29）

- 主机：`node --test scripts/arkts-lint/tests/rag-single-chunk.test.mjs` 使用 SQLite 和固定模型回包，检查判定及流式回复的请求内容；包括工具兜底的降级标记与空白摘录过滤。不是模型质量评测。
- 构建：`node scripts/build-hsp-hap.mjs` 完成 common / agents HSP、entry / cardservice HAP。仓库 `node scripts/agent-gate/index.mjs`：`RESULT: PASS`，单测 1371 通过、0 失败。
- 模拟器：`RagSingleChunkDevice`（Pura 90，固定向量，不调用外部 LLM），`Tests run: 1, Failure: 0, Error: 0, Pass: 1`。使用真实 RDB、证据组合根和流式回复提示词构造器；写入 3 个块，断言注入第 3 块而非首块；再写 v2，按原引用读回 v1。验证的是端上服务路径，不是 UI 点击或真实生成质量。
- 端测范围：全量 `entry@ohosTest assembleHap` 因既有旧测试引用已迁移的 `ConversationIdentity` / `ModelRouter` 等失败。本次在独立临时副本以仅导入本用例的 Hypium 入口构建测试包；未从仓库总入口移除任何用例。运行：`hdc shell aa test -b com.example.mindtrace -m entry_test -s unittest OpenHarmonyTestRunner -s class RagSingleChunkDevice -w 90`。
- 真机小艺 A2A：未验收；无物理设备时 `a2a_smoke.py` 返回 `ok: false`，无 `reply_text`。模拟器结果不代替真机结果。

## 13. 同篇多段与离线证据（#256、#257）

- #256：一篇笔记仍以最佳块投一次向量票。附带同样达到原检索门槛的其他块，逐块复核版本与原文；先保障各笔记的主证据，再按笔记排名、块相关度稳定补入能完整容纳的附加段。判定和生成共享最终摘录，引用不拆分。
- #257：在已召回笔记的当前正文上，用实际词面通道的查询词或实际命中的数学签名核对原文位置；无可靠位置仍显式降级，空证据不引用。不改变召回权重、切块或补建入口，不以小艺或真实模型效果作为本期验收。

**实现与验证经验（2026-11-29）**：同篇多块对 RRF 仍只投一票；在夹具中增减同篇命中块，直接对比另一篇的分数、顺序与有限预算内保留的主证据，而不仅仅比较引用条数。离线用例让已配置的向量请求实际失败，不以关闭开关代替断网；验证词面、等价算式、仅元数据命中、空集，以及经 `backfillMissing` 恢复后的再检索。工具已格式化的摘录不冒充原文，有读端口则从当前版本重新定位。已执行检索但无证据时，流式/最终答案均不放行伪造的笔记版本标记；未启动检索仍透传。

**复跑**：`node --test scripts/arkts-lint/tests/rag-single-chunk.test.mjs`（SQLite、确定性模型传输），`node scripts/agent-gate/index.mjs`，`node scripts/build-hsp-hap.mjs`。Pura 90 的独立 Hypium 单项沿用 §12 方法，新增多段及向量断开时词面命中断言，保留编辑后回看 v1；不等于全量端测、真实 BGE 质量或小艺 A2A 验收。

### 合并状态（2026-11-29）

#255 / #256 / #257 已合入本地 `develop` `2d94b9e0`（对应提交 `911fc145` / `c0768863` / `2abd5662`）；`origin/develop` 仍为 `b9781286`，未推送、未开 PR。2026-11-29 复跑 `agent-gate --all` 为 `PASS`（1395 通过、0 失败），`build-hsp-hap` 完成 common / agents HSP 与 entry / cardservice HAP。真机小艺 A2A 仍未验收；模拟器/端测结果不能替代真机。

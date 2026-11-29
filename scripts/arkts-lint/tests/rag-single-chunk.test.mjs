// 路径: scripts/arkts-lint/tests/rag-single-chunk.test.mjs
// 职责: #255 从真实 SQLite 检索到判定、回复模型输入及版本引用的行为契约。
import assert from 'node:assert/strict';
import { DatabaseSync } from 'node:sqlite';
import { test } from 'node:test';
import { loadNoteReviewEtsModule } from './note-review-ets-loader.mjs';

const ENTRY = 'entry/src/main/ets/services/';
const CHAT = 'agents/src/main/ets/chat/';
const QUERY = '解释紧致性';
const FIRST = '笔记开头背景'.repeat(100).slice(0, 400);
const SECOND = '第二块没有答案'.repeat(100).slice(0, 400);
const THIRD = '第三块原文：开覆盖存在有限子覆盖。' + '等价描述见此块后半段。'.repeat(11) + '尾部记号。';
const SUMMARY = '这是不含答案的笔记摘要';

function createFixture(t, hooks = {}) {
  const db = new DatabaseSync(':memory:');
  t.after(() => db.close());
  db.exec(`
    CREATE TABLE knowledge_unit (id TEXT PRIMARY KEY, version INTEGER, title TEXT, content TEXT,
      subject TEXT DEFAULT '', chapter TEXT DEFAULT '', summary TEXT, signature TEXT, updated_at INTEGER);
    CREATE TABLE rag_chunk (id TEXT PRIMARY KEY, unit_id TEXT, chunk_index INTEGER, title TEXT, content TEXT,
      content_hash TEXT DEFAULT '', token_count INTEGER DEFAULT 0, created_at INTEGER DEFAULT 0, updated_at INTEGER DEFAULT 0);
    CREATE TABLE rag_embedding (id TEXT PRIMARY KEY, chunk_id TEXT, provider TEXT, model TEXT,
      dimension INTEGER, metric TEXT, vector_json TEXT, created_at INTEGER, updated_at INTEGER);
    CREATE VIRTUAL TABLE note_fts USING fts5(title, content, unit_id UNINDEXED,
      subject UNINDEXED, chapter UNINDEXED, tokenize='trigram');
  `);
  db.prepare('INSERT INTO knowledge_unit (id,version,title,content,summary) VALUES (?,?,?,?,?)')
    .run('n1', 7, '解释紧致性', FIRST + SECOND + THIRD, SUMMARY);
  db.prepare('INSERT INTO note_fts VALUES (?,?,?,?,?)').run('解释紧致性', FIRST + SECOND + THIRD, 'n1', '', '');
  [FIRST, SECOND, THIRD].forEach((content, index) => {
    const id = `n1:c${index}`;
    db.prepare('INSERT INTO rag_chunk (id,unit_id,chunk_index,title,content) VALUES (?,?,?,?,?)')
      .run(id, 'n1', index, '解释紧致性', content);
    db.prepare('INSERT INTO rag_embedding VALUES (?,?,?,?,?,?,?,?,?)')
      .run(id, id, 'cloud', 'cloud:fixture', 2, 'cosine', index === 2 ? '[1,0]' : '[0,1]', 1, 1);
  });
  function resultSet(rows) {
    let cursor = -1;
    const cols = Object.keys(rows[0] ?? {});
    return {
      goToNextRow: () => ++cursor < rows.length,
      goToFirstRow: () => (cursor = 0) < rows.length,
      getColumnIndex: (col) => cols.indexOf(col),
      getString: (index) => String(rows[cursor][cols[index]] ?? ''),
      getLong: (index) => Number(rows[cursor][cols[index]] ?? 0),
      close() {},
    };
  }
  const store = {
    async querySql(sql, args, callback) {
      hooks.beforeRead?.(db, sql);
      const result = resultSet(db.prepare(sql).all(...args));
      if (callback) callback(null, result);
      else return result;
    },
    async executeSql(sql, args) { db.prepare(sql).run(...args); },
    async createTransaction({ transactionType }) {
      assert.equal(transactionType, 1, '校验和写回走同一立即写事务');
      db.exec('BEGIN IMMEDIATE');
      return {
        querySql: async (sql, args) => resultSet(db.prepare(sql).all(...args)),
        execute: async (sql, args) => db.prepare(sql).run(...args),
        commit: async () => db.exec('COMMIT'),
        rollback: async () => db.exec('ROLLBACK'),
      };
    },
  };
  const calls = [];
  const config = {
    isConfigured: async () => true,
    getEmbeddingModel: () => 'fixture',
    getEmbeddingEndpoint: () => 'http://fixture/v1',
    getEmbeddingApiKey: () => '',
  };
  class CaptureLlm {
    async call(request) {
      calls.push(request);
      if (request.stream) {
        request.onDelta({ type: 'text', delta: '紧致性的定义见 [noteId=n1 version=7]。' });
      }
      return { text: 'YES' };
    }
  }
  const network = { http: {
    RequestMethod: { POST: 'POST' }, HttpDataType: { STRING: 'STRING' },
    createHttp: () => ({
      async request(url, request) {
        assert.match(url, /\/embeddings$/);
        const { input } = JSON.parse(request.extraData);
        hooks.beforeEmbeddingResponse?.(db);
        return { responseCode: 200, result: JSON.stringify({ data: input.map((_, index) => ({
          index, embedding: hooks.embedding?.(input[index]) ?? [1, 0],
        })) }) };
      },
      destroy() {},
    }),
  } };
  const options = { cache: new Map(), mocks: {
    '@kit.ArkData': { relationalStore: { TransactionType: { IMMEDIATE: 1 } } }, '@kit.NetworkKit': network,
    common: { DatabaseHelper: { getStore: () => store }, ToolCatalog: { createReadOnlyRegistry: () => ({
      execute: async () => ({ ok: true, content: JSON.stringify({ hits: [] }) }),
    }) }, LlmClient: CaptureLlm, LlmConfig: { getInstance: () => config } },
  } };
  Object.assign(options.mocks.common, loadNoteReviewEtsModule('common/src/main/ets/utils/QueryTerms.ets', options));
  const load = (path) => loadNoteReviewEtsModule(path, options);
  const { RagNoteEvidenceSearch } = load(`${ENTRY}RagNoteEvidenceSearch.ets`);
  const { NoteEvidenceService } = load('agents/src/main/ets/evidence/NoteEvidenceService.ets');
  const { LlmEvidenceJudgeAdapter } = load(`${ENTRY}LlmEvidenceJudgeAdapter.ets`);
  const service = new NoteEvidenceService(new RagNoteEvidenceSearch(), {}, undefined, new LlmEvidenceJudgeAdapter());
  const answer = async (context, userContent = QUERY) => {
    const { IntentClassifier } = load(`${CHAT}IntentClassifier.ets`);
    const { ReplyService } = load(`${CHAT}ReplyService.ets`);
    const classifier = new IntentClassifier({});
    const result = await new ReplyService(classifier).stream({ userContent, evidenceContext: context.contextText,
      memoryContext: '', learnerProfileContext: '' }, () => {});
    return result.content;
  };
  return { db, store, calls, service, answer, load };
}

test('App 问答：只有第三块有答案，判定和生成收到同一块原文，并引用对应的笔记版本', async (t) => {
  const { calls, service, answer } = createFixture(t);
  const context = await service.build(QUERY, { graphMode: 'none' });
  const reply = await answer(context);
  const judgePrompt = calls.find((call) => !call.stream).messages.at(-1).content;
  const replyPrompt = calls.find((call) => call.stream).messages.map((message) => message.content).join('\n');
  assert.ok(judgePrompt.includes(THIRD), '判定收到第 3 块，包括 120 字以后的原文');
  assert.ok(replyPrompt.includes(THIRD), '生成收到相同的第 3 块');
  for (const prompt of [judgePrompt, replyPrompt]) {
    assert.ok(!prompt.includes(FIRST.slice(0, 35)) && !prompt.includes(SUMMARY));
  }
  assert.equal(context.citations[0].excerpt, THIRD);
  assert.equal(context.citations[0].version, 7);
  assert.match(service.sanitizeAnswer(context, reply), /\[noteId=n1 version=7\]/);
  assert.match(service.formatSources(context), /\[noteId=n1 version=7\]/);
});

function editThirdChunk(db) {
  const next = '新版的第三块：这是不同的内容。';
  db.prepare('UPDATE knowledge_unit SET version = 8, content = ? WHERE id = ?').run(FIRST + SECOND + next, 'n1');
  db.prepare('UPDATE rag_chunk SET content = ? WHERE id = ?').run(next, 'n1:c2');
  db.exec('DELETE FROM rag_embedding');
}

test('回取前编辑复用块 ID：旧块不会被注入新版引用，降级摘录明确标记', async (t) => {
  let edited = false;
  const { calls, service, answer } = createFixture(t, { beforeRead(db, sql) {
    if (!edited && sql.startsWith('SELECT id, title, version,')) {
      editThirdChunk(db);
      edited = true;
    }
  } });
  const context = await service.build(QUERY, { graphMode: 'none' });
  await answer(context);
  assert.ok(edited, '确实在向量检索与证据回取之间编辑');
  assert.strictEqual(context.citations[0].version, 8);
  assert.ok(!context.citations[0].matchedFields.includes('chunk'));
  for (const request of calls) {
    const prompt = request.messages.map((message) => message.content).join('\n');
    assert.ok(!prompt.includes(THIRD));
    assert.match(prompt, /降级摘录：未定位命中块/);
  }
  assert.match(service.formatSources(context), /\[noteId=n1 version=8\]/);
});

test('编辑后迟到的向量不能覆盖新版本已经入库的向量', async (t) => {
  let edited = false;
  const { store, load, db } = createFixture(t, { beforeEmbeddingResponse(db) {
    if (edited) return;
    edited = true;
    editThirdChunk(db);
    db.exec("INSERT INTO rag_embedding VALUES ('new', 'n1:c2', 'cloud', 'cloud:fixture', 2, 'cosine', '[0,1]', 2, 2)");
  } });
  const { NoteEmbeddingService } = load(`${ENTRY}NoteEmbeddingService.ets`);
  const written = await NoteEmbeddingService.embedUnit(store, 'n1');
  assert.equal(written, 0, '源版本变化时不写任何旧向量');
  const { n } = db.prepare("SELECT COUNT(*) AS n FROM rag_embedding WHERE id = 'new' AND vector_json = '[0,1]'").get();
  assert.equal(n, 1, '保留已经写入的新版向量');
});

test('首条命中块超过小预算时，判定与生成收到同一个截断后的原文前缀', async (t) => {
  const { db, calls, service, answer } = createFixture(t);
  // 夹具将第 3 块扩到索引最大块长，从而超过单条在 400 字总预算里的可用空间。
  const longThird = (THIRD + '预算外的补充信息'.repeat(40)).slice(0, 400);
  db.prepare("UPDATE rag_chunk SET content = ? WHERE id = 'n1:c2'").run(longThird);
  db.prepare("UPDATE knowledge_unit SET content = ? WHERE id = 'n1'").run(FIRST + SECOND + longThird);
  const context = await service.build(QUERY, { graphMode: 'none', maxContextChars: 400 });
  await answer(context);
  assert.equal(context.reason, 'budget-truncated');
  assert.ok(context.contextText.length <= 400);
  const excerpt = context.citations[0].excerpt;
  assert.ok(longThird.startsWith(excerpt) && excerpt.length > 120 && excerpt.length < 400);
  const judgeLine = calls.find((call) => !call.stream).messages.at(-1).content.split('\n笔记：\n')[1];
  assert.equal(judgeLine, `1. 解释紧致性：${excerpt}`);
  const replyPrompt = calls.find((call) => call.stream).messages.map((message) => message.content).join('\n');
  assert.ok(replyPrompt.includes(`摘录：${excerpt}\n`));
  assert.ok(!replyPrompt.includes(longThird));
});

test('同一候选集：词面和向量按笔记融合，额外命中块不加分、不改顺序', async (t) => {
  const { db, store, load } = createFixture(t);
  const { RagRetrievalService } = load(`${ENTRY}RagRetrievalService.ets`);
  // 并列的 FTS 文档 n1、n2，向量只命中 n1。让另一块也命中，不增加通道名次。
  db.exec(`INSERT INTO knowledge_unit SELECT 'n2', version, title, content, subject, chapter,
    summary, signature, updated_at FROM knowledge_unit WHERE id = 'n1';
    INSERT INTO note_fts SELECT title, content, 'n2', subject, chapter FROM note_fts WHERE unit_id = 'n1'`);
  const before = await RagRetrievalService.search(store, QUERY, 5);
  const scores = (hits) => Array.from(hits, (hit) => [hit.unitId, hit.score]);
  assert.deepEqual(scores(before), [['n1', 3 / 61 + 2 / 61 + 2 / 61], ['n2', 3 / 62 + 2 / 62]]);
  assert.equal(before[0].vectorMatch.chunkId, 'n1:c2');
  db.exec("UPDATE rag_embedding SET vector_json = '[1,0]', updated_at = 2 WHERE chunk_id = 'n1:c0'");
  const after = await RagRetrievalService.search(store, QUERY, 5);
  assert.deepEqual(scores(after), scores(before));
  assert.equal(after[0].vectorMatch.chunkId, 'n1:c0', '确实更换了获胜块');
});

test('工具兜底：无块定位的摘录显式降级，纯空白不产生引用', async () => {
  const hits = [{ noteId: 'a', version: 2, excerpt: '工具摘录' }, { noteId: 'b', version: 3, excerpt: '  ' }];
  const options = { cache: new Map(), mocks: { '@kit.ArkData': {}, '@kit.NetworkKit': {}, common: {
    DatabaseHelper: { getStore: () => null },
    ToolCatalog: { createReadOnlyRegistry: () => ({ execute: async () => ({ ok: true, content: JSON.stringify({ hits }) }) }) },
  } } };
  const { RagNoteEvidenceSearch } = loadNoteReviewEtsModule(`${ENTRY}RagNoteEvidenceSearch.ets`, options);
  const citations = await new RagNoteEvidenceSearch().search(QUERY, 3);
  assert.deepEqual(Array.from(citations, (c) => [c.noteId, c.version, c.excerpt]), [['a', 2, '【降级摘录：未定位命中块】工具摘录']]);
});

test('#256 同篇两段进入实际模型请求；小预算保主段，版本引用仍唯一', async (t) => {
  const { db, service, calls, answer } = createFixture(t);
  const other = ('另一个必要条件：对任意开覆盖取有限子集。' + '只在第二块出现。'.repeat(60)).slice(0, 400);
  db.prepare("UPDATE rag_chunk SET content=? WHERE id='n1:c1'").run(other);
  db.prepare("UPDATE knowledge_unit SET content=? WHERE id='n1'").run(FIRST + other + THIRD);
  db.exec("UPDATE rag_embedding SET vector_json='[0.8,0.6]' WHERE chunk_id='n1:c1'");
  for (const budget of [2400, 400, 400]) {
    calls.length = 0;
    const ctx = await service.build(QUERY, { graphMode: 'none', maxContextChars: budget });
    await answer(ctx);
    const expected = budget === 400 ? THIRD : THIRD + '\n…\n' + other;
    assert.equal(ctx.citations[0].excerpt, expected);
    assert.ok(ctx.contextText.length <= budget);
    assert.equal(calls.length, 2);
    for (const request of calls) {
      const prompt = request.messages.map(m => m.content).join('\n');
      assert.ok(prompt.includes(expected));
      assert.equal(prompt.includes(other.slice(0, 12)), budget !== 400);
      assert.ok(!prompt.includes(FIRST.slice(0, 20)));
    }
    assert.deepEqual(service.formatSources(ctx).match(/\[noteId=n1 version=7\]/g), ['[noteId=n1 version=7]']);
  }
});

function setOfflineNote(db, { title = '实验笔记', body, signature = '' }) {
  db.prepare("UPDATE knowledge_unit SET title=?, content=?, signature=? WHERE id='n1'").run(title, body, signature);
  db.exec('DELETE FROM note_fts');
  db.prepare("INSERT INTO note_fts VALUES (?,?,'n1','','')").run(title, body);
}

for (const [kind, query, original, signature] of [
  ['lexical', '谱半径的定义', '谱半径是全部特征值模长的最大值。', ''],
  ['signature', '两个二十一的和', '２个例子：21 ＋ 21 得四十二。', 'add(21,21)'],
]) {
  test(`#257 服务断开：${kind} 从后段取原文，不冒充向量命中`, async (t) => {
    let attempts = 0;
    const { db, service, answer, calls } = createFixture(t, { beforeEmbeddingResponse() { attempts++; throw Error('offline'); } });
    setOfflineNote(db, { body: FIRST + SECOND + original, signature });
    const ctx = await service.build(query, { graphMode: 'none' });
    assert.ok(attempts > 0);
    assert.equal(ctx.citations.length, 1);
    const c = ctx.citations[0];
    assert.deepEqual(Array.from(c.matchedFields), [kind]);
    assert.equal(c.version, 7);
    assert.ok(c.excerpt.includes(original));
    assert.ok(!c.excerpt.includes('降级') && !c.excerpt.includes(FIRST.slice(0, 40)));
    await answer(ctx, query);
    for (const call of calls) assert.ok(call.messages.some(m => m.content.includes(c.excerpt)));
    assert.match(service.formatSources(ctx), /\[noteId=n1 version=7\]/);
  });
}

test('#257 未定位就显式回退：签名只在元数据、正文是另一算式', async (t) => {
  const { db, service, calls, answer } = createFixture(t, { beforeEmbeddingResponse() { throw Error('offline'); } });
  setOfflineNote(db, { body: '这里只记录 13 × 8 的解法。', signature: 'add(21,21)' });
  const ctx = await service.build('两个二十一的和', { graphMode: 'none' });
  const c = ctx.citations[0];
  assert.equal(c.excerpt, '【降级摘录：未定位命中块】这里只记录 13 × 8 的解法。');
  assert.deepEqual(Array.from(c.matchedFields), ['content']);
  assert.equal(c.version, 7);
  await answer(ctx, '两个二十一的和');
  for (const call of calls) assert.ok(call.messages.some(m => m.content.includes(c.excerpt)));
});

test('#257 离线无候选不引用；恢复并走现有 backfillMissing 后可再定位向量块', async (t) => {
  let offline = true;
  let attempts = 0;
  const { db, store, service, load, answer, calls } = createFixture(t, {
    beforeEmbeddingResponse() { attempts++; if (offline) throw Error('offline'); },
    embedding(text) { return text.includes(THIRD) || text.includes('蓝鹊') ? [1, 0] : [0, 1]; },
  });
  db.exec("DELETE FROM rag_embedding WHERE chunk_id='n1:c2'");
  const none = await service.build('蓝鹊', { graphMode: 'none' });
  assert.ok(attempts > 0);
  assert.equal(none.reason, 'no-match');
  assert.equal(none.citations.length, 0);
  assert.equal(service.formatSources(none), '');
  assert.doesNotMatch(service.sanitizeAnswer(none, await answer(none, '蓝鹊')), /\[noteId=n1 version=7\]/);
  assert.ok(calls.every(c => c.stream));
  offline = false;
  const { NoteEmbeddingService } = load(`${ENTRY}NoteEmbeddingService.ets`);
  assert.equal(await NoteEmbeddingService.backfillMissing(store, 1), 3);
  const recovered = await service.build('蓝鹊', { graphMode: 'none' });
  assert.deepEqual(Array.from(recovered.citations[0].matchedFields), ['chunk']);
  assert.equal(recovered.citations[0].excerpt, THIRD);
});

test('#257 工具词面兜底按当前版本回取，而非将标准化工具摘录冒充原文', async () => {
  const hits = [{ noteId: 'a', version: 2, excerpt: '谷值 坐标', matchedFields: ['content'] },
    { noteId: 'gone', version: 1, excerpt: '已删除' }];
  const options = { cache: new Map(), mocks: { '@kit.ArkData': {}, '@kit.NetworkKit': {}, common: {
    DatabaseHelper: { getStore: () => null },
    ToolCatalog: { createReadOnlyRegistry: () => ({ execute: async () => ({ ok: true, content: JSON.stringify({ hits }) }) }) },
  } } };
  const { RagNoteEvidenceSearch } = loadNoteReviewEtsModule(`${ENTRY}RagNoteEvidenceSearch.ets`, options);
  const port = { listByIds: async () => [{ id: 'a', version: 2, title: '图像', content: FIRST + '谷值\n  坐标为负三。', summary: '' }] };
  const citations = await new RagNoteEvidenceSearch(port).search('谷值', 2);
  assert.equal(citations.length, 1);
  assert.deepEqual(Array.from(citations[0].matchedFields), ['lexical']);
  assert.ok(citations[0].excerpt.includes('谷值\n  坐标为负三。'));
});

test('#256 小预算保留两篇笔记的主证据，额外段落不能挤掉第二篇', async (t) => {
  const { db, service } = createFixture(t);
  db.exec(`INSERT INTO knowledge_unit (id,version,title,content,summary) VALUES ('n2',2,'紧致性','紧致性的独立旁证。','');
    INSERT INTO note_fts VALUES ('紧致性','紧致性的独立旁证。','n2','','')`);
  const run = () => service.build(QUERY, { graphMode: 'none', maxContextChars: 480 });
  const before = await run();
  assert.deepEqual(Array.from(before.citations, c => c.noteId), ['n1', 'n2']);
  db.exec("UPDATE rag_embedding SET vector_json='[0.8,0.6]',updated_at=2 WHERE chunk_id='n1:c1'");
  const after = await run();
  assert.deepEqual(Array.from(after.citations, c => [c.noteId,c.score,c.excerpt]),
    Array.from(before.citations, c => [c.noteId,c.score,c.excerpt]));
  assert.equal(after.contextText, before.contextText);
  assert.ok(after.contextText.length <= 480 && !after.contextText.includes(SECOND));
});

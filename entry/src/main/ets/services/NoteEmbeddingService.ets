/**
 * NoteEmbeddingService.ets — 笔记 chunk 向量的写入与补建
 *
 * 路径: entry/src/main/ets/services/NoteEmbeddingService.ets
 * 职责: 为笔记的每个 rag_chunk 计算「当前生效端口」的向量并写入 rag_embedding；
 *       提供缺失向量的批量补建（历史笔记、模型切换后重建）。
 * 依赖: @kit.ArkData、common（EmbeddingPort）、./EmbeddingRuntime、./NoteVectorIndex。
 *
 * 约束:
 *   - 模型来源由 EmbeddingRuntime 决定（云端稠密 / 词面），写库带 model 标识，
 *     检索只比较同标识向量；切换模型后旧向量由下一次补建覆盖；
 *   - 向量写入失败必须抛出，由 post-commit 记告警、由补建重试，不落半截数据；
 *   - 云端补建按笔记条数限量（每条笔记一次请求），避免一次跑完整个库。
 */
import { relationalStore } from '@kit.ArkData';
import type { EmbeddingPort, EmbeddingVector } from 'common';
import { EmbeddingRuntime } from './EmbeddingRuntime';
import { NoteVectorIndex } from './NoteVectorIndex';

const EMBEDDING_METRIC: string = 'cosine';
const BACKFILL_LEXICAL_LIMIT: number = 200;
const BACKFILL_CLOUD_LIMIT: number = 20;

interface ChunkRow {
  id: string;
  title: string;
  content: string;
  summary: string;
  noteVersion: number;
}

export class NoteEmbeddingService {
  /** 重建一条笔记全部 chunk 的向量；返回写入行数。 */
  static async embedUnit(store: relationalStore.RdbStore, unitId: string): Promise<number> {
    if (unitId.length === 0) {
      return 0;
    }
    const chunks: ChunkRow[] = await NoteEmbeddingService.queryChunks(store, unitId);
    if (chunks.length === 0) {
      return 0;
    }
    const port: EmbeddingPort = EmbeddingRuntime.active();
    const texts: string[] = [];
    for (let i = 0; i < chunks.length; i += 1) {
      texts.push(NoteEmbeddingService.buildEmbeddingText(
        chunks[i].title, chunks[i].summary, chunks[i].content));
    }
    const vectors: EmbeddingVector[] = await port.embed(texts);
    if (vectors.length !== chunks.length) {
      throw new Error('embedding count mismatch: chunks=' + chunks.length.toString()
        + ' vectors=' + vectors.length.toString());
    }
    return await NoteEmbeddingService.writeCurrentVectors(store, unitId, chunks, vectors);
  }

  /** 模型调用不持锁；回写时在同一写事务内校验版本、替换向量。 */
  private static async writeCurrentVectors(store: relationalStore.RdbStore, unitId: string,
    chunks: ChunkRow[], vectors: EmbeddingVector[]): Promise<number> {
    const transaction: relationalStore.Transaction = await store.createTransaction({
      transactionType: relationalStore.TransactionType.IMMEDIATE,
    });
    try {
      const current: boolean = await NoteEmbeddingService.isCurrentVersion(transaction, unitId, chunks[0].noteVersion);
      if (!current) {
        await transaction.rollback();
        return 0;
      }
      // 模型切换后不留下旧模型向量；整篇要么替换成功，要么不写。
      await transaction.execute(
        'DELETE FROM rag_embedding WHERE chunk_id IN (SELECT id FROM rag_chunk WHERE unit_id = ?)', [unitId]);
      const now: number = Date.now();
      for (let i = 0; i < chunks.length; i += 1) {
        const chunk: ChunkRow = chunks[i];
        const vector: EmbeddingVector = vectors[i];
        const rowId: string = chunk.id + ':' + vector.model;
        await transaction.execute(
          'INSERT OR REPLACE INTO rag_embedding '
            + '(id, chunk_id, provider, model, dimension, metric, vector_json, created_at, updated_at) '
            + 'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [rowId, chunk.id, vector.provider, vector.model, vector.values.length,
            EMBEDDING_METRIC, JSON.stringify(vector.values), now, now]);
      }
      await transaction.commit();
    } catch (error) {
      try {
        await transaction.rollback();
      } catch (rollbackError) {
        console.warn('embedding rollback failed: ' + (rollbackError as Error).message);
      }
      throw new Error('embedding write failed: ' + (error as Error).message);
    }
    NoteVectorIndex.invalidate();
    return chunks.length;
  }

  private static async isCurrentVersion(transaction: relationalStore.Transaction, unitId: string,
    expected: number): Promise<boolean> {
    const resultSet: relationalStore.ResultSet = await transaction.querySql(
      'SELECT version FROM knowledge_unit WHERE id = ?', [unitId]);
    try {
      return resultSet.goToFirstRow() && resultSet.getLong(resultSet.getColumnIndex('version')) === expected;
    } finally {
      resultSet.close();
    }
  }

  /** 补建缺失向量的笔记；按 unit 逐个重建，返回写入行数。 */
  static async backfillMissing(store: relationalStore.RdbStore, limit: number = 0): Promise<number> {
    const effectiveLimit: number = limit > 0
      ? limit
      : (EmbeddingRuntime.isDense() ? BACKFILL_CLOUD_LIMIT : BACKFILL_LEXICAL_LIMIT);
    const unitIds: string[] = await NoteEmbeddingService.queryMissingUnits(store, effectiveLimit);
    let written: number = 0;
    for (let i = 0; i < unitIds.length; i += 1) {
      try {
        written += await NoteEmbeddingService.embedUnit(store, unitIds[i]);
      } catch (error) {
        console.warn('embed unit failed id=' + unitIds[i] + ' err=' + (error as Error).message);
      }
    }
    return written;
  }

  /** 覆盖率诊断：应有多少 chunk、当前模型已建多少向量、缺多少笔记。 */
  static async coverage(store: relationalStore.RdbStore): Promise<string> {
    const model: string = EmbeddingRuntime.activeModel();
    let chunks: number = 0;
    let embedded: number = 0;
    let missingUnits: number = 0;
    try {
      chunks = await NoteEmbeddingService.count(store, 'SELECT COUNT(*) AS c FROM rag_chunk');
      embedded = await NoteEmbeddingService.count(store,
        'SELECT COUNT(*) AS c FROM rag_embedding WHERE model = ?', [model]);
      missingUnits = await NoteEmbeddingService.count(store,
        'SELECT COUNT(*) AS c FROM (SELECT c.unit_id FROM rag_chunk c '
          + 'LEFT JOIN rag_embedding e ON e.chunk_id = c.id AND e.model = ? '
          + 'WHERE e.id IS NULL GROUP BY c.unit_id)', [model]);
    } catch (error) {
      return 'vectorErr=' + (error as Error).message;
    }
    return 'model=' + model + ' ragChunks=' + chunks.toString() + ' vectors=' + embedded.toString()
      + ' missingUnits=' + missingUnits.toString();
  }

  /**
   * 向量文本：标题 ×2 + 正文（剥掉 markdown 标题行）。
   * 标题是主题最强的信号，但在 300-400 字正文里只出现一次会被稀释；
   * 近邻笔记（罗尔定理 / 柯西中值定理 / 拉格朗日中值定理）的区别几乎全在标题上。
   */
  private static buildEmbeddingText(title: string, summary: string, content: string): string {
    return title + '\n' + title + '\n' + NoteEmbeddingService.stripMarkdownHeadings(content);
  }

  private static stripMarkdownHeadings(text: string): string {
    return text.replace(/^#{1,6}[ \t].*$/gm, '').replace(/\n{3,}/g, '\n\n').trim();
  }

  private static async queryChunks(store: relationalStore.RdbStore, unitId: string): Promise<ChunkRow[]> {
    const rows: ChunkRow[] = [];
    let resultSet: relationalStore.ResultSet | undefined = undefined;
    try {
      resultSet = await store.querySql(
        'SELECT c.id AS id, c.title AS title, c.content AS content, k.summary AS summary, k.version AS note_version '
          + 'FROM rag_chunk c INNER JOIN knowledge_unit k ON k.id = c.unit_id '
          + 'WHERE c.unit_id = ? ORDER BY c.chunk_index ASC', [unitId]);
      while (resultSet.goToNextRow()) {
        rows.push({
          id: resultSet.getString(resultSet.getColumnIndex('id')),
          title: resultSet.getString(resultSet.getColumnIndex('title')),
          content: resultSet.getString(resultSet.getColumnIndex('content')),
          summary: resultSet.getString(resultSet.getColumnIndex('summary')),
          noteVersion: resultSet.getLong(resultSet.getColumnIndex('note_version')),
        });
      }
    } catch (error) {
      console.warn('embedding chunk query failed: ' + (error as Error).message);
    } finally {
      if (resultSet !== undefined) {
        resultSet.close();
      }
    }
    return rows;
  }

  private static async queryMissingUnits(store: relationalStore.RdbStore, limit: number): Promise<string[]> {
    const model: string = EmbeddingRuntime.activeModel();
    const unitIds: string[] = [];
    let resultSet: relationalStore.ResultSet | undefined = undefined;
    try {
      resultSet = await store.querySql(
        'SELECT c.unit_id AS unit_id FROM rag_chunk c '
          + 'LEFT JOIN rag_embedding e ON e.chunk_id = c.id AND e.model = ? '
          + 'WHERE e.id IS NULL GROUP BY c.unit_id LIMIT ?',
        [model, limit]);
      while (resultSet.goToNextRow()) {
        unitIds.push(resultSet.getString(resultSet.getColumnIndex('unit_id')));
      }
    } catch (error) {
      console.warn('embedding missing query failed: ' + (error as Error).message);
    } finally {
      if (resultSet !== undefined) {
        resultSet.close();
      }
    }
    return unitIds;
  }

  private static async count(store: relationalStore.RdbStore, sql: string,
    bindArgs: Array<string | number> = []): Promise<number> {
    let resultSet: relationalStore.ResultSet | undefined = undefined;
    try {
      resultSet = await store.querySql(sql, bindArgs);
      if (!resultSet.goToFirstRow()) {
        return 0;
      }
      return resultSet.getLong(resultSet.getColumnIndex('c'));
    } finally {
      if (resultSet !== undefined) {
        resultSet.close();
      }
    }
  }
}

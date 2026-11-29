/**
 * RagSingleChunkDevice.test.ets — 验证命中块进入回复提示词且引用可回看历史版本
 *
 * 路径: entry/src/ohosTest/ets/test/RagSingleChunkDevice.test.ets
 * 职责: 用端上 RDB 和生产组合根贯穿写入、检索、提示词、编辑和来源回看。
 * 依赖: Hypium、TestKit、NoteDao、EvidenceComposition、IntentClassifier。
 */
import { describe, expect, it, MockKit, when } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { DatabaseHelper, DifficultyLevel, EmbeddingPort, EmbeddingVector, KnowledgeUnit, ReviewStatus } from 'common';
import { IntentClassifier } from 'agents/src/main/ets/chat/IntentClassifier';
import { NoteDao } from '../../../main/ets/database/NoteDao';
import { EmbeddingRuntime } from '../../../main/ets/services/EmbeddingRuntime';
import { createNoteEvidenceService } from '../../../main/ets/services/EvidenceComposition';
import { NoteEmbeddingService } from '../../../main/ets/services/NoteEmbeddingService';
import { NoteVectorIndex } from '../../../main/ets/services/NoteVectorIndex';
import { NoteReviewSourceService } from '../../../main/ets/services/NoteReviewSourceService';

const THIRD: string = '本次实验的校验字为白榆。';
const SECOND: string = '辅助校准条件为雨后。';
const QUESTION: string = '仪器校准时该写哪个字';

class FixtureEmbedding implements EmbeddingPort {
  readonly provider: string = 'device-test';
  readonly model: string = 'fixture-rag-255';
  readonly dimension: number = 2;

  multi: boolean = false;
  offline: boolean = false;

  async isAvailable(): Promise<boolean> { return true; }

  async embed(texts: string[]): Promise<EmbeddingVector[]> {
    return texts.map((text: string): EmbeddingVector => {
      const vector = this.vector(text.includes(THIRD));
      if (this.multi && text.includes(SECOND)) { vector.values = [0.8, 0.6]; }
      return vector;
    });
  }

  async embedQuery(text: string): Promise<EmbeddingVector> {
    if (this.offline) { throw new Error('fixture offline'); }
    return this.vector(text === QUESTION);
  }

  private vector(match: boolean): EmbeddingVector {
    return { provider: this.provider, model: this.model, dimension: 2, values: match ? [1, 0] : [0, 1] };
  }
}

export default function ragSingleChunkDeviceTest(): void {
  describe('RagSingleChunkDevice', () => {
    it('injectsThirdChunkAndOpensCitedRevisionAfterEdit', 0, async () => {
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = delegator.getAppContext().createModuleContext('entry');
      const store = await DatabaseHelper.init(context);
      const dao = new NoteDao(store);
      const mocker = new MockKit();
      const now: number = Date.now();
      const original: string = '甲'.repeat(400) + SECOND.padEnd(400, '乙') + THIRD;
      const unit: KnowledgeUnit = {
        id: 'rag-device-255-' + now.toString(), title: '实验记录', content: original, summary: '无答案的摘要',
        tags: [], subject: '实验', category: '笔记', chapter: '', difficulty: DifficultyLevel.MEDIUM,
        source: 'manual', createdAt: now, updatedAt: now, reviewStatus: ReviewStatus.REVIEW,
        nextReviewAt: now, intervalDays: 1, easeFactor: 2.4, repetitions: 0, prerequisites: [], related: [],
        embedding: [], userId: 'fixture', version: 1,
      };
      await dao.createWithRevision(unit, '');
      try {
        const port = new FixtureEmbedding();
        when(mocker.mockFunc(EmbeddingRuntime, EmbeddingRuntime.active))().afterReturn(port);
        when(mocker.mockFunc(EmbeddingRuntime, EmbeddingRuntime.isDense))().afterReturn(true);
        expect(await NoteEmbeddingService.embedUnit(store, unit.id)).assertEqual(3);
        const evidence = await createNoteEvidenceService().build(QUESTION, { topK: 1, graphMode: 'none',
          policy: { mode: 'expansive', useJudge: false, allowNoEvidence: true } });
        expect(evidence.citations.length).assertEqual(1);
        const citation = evidence.citations[0];
        expect(citation.noteId).assertEqual(unit.id);
        expect(citation.version).assertEqual(1);
        expect(citation.excerpt).assertEqual(THIRD);
        const messages = new IntentClassifier().buildStreamingReplyMessages({ userContent: QUESTION,
          evidenceContext: evidence.contextText, memoryContext: '', learnerProfileContext: '' });
        const prompt: string = JSON.stringify(messages);
        expect(prompt.includes(THIRD)).assertTrue();
        expect(prompt.includes('甲甲')).assertFalse();
        port.multi = true;
        expect(await NoteEmbeddingService.embedUnit(store, unit.id)).assertEqual(3);
        const multi = await createNoteEvidenceService().build(QUESTION, { topK: 1, graphMode: 'none',
          policy: { mode: 'expansive', useJudge: false, allowNoEvidence: true } });
        expect(multi.citations.length).assertEqual(1);
        expect(multi.contextText.includes(THIRD)).assertTrue();
        expect(multi.contextText.includes(SECOND)).assertTrue();
        port.offline = true;
        const offline = await createNoteEvidenceService().build('辅助校准条件', { topK: 1, graphMode: 'none',
          policy: { mode: 'expansive', useJudge: false, allowNoEvidence: true } });
        expect(offline.citations[0].matchedFields[0]).assertEqual('lexical');
        expect(offline.citations[0].excerpt.includes(SECOND)).assertTrue();
        unit.content = '更新后的版本不再包含校验字';
        await dao.updateWithRevision(unit, 1, '');
        const source = await new NoteReviewSourceService().resolve(citation);
        expect(source.status).assertEqual('historical');
        expect(source.currentVersion).assertEqual(2);
        expect(source.content).assertEqual(original);
      } finally {
        mocker.clear(EmbeddingRuntime);
        NoteVectorIndex.invalidate();
        await dao.deleteById(unit.id);
        await store.executeSql('DELETE FROM note_revision WHERE note_id = ?', [unit.id]);
      }
    });
  });
}

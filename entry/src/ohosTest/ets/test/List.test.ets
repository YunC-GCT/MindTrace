/**
 * List.test.ets — 端上 Hypium 套件入口
 * 路径: entry/src/ohosTest/ets/test/List.test.ets
 * 职责: 注册设备验证与生成的跨模块用例，保留冷启动测试顺序。
 */
import ragSingleChunkDeviceTest from './RagSingleChunkDevice.test';
import abilityTest from './Ability.test';
import chatPersistenceCapabilityDeviceTest from './ChatPersistenceCapabilityDevice.test';
import entryTests from '../../../test/List.test';
// Prepare with: node scripts/prepare-knowledge-hypium.mjs
import agentsTests from '../generated-knowledge-tests/agents/List.test';
import commonTests from '../generated-knowledge-tests/common/List.test';

export default function testsuite() {
  abilityTest();
  chatPersistenceCapabilityDeviceTest();
  // NoteTools includes the cold-store gate: run before entry's real RDB context fixture.
  commonTests();
  agentsTests();
  entryTests();
  ragSingleChunkDeviceTest();
}

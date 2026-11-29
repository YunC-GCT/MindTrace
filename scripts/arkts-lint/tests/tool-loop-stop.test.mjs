// 路径: scripts/arkts-lint/tests/tool-loop-stop.test.mjs
// 职责: 通过两个真实 ToolLoop 入口验证预算、取消、截止与迟到副作用。
import assert from 'node:assert/strict';
import test from 'node:test';
import { loadNoteReviewEtsModule as load } from './note-review-ets-loader.mjs';
const { ToolLoop } = load('common/src/main/ets/tools/ToolLoop.ets', { mocks: {
  'common/src/main/ets/utils/logger.ets': { Logger: class { info() {} } },
} });
const { CancellationToken } = load('common/src/main/ets/llm/CancellationToken.ets');
const { ToolRegistry } = load('common/src/main/ets/tools/ToolRegistry.ets');
const call = id => ({ id, type: 'function', function: { name: 'probe', arguments: '{}' } });
function fixture(mode, respond, execute = async () => ({ ok: true, content: 'ok' })) {
  const requests = [], events = [], dispatches = [], registry = new ToolRegistry();
  registry.register({ name: 'probe', description: 'probe', parameters: {}, execute(...args) {
    dispatches.push(args); return execute(...args);
  } });
  const loop = new ToolLoop({ call(request) { requests.push(request); return respond(request, requests.length); } });
  return { requests, dispatches, events, run: options => loop[mode]([], registry, options, event => events.push(event.type)) };
}
for (const mode of ['run', 'runStreaming']) {
  test(`${mode}: final round refuses unusable tool; tool quota spans batches`, async () => {
    for (const [options, calls, expected] of [[{ maxSteps: 2 }, 1, 'TOOL_LOOP_MAX_STEPS'],
      [{ maxSteps: 4, maxToolCalls: 3 }, 2, 'TOOL_LOOP_MAX_CALLS']]) {
      const f = fixture(mode, async () => ({ toolCalls: Array.from({ length: calls }, (_, i) => call(String(i))) }));
      await assert.rejects(f.run(options), e => e.kind === expected);
      assert.equal(f.requests.length, 2); assert.equal(f.dispatches.length, calls);
      if (options.maxSteps === 2) assert.equal(f.requests[1].tools, undefined);
    }
  });
  test(`${mode}: cancellation during model stops transport; next run ignores old callbacks`, async () => {
    const first = Promise.withResolvers(), late = Promise.withResolvers(), token = new CancellationToken();
    const f = fixture(mode, async (req, n) => {
      if (n === 1) { first.resolve(req); return late.promise; }
      req.onDelta?.({ type: 'text', delta: 'new' }); return { text: 'new' };
    });
    const pending = f.run({ callOptions: { cancellationToken: token } });
    const old = await first.promise;
    token.cancel(); await assert.rejects(pending, e => e.code === 'CANCELLED');
    assert.ok(old.cancellationToken.isCancelled());
    assert.equal((await f.run({})).text, 'new');
    old.onDelta?.({ type: 'text', delta: 'late' }); late.resolve({ toolCalls: [call('old')] });
    await new Promise(resolve => setImmediate(resolve));
    assert.deepEqual(f.events, mode === 'run' ? [] : ['text']); assert.equal(f.dispatches.length, 0);
  });
  for (const stop of ['cancel', 'deadline']) {
    test(`${mode}: ${stop} while first tool is pending stops batch, ignores late result`, { timeout: 2500 }, async () => {
      const parent = new CancellationToken(), started = Promise.withResolvers(), late = Promise.withResolvers();
      const f = fixture(mode, async () => ({ toolCalls: [call('1'), call('2')] }), (_args, token) => {
        started.resolve(token); return late.promise;
      });
      const pending = f.run({ deadlineAt: Date.now() + (stop === 'deadline' ? 100 : 3000), callOptions: { cancellationToken: parent } });
      const token = await started.promise;
      if (stop === 'cancel') parent.cancel();
      try { await assert.rejects(pending, e => e.code === (stop === 'cancel' ? 'CANCELLED' : 'DEADLINE_EXCEEDED')); }
      finally { late.resolve({ ok: true, content: 'late' }); }
      f.requests[0].onDelta?.({ type: 'text', delta: 'late' });
      await new Promise(resolve => setImmediate(resolve));
      assert.ok(token.isCancelled()); assert.equal(parent.isCancelled(), stop === 'cancel');
      assert.equal(f.dispatches.length, 1); assert.equal(f.requests.length, 1);
      assert.deepEqual(f.events, mode === 'run' ? [] : ['tool_call']);
    });
  }
}

// 生产定时器走虚拟时钟：两次单工具超时不能把整轮截止从 t=10000 延到 t=16000。
for (const mode of ['run', 'runStreaming']) {
  test(`${mode}: single-tool timeout feeds the model without refreshing the run deadline`, async () => {
    let now = 1000, sequence = 0; const timers = new Map();
    const advance = async ms => {
      now += ms;
      for (const [id, task] of [...timers]) if (task.at <= now) { timers.delete(id); task.fn(); }
      await new Promise(resolve => setImmediate(resolve));
    };
    const { ToolLoop: ClockLoop } = load('common/src/main/ets/tools/ToolLoop.ets', { globals: {
      Date: class extends Date { static now() { return now; } },
      setTimeout(fn, ms) { timers.set(++sequence, { at: now + ms, fn }); return sequence; },
      clearTimeout(id) { timers.delete(id); },
    }, mocks: { 'common/src/main/ets/utils/logger.ets': { Logger: class { info() {} } } } });
    const registry = new ToolRegistry(); let tools = 0; const inputs = [];
    registry.register({ name: 'probe', description: '', parameters: {}, execute: () => { tools++; return new Promise(() => {}); } });
    const loop = new ClockLoop({ call: async req => { inputs.push(req.messages.map(m => m.content)); return { toolCalls: [call(String(inputs.length))] }; } });
    const stopped = assert.rejects(loop[mode]([], registry, { deadlineAt: now + 10000 }), e => e.code === 'DEADLINE_EXCEEDED');
    await advance(0); assert.equal(tools, 1);
    await advance(8000); assert.equal(tools, 2); assert.match(inputs[1].at(-1), /tool timeout/);
    await advance(2000); await stopped;
    assert.equal(inputs.length, 2); assert.equal(tools, 2); assert.equal(timers.size, 0);
  });
}

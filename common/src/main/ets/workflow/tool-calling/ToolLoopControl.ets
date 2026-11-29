/**
 * ToolLoopControl.ets — 单轮工具预算与停止信号
 * 路径: common/src/main/ets/workflow/tool-calling/ToolLoopControl.ets
 * 职责: 两种传输共享派发准入、绝对截止和在途取消；不持有模型、工具或 UI。
 * 依赖: CancellationToken / RunErrors / LlmTypes。
 */
import { CancellationToken } from '../../llm/CancellationToken';
import { LlmError } from '../../llm/LlmTypes';
import { DeadlineExceededError } from '../RunErrors';
import type { ToolLoopOptions } from './ToolCallingState';

export class ToolLoopControl {
  readonly token: CancellationToken = new CancellationToken();
  readonly maxSteps: number;
  private readonly parent?: CancellationToken;
  private readonly deadlineAt: number;
  private remaining: number;
  private expired: boolean = false;
  private closed: boolean = false;

  constructor(options?: ToolLoopOptions) {
    this.parent = options?.callOptions?.cancellationToken;
    const steps: number = options?.maxSteps ?? 4;
    const calls: number = options?.maxToolCalls ?? 8;
    this.maxSteps = Number.isFinite(steps) ? Math.floor(steps) : 0;
    this.remaining = Number.isFinite(calls) ? Math.max(0, Math.floor(calls)) : 0;
    const limit: number = Date.now() + 120000;
    this.deadlineAt = Math.min(limit, options?.deadlineAt ?? limit);
  }

  check(): void {
    this.parent?.throwIfCancelled();
    if (this.expired || !(Date.now() < this.deadlineAt)) { throw new DeadlineExceededError(); }
    this.token.throwIfCancelled();
  }

  active(): boolean {
    return !this.closed && !this.token.isCancelled() && !(this.parent?.isCancelled() ?? false) && Date.now() < this.deadlineAt;
  }

  offersTools(step: number): boolean { return step < this.maxSteps && this.remaining > 0; }

  reserve(step: number, count: number): void {
    this.check();
    if (step >= this.maxSteps) {
      throw new LlmError('tool loop exceeded maxSteps=' + this.maxSteps.toString(), 'TOOL_LOOP_MAX_STEPS');
    }
    if (count > this.remaining) { throw new LlmError('tool loop exceeded tool call budget', 'TOOL_LOOP_MAX_CALLS'); }
    this.remaining -= count;
  }

  /** 先安装停止监听再派发；忽略不支持取消的底层 Promise 的晚到结果。 */
  async execute<T>(operation: () => Promise<T>): Promise<T> {
    this.check();
    const detach: (() => void) | undefined = this.parent?.onCancel((): void => { this.token.cancel(); });
    let timer: number = 0;
    let off: () => void = (): void => {};
    const stop: Promise<T> = new Promise<T>((_resolve, reject): void => {
      off = this.token.onCancel((): void => {
        try { this.check(); } catch (e) { reject(e); }
      });
      timer = setTimeout((): void => { this.expired = true; this.token.cancel(); }, Math.max(0, this.deadlineAt - Date.now()));
    });
    try {
      const value: T = await Promise.race([stop, operation()]);
      this.check();
      return value;
    } catch (e) {
      this.check();
      return Promise.reject(e);
    } finally {
      this.closed = true;
      clearTimeout(timer);
      off();
      if (detach !== undefined) { detach(); }
    }
  }
}

import { ChatMessage, LlmCallOptions, LlmCallResult, LlmToolCall, LlmToolDefinition } from '../../llm/LlmTypes';

import type { ToolLoopControl } from './ToolLoopControl';

export type ToolCallingStep = 'START' | 'call_model' | 'execute_tools' | 'END';

export interface ToolLoopOptions {
  maxSteps?: number;
  maxToolCalls?: number;
  deadlineAt?: number;
  callOptions?: LlmCallOptions;
}

export interface ToolCallingState {
  messages: ChatMessage[];
  definitions: LlmToolDefinition[];
  callOptions?: LlmCallOptions;
  control: ToolLoopControl;
  maxSteps: number;
  stepCount: number;
  currentStep: ToolCallingStep;
  lastResult?: LlmCallResult;
  toolCalls?: LlmToolCall[];
}

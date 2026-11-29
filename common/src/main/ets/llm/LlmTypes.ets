// MindTrace - LLM 共享类型定义
// 位置: common/src/main/ets/llm/LlmTypes.ets
// 路径: common/src/main/ets/llm/LlmTypes.ets
// 职责: 定义 LLM 调用入参/出参、SSE 流式事件（含 tool_calls 增量）与工具调用 wire 类型。
// 责任: Z (Mavis)
// 创建: 2026-07-14 — 主 Agent 业务 LLM 调用基础设施
// 用途: LlmConfig + LlmClient 共享的类型,以及后续所有 agent 调 LLM 时的入参/出参
//
// 约束: ArkTS 1.1 严格语法
//   - 无 any / unknown
//   - 无 C 风格 for 循环
//   - 无 Record<string, T> 类型断言

import type { CancellationToken } from './CancellationToken';

// ==================== ChatMessage (单轮对话消息)====================
export interface ChatMessage {
  role: 'system' | 'user' | 'assistant' | 'tool';  // 'tool': 工具回喂消息 (spec 014)
  content: string;
  reasoning_content?: string;  // 推理模型
  tool_call_id?: string;       // role='tool' 时必填 (OpenAI 语义)
  tool_calls?: LlmToolCall[];  // assistant 消息携带的模型工具调用 (ToolLoop 回喂必需)
}

// ==================== LlmRequestBody (OpenAI 兼容请求体)====================
// 运行时 body 由 ModelRequestBuilder 的 FieldWrite 路径写入一个
// Record<string, Object> (thinking 可能是嵌套对象); 本接口保留为 wire 形状的
// 类型参考/文档, 字段名与 OpenAI 兼容端点一致。
export interface LlmRequestBody {
  model: string;
  messages: ChatMessage[];
  temperature?: number;
  top_p?: number;
  max_tokens: number;
  stream: boolean;
  response_format?: LlmResponseFormat;
  enable_thinking?: boolean;
  thinking?: LlmThinkingConfig;   // DeepSeek 思考模式配置
  reasoning_effort?: string;      // 思考强度: "low" | "high" | "max"
  tools?: LlmToolDefinition[];    // OpenAI 兼容 function-calling (spec 014, 可选 → 向后兼容)
  tool_choice?: string;           // Phase 1 仅 'auto' | 'none'
}

export interface LlmThinkingConfig {
  type: 'enabled' | 'disabled';
}

export interface LlmResponseFormat {
  type: 'json_object' | 'json_schema';
  json_schema?: LlmJsonSchema;
}

export interface LlmJsonSchema {
  name: string;
  strict: boolean;
  schema: Record<string, Object>;
}

// ==================== LlmResponse (OpenAI 兼容响应,只取常用字段)====================
export interface LlmResponseChoice {
  index: number;
  message: ChatMessage;
  finish_reason: string;
}

export interface LlmResponseUsage {
  prompt_tokens: number;
  completion_tokens: number;
  total_tokens: number;
}

export interface LlmResponse {
  id: string;
  object: string;
  created: number;
  model: string;
  choices: LlmResponseChoice[];
  usage?: LlmResponseUsage;
}

// ==================== LlmError (统一错误)====================
export type LlmErrorKind =
  | 'NO_API_KEY'        // 未配置 API key
  | 'NOT_INITIALIZED'   // LlmConfig 未 init
  | 'NETWORK_ERROR'     // 网络/HTTP 层失败
  | 'API_ERROR'         // API 返回非 2xx
  | 'PARSE_ERROR'       // 响应 JSON 解析失败
  | 'EMPTY_RESPONSE'    // 响应内容为空
  | 'TIMEOUT'           // 超时
  | 'STREAM_FAILED'     // 流式传输中断
  | 'PERSIST_ERROR'     // preferences 读写失败
  | 'NORMALIZE_KEYWORD_REJECTED' // LlmConfig 拒绝保留关键词
  | 'MODEL_SPEC_INCOMPLETE'     // ModelSpec 必填字段无合法值, 拒绝静默猜默认
  | 'TOOL_LOOP_MAX_CALLS'
  | 'TOOL_LOOP_MAX_STEPS'       // ToolLoop 超过 maxSteps (spec 014)
  | 'TOOL_REGISTRY_ERROR';      // ToolRegistry 重名/命名非法注册 (spec 014)

export class LlmError extends Error {
  public kind: LlmErrorKind;

  constructor(message: string, kind: LlmErrorKind) {
    super(message);
    this.kind = kind;
    this.name = 'LlmError';
  }
}

// ==================== LlmConfigInitResult (init 返回)====================
export interface LlmConfigInitResult {
  ok: boolean;
  message: string;
}

// ==================== LlmStreamChunk (SSE 流式响应增量)====================
// DeepSeek / OpenAI 兼容的 SSE chunk 格式
// 流式响应中每个 chunk 的 delta 字段是增量文本,而非完整消息
export interface LlmStreamToolCallFunction {
  name?: string;
  arguments?: string;
}

// SSE 里 tool_calls 按 index 分片到达：id/name 只在首片出现，arguments 逐片拼接。
export interface LlmStreamToolCallDelta {
  index?: number;
  id?: string;
  type?: string;
  function?: LlmStreamToolCallFunction;
}

export interface LlmStreamDelta {
  role?: 'assistant';
  content?: string | null;            // 正式回答的增量文本
  reasoning_content?: string | null;  // 思考模式的思维链增量文本
  tool_calls?: LlmStreamToolCallDelta[]; // 工具调用增量（流式工具循环）
}

export interface LlmStreamChoice {
  index: number;
  delta: LlmStreamDelta | null;
  finish_reason: string | null;
}

export interface LlmStreamChunk {
  id: string;
  object: string;              // "chat.completion.chunk"
  created: number;
  model: string;
  choices: LlmStreamChoice[];
  usage?: LlmResponseUsage;    // 仅 stream_options.include_usage 时在最后 chunk 有值
}

// ==================== StreamEvent (结构化流式事件, ADR-0015 / spec 019 #111)====================
export type StreamEventType = 'thinking' | 'text' | 'tool_call' | 'tool_result';

export interface StreamThinkingEvent {
  type: 'thinking';
  delta: string;
}

export interface StreamTextEvent {
  type: 'text';
  delta: string;
}

export interface StreamToolCallEvent {
  type: 'tool_call';
  delta: string;
  toolCallId?: string;
  toolName?: string;
  argumentsJson?: string;
  /** 同一轮多个 tool_calls 的分片序号。 */
  index?: number;
}

export interface StreamToolResultEvent {
  type: 'tool_result';
  delta: string;
  toolCallId?: string;
  toolName?: string;
  result?: string;
  ok?: boolean;
}

export type StreamEvent = StreamThinkingEvent | StreamTextEvent | StreamToolCallEvent | StreamToolResultEvent;

// 流式回调: 结构化事件对象;P0 emit thinking/text,tool_* 为后续工具过程预留
export type LlmStreamCallback = (event: StreamEvent) => void;

// ==================== LlmCallOptions (单次调用可选参数)====================
export interface LlmCallOptions {
  // 不指定则用 LlmConfig 的默认配置
  temperature?: number;
  maxTokens?: number;
  model?: string;
  timeoutMs?: number;
  responseFormat?: LlmResponseFormat;
  // 流式专用
  enableThinking?: boolean;    // 是否启用思考模式 (DeepSeek thinking: {type: "enabled"})
  cancellationToken?: CancellationToken;
}

// ==================== OpenAI 兼容 tool-calling wire 类型 (spec 014 / ADR-0012)====================
export interface LlmFunctionDefinition {
  name: string;                                   // ^[a-z][a-z0-9_]{0,63}$ (ToolRegistry 注册时校验)
  description: string;
  parameters: Record<string, Object>;             // JSON Schema 对象 (ArkTS 惯例, 同 LlmGuard)
}

export interface LlmToolDefinition {
  type: 'function';
  function: LlmFunctionDefinition;
}

// 响应侧: 模型发起的一次工具调用
export interface LlmFunctionCallNameArgs {
  name: string;
  arguments: string;                              // JSON 字符串
}

export interface LlmToolCall {
  id: string;
  type: 'function';
  function: LlmFunctionCallNameArgs;
}

// ==================== LlmCallRequest (统一调用入参, spec 005 / ADR-0004)====================
export interface LlmCallRequest {
  messages: ChatMessage[];
  // 流式开关: true 走 requestInStream SSE 适配路径, false (默认) 走 JSON request 适配路径
  stream?: boolean;
  // 流式事件回调 (字段名 onDelta 为兼容现有调用方,参数是结构化事件)
  onDelta?: LlmStreamCallback;
  // 以下不指定则用 LlmConfig 的默认配置
  temperature?: number;
  maxTokens?: number;
  model?: string;
  timeoutMs?: number;
  responseFormat?: LlmResponseFormat;
  // 思考开关 / 强度: 单次调用覆盖; 未给时用该型号的 ModelPreference,
  // 再回落到 ModelSpec 的 defaultEnabled / defaultLevel。
  enableThinking?: boolean;
  reasoningEffort?: string;
  // top_p: 只在该型号 sampling.topP.support='yes' 且条件成立时下发;
  // 没有调用方配置时不下发 (避免服务端默认被悄悄改掉)。
  topP?: number;
  tools?: LlmToolDefinition[];    // 透传 (spec 014)
  tool_choice?: string;           // 透传, Phase 1 仅 'auto' | 'none'
  cancellationToken?: CancellationToken;
}

// ==================== LlmCallResult (统一调用出参, spec 005 / ADR-0004)====================
export interface LlmCallResult {
  // stream=false 时为完整回复文本; stream=true 时为 undefined (内容经 onDelta 事件回调交付)
  text?: string;
  // 本次调用是否为流式
  streamed: boolean;
  // JSON 路径: 响应携带的模型工具调用 (extractToolCalls 填充; 无工具调用时缺省)
  toolCalls?: LlmToolCall[];
  usage?: LlmResponseUsage;
}

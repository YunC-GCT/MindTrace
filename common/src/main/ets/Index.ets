// common HSP - public API 入口
// 路径: common/src/main/ets/Index.ets
// 职责: 对外导出 common 的全部公共 API (值导出 + 类型导出)。
// W1 块 3: 暴露 Agent 业务所需的最小子集(Dispatcher 侧)

// ========== 设计 Token (颜色 / 尺寸 / 字号) ==========
export {
  MINT, MINT_DARK, MINT_LIGHT, MINT_GLOW, MINT_BORDER,
  PURPLE, PURPLE_DARK, PURPLE_LIGHT, PINK, PINK_LIGHT, AMBER,
  BG_DARK, BG_CARD,
  SUBJECT_COLORS, TYPE_COLORS,
  TEXT, TEXT_2, TEXT_3, TEXT_4,
  BORDER,
  S_1, S_2, S_3, S_4, S_5, S_6,
  R_SM, R_MD, R_LG, R_XL, R_2XL, R_FULL,
  F_XS, F_SM, F_BASE, F_MD, F_LG, F_XL, F_2XL, F_3XL,
  SCREEN_W, SCREEN_H,
  HEADER_H, FAB_SIZE, HERO_RING_SIZE, NOTE_ICON_SIZE, DOT_SIZE, AVATAR_SIZE, AI_SETTINGS_BTN_H, CAM_SHUTTER_OUTER, CAM_SHUTTER_INNER, CAM_BTN_SIZE, CAM_ALBUM_SIZE, CAM_CONFIRM_H,
  TAB_BAR_HEIGHT, TAB_ICON_SIZE, TAB_BTN_RADIUS, AI_BTN_SIZE, AI_ICON_SIZE,
  TAB_NAV_BG, TAB_NAV_ACTIVE, TAB_NAV_MUTED, TAB_NAV_BORDER,
  TAB_AI_BG, TAB_AI_BORDER, TAB_AI_INNER_BORDER,
  TAB_ROW_HEIGHT, TAB_CREST_HEIGHT, TAB_CREST_WIDTH, TAB_AI_SLOT_WIDTH,
  TAB_LABEL_HEIGHT, TAB_LABEL_GAP, TAB_BOTTOM_PADDING,
  DANGER, DANGER_BRIGHT, WARNING, SUCCESS,
  GLASS_8, GLASS_10, GLASS_14, CAM_OVERLAY_BG, CAM_PREVIEW_BG, CAM_MASK,
  OVERLAY_MASK, OVERLAY_MASK_SOLID,
  W_NORMAL, W_MEDIUM, W_SEMIBOLD, W_BOLD,
  LH_TIGHT, LH_BASE, LH_COMFORT, LH_LOOSE, LH_HEADING,
  SHADOW_FAB, SHADOW_GLOW_MINT, SHADOW_AI_BTN,
  DUR_INSTANT, DUR_FAST, DUR_BASE, DUR_SLOW, DUR_SLOWER, DUR_SLOWEST, DUR_BREATH,
} from './constants/ColorTokens';

// ========== 笔记类型词表（agents 与 entry 共用） ==========
export {
  NOTE_TYPE_ALL_KEY, NOTE_TYPE_KEYS, isKnownNoteType, noteTypeFilterKeys, normalizeNoteType,
} from './models/NoteTypeVocabulary';

// ========== Mock 笔记数据 (UI 开发期) ==========
export {
  NoteItem, NOTES, stripMD, recentDate,
} from './data/MockNotes';

// ========== Agent 共享类型 (Dispatcher 侧) ==========
export {
  KnowledgeUnit,
  ReviewRecord,
  KGNode,
  KGEdge,
} from './models/CommonTypes';
export type {
  KnowledgeRelationType,
  KnowledgeRelationSource,
  KnowledgeRelationStatus,
  KnowledgeRelation,
  RagChunk,
  RagEmbedding,
} from './models/KnowledgeGraphModels';
export {
  DifficultyLevel,
  ConfidenceLevel,
  ReviewStatus,
  IntentType,
  AgentTask,
  AgentResponse,
  ApiError,
} from './models/CommonTypes';

// ========== D1 拍照链类型 (Agent 业务) ==========
export {
  ClassificationInput,
  ClassificationResult,
  TruthFlag,
  TruthCheckResult,
  BranchRequest,
  CaptureSetRequest,
  CaptureSetPreview,
  CaptureSetProblem,
  CaptureSetItemResult,
  CaptureSetResult,
  ApiResponse,
  API_CODE,
  CLASSIFY_CONFIDENCE_THRESHOLD,
} from './models/CaptureChain';
export type {
  ApiCode,
  DispatchPayload,
  ImagePayload,
  TextPayload,
  FilePayload,
  NoteCategory,
  CaptureProvenance,
} from './models/CaptureChain';
// ========== ADR-0019：NoteCommand / NoteOutcome 契约 ==========
export { NOTE_CANCELLED_MESSAGE, isRetryableNoteErrorCode } from './models/NoteCommandModels';
export type {
  DegradedMarker,
  DispatchSource,
  NoteBatchOutcome,
  NoteCommand,
  NoteCommandKind,
  NoteOutcome,
  NoteOutcomeKind,
} from './models/NoteCommandModels';
export { captureProvenanceFromFragments } from './models/CaptureChain';
export type {
  NoteGenerationMode,
  SourceKind,
  NoteGenerationRoute,
  NoteGenerationStatus,
  NoteGenerationProgressPhase,
  NoteGenerationProgressState,
  NoteGenerationActivity,
  NoteGenerationProgressEvent,
  NoteGenerationProgressSink,
  DraftSectionState,
  SourceFragment,
  SourceBundle,
  NoteContextClarificationStatus,
  NoteTopicCandidate,
  NoteContextClarification,
  NoteGenerationRequirement,
  NoteGenerationRequest,
  NoteDraftSection,
  NoteDraftDocument,
  NoteGenerationIssue,
  ProcessIssue,
  NoteGenerationOutlineSection,
  NoteGenerationOutline,
  EvidenceItemType,
  EvidenceVerificationStatus,
  EvidenceProvenanceStatus,
  EvidenceAssertion,
  EvidenceCandidateSourceRef,
  NoteGenerationEvidenceCandidate,
  EvidenceSourceRef,
  EvidenceReferenceResolution,
  NoteGenerationEvidenceItem,
  NoteGenerationVerification,
  NoteGenerationEvidenceDecision,
  NoteGenerationStandardResult,
  NoteGenerationLedgerEntry,
  NoteGenerationLedger,
  NoteGenerationSegment,
  NoteGenerationDeepResult,
  NoteGenerationBudget,
  NoteGenerationCoverage,
  NoteGenerationCheckpointDecision,
  NoteGenerationProgress,
  NoteGenerationRun,
  NoteGenerationCheckpoint,
  NoteDraftReadyEvent,
  PreparedCandidate,
  NoteGenerationRecovery,
  NoteGenerationResult,
  NoteGenerationRepository,
  NoteGenerationCommitResult,
  NoteGenerationLifecycleEvent,
  NoteGenerationLifecycleLog,
  IncrementalSectionState,
  IncrementalDiffKind,
  IncrementalSection,
  IncrementalManifestSection,
  IncrementalManifest,
  IncrementalRequirement,
  IncrementalPlan,
  IncrementalPatch,
  IncrementalDiffItem,
  IncrementalMergeResult,
  IncrementalBase,
  IncrementalPatchResponse,
 } from './models/NoteGenerationModels';
export {
  NOTE_DRAFT_SCHEMA_VERSION,
  NOTE_DRAFT_JSON_SCHEMA,
  NOTE_OUTLINE_SCHEMA_VERSION,
  NOTE_EVIDENCE_SCHEMA_VERSION,
  NOTE_VERIFICATION_SCHEMA_VERSION,
  NOTE_OUTLINE_JSON_SCHEMA,
  NOTE_EVIDENCE_JSON_SCHEMA,
  NOTE_VERIFICATION_JSON_SCHEMA,
  NOTE_STANDARD_JSON_SCHEMA,
  buildNoteVerificationJsonSchema,
  defaultRequirement,
  selectLightRoute,
  selectGenerationRoute,
  lightBudget,
  standardBudget,
  deepBudget,
  segmentSourceBundle,
  buildDeepOutline,
  validateDeepOutline,
  sourceFingerprint,
  buildSourceId,
  stableSectionId,
  normalizeDraftSectionLabel,
  normalizeDraftDifficulty,
  validateSourceBundle,
  normalizeOutline,
  normalizeDraftCategory,
  normalizeDraftSummary,
  normalizeLightDraft,
  normalizeDeepSectionDraft,
  buildPipelineEvidence,
  normalizeEvidenceItems,
  resolveEvidenceSourceRef,
  validateDraftDocument,
  validateDraftShape,
  parseIncrementalSections,
  buildIncrementalManifest,
  detectIncrementalLocks,
  planIncrementalChange,
  mergeIncrementalPatches,
  renderIncrementalSections,
  buildJsonSchema,
  parseDirectStandardArtifacts,
  } from './models/NoteGenerationModels';
export { NoteGenerationArtifactValidator } from './models/NoteGenerationModels';

// ========== 统一日志 ==========
export {
  LogLevel,
  Logger,
  defaultLog,
  getLogger,
} from './utils/logger';

// ========== LLM 共享基础设施 (Z 2026-07-14, PR1 2026-09-06, PR2-T1 2026-09-07) ==========
//   LlmConfig:  单例, preferences 持久化 endpoint/model/temp/maxTokens/timeoutMs/EnableThinking/vendorId/customVendor,
//               API key 委托 ApiKeyVault (TEE + AES256-GCM 加密),
//               getEndpoint/getModel 按 vendorId 解析(PR2-T1: 5 厂商预设 + 自定义)
//   LlmClient:  OpenAI 兼容 HTTP 客户端, 所有 agent 统一调用
//   LlmError:   统一错误类型, 按 kind 分类(NO_API_KEY / NETWORK_ERROR / API_ERROR / ...)
//   LlmTypes:   ChatMessage / LlmCallRequest / LlmCallResult / LlmErrorKind
//   ApiKeyVault: 凭据 vault (@kit.AssetStoreKit, 兼容读取旧 preferences key)
//   providers:  5 厂商预设(DeepSeek / Tongyi / GLM / Kimi / Doubao) + findProvider 工厂
export { LlmConfig, DEFAULT_ENABLE_THINKING, DEFAULT_CONTEXT_WINDOW_TOKENS } from './llm/LlmConfig';
// 2026-10-25: 模型元信息(displayName/contextWindow/模态/source)的类型出口 — 仅类型, 无运行时依赖
// 2026-10-26: 模型选择(active_model)与按型号运行偏好(model_prefs)的类型出口
export type { ModelActiveSelection, ModelPreference, VendorModelMeta } from './llm/LlmConfig';
export { OnDeviceLlm, ON_DEVICE_MODEL_DIR, ON_DEVICE_MODEL_FILE } from './llm/OnDeviceLlm';
// LocalChatProvider：@kit.DataAugmentationKit 改为运行时懒加载，barrel 求值不再触碰受限 Kit
// （spec 033 §6 S2）。扩展进程即便 import 本 barrel 也不会初始化该 Kit。
export { LocalChatProvider } from './llm/LocalChatProvider';
export type { OnDeviceAvailability, OnDeviceReply } from './llm/OnDeviceLlm';
export { ApiKeyVault } from './security/ApiKeyVault';
export { LlmClient } from './llm/LlmClient';
// issue #226: 思考模式按模型能力适配 — toggle / always_on / unsupported / unverified
// 2026-10-26 模型规格分层: Listing(可发现清单) / ModelSpec(请求协议) 分开
export { resolveModelCapability, resolveCapabilities, supportsImageInput } from './llm/ModelCapabilities';
export type { ModelCapability, ThinkingMode } from './llm/ModelCapabilities';
export {
  capabilitySignal,
  capabilityHint,
  getProviderCatalog,
  getCatalogDefaultListing,
  getModelSpec,
  getBuiltinModelSpecs,
  isValidModelSpec,
  modelSpecKey,
  setModelSpecOverrides,
} from './llm/model-catalog';
export type {
  CapabilitySignal,
  EffortRequiredWhen,
  EffortSendWhen,
  EvidenceStatus,
  ModelEffortSpec,
  ModelFieldValue,
  ModelFieldWrite,
  ModelListing,
  ModelRequestSpec,
  ModelSamplingRule,
  ModelSamplingSpec,
  ModelSpec,
  ModelSpecEvidence,
  ModelSpecSource,
  ModelThinkingSpec,
  ProviderCatalog,
  SamplingSupport,
  SamplingWhen,
  ThinkingControl,
} from './llm/model-catalog';
export { applyFieldWrites, boundOutputTokens, planModelRequest, putField } from './llm/ModelRequestBuilder';
export type { ModelRequestPlan, ModelRequestSelection } from './llm/ModelRequestBuilder';
export { resolveModel } from './llm/model-resolver';
export type { ResolvedModel } from './llm/model-resolver';
export { discoverModels } from './llm/model-discovery';
export type { DiscoveryResult } from './llm/model-discovery';
export { CancellationToken } from './llm/CancellationToken';
export { LlmGuard } from './llm/LlmGuard';
export { JSON_ONLY_RULES, LATEX_GENERATION_RULES, buildGuardRetryMessage } from './llm/LlmOutputRules';
export { LlmError } from './llm/LlmTypes';
export { TRUNCATION_MARKER } from './llm/LlmResponseParser';
export { LlmErrorBodyFormatter } from './llm/LlmErrorBodyFormatter';
export { PROVIDERS, DEFAULT_VENDOR_ID, findProvider } from './llm/providers';
export type { ProviderConfig, CustomVendorConfig } from './llm/providers';
export type {
  ChatMessage,
  LlmCallOptions,
  LlmCallRequest,
  LlmCallResult,
  LlmErrorKind,
  LlmFunctionCallNameArgs,
  LlmFunctionDefinition,
  LlmToolCall,
  LlmToolDefinition,
  LlmResponseFormat,
  LlmJsonSchema,
  StreamEvent,
  StreamEventType,
  StreamThinkingEvent,
  StreamTextEvent,
  StreamToolCallEvent,
  StreamToolResultEvent,
} from './llm/LlmTypes';
export type {
  LlmGuardJsonCandidate,
  LlmGuardJsonExtractionResult,
  LlmGuardJsonOptions,
  LlmGuardJsonResult,
  LlmGuardValidationResult,
  LlmJsonValidator,
} from './llm/LlmGuard';
export type { LlmCaller } from './llm/LlmGuard';
export { ToolRegistry } from './tools/ToolRegistry';
export { ToolCatalog } from './tools/ToolCatalog';
export { ToolLoop } from './tools/ToolLoop';
export { StateGraph, StateGraphError } from './workflow/StateGraph';
export type { AgentTool, ToolResult } from './tools/ToolRegistry';
export type { StateGraphNode, StateGraphRoute, StateGraphHalt, StateGraphErrorKind } from './workflow/StateGraph';
// #243：RunContext 契约。StateGraph / CaptureGraph 已接（步骤 2/3），Dispatcher 走 DispatchOptions.runContext（步骤 4）。
export { RunBudget, createRunBudget } from './workflow/RunBudget';
export { CancellationError, DeadlineExceededError, isCancellationError, isDeadlineExceededError } from './workflow/RunErrors';
export { RunContext, createRootRunContext, createChildRunContext } from './workflow/RunContext';
export type { ToolLoopOptions } from './workflow/tool-calling/ToolCallingState';

// ========== OCR 端点配置 (2026-07-17 P0 修复) ==========
//   OcrConfig:  单例, preferences 持久化 endpoint + enabled, 真机部署改 IP
export { OcrConfig } from './ocr/OcrConfig';

// ========== OCR 能力端口 (issue #227 / spec 033) ==========
//   契约零 @kit 依赖; 实现在 entry (Kit 只允许在 UI 进程加载), 不进任何 barrel。
export { OcrRecognizerRegistry } from './capability/ocr/OcrRecognizer';
export type { OcrRecognizer, OcrTextResult } from './capability/ocr/OcrRecognizer';
export { ImageSearchIndexRegistry } from './capability/imagesearch/ImageSearchIndex';
export type { ImageSearchIndex, ImageSearchHit } from './capability/imagesearch/ImageSearchIndex';

// ========== 数据库 (持久化存储) ==========
export { DatabaseHelper } from './DatabaseHelper';

// ========== 学习计划模型 ==========
export { StudyPlanItem } from './models/StudyPlan';

// ========== 文件 URI / MIME 共享工具 ==========
export { mimeFromExtension, extFromUri, fileNameFromUri } from './utils/FileUriUtils';
export { uuid, shortId } from './utils/uuid';
export { LatexRiskNormalizer } from './utils/LatexRiskNormalizer';
export type {
  LatexRiskLevel,
  LatexRenderMode,
  LatexSegmentKind,
  RenderSegment,
  LatexRiskResult,
} from './utils/LatexRiskNormalizer';

// ========== MM-MD-v1 内容渲染协议 ==========
export { ContentProtocol } from './render/ContentProtocol';
export {
  ContentExcerptBuilder,
  NOTE_SUMMARY_MAX_LENGTH,
} from './render/ContentExcerptBuilder';
export type {
  ContentProtocolRisk,
  ContentValidationResult,
} from './render/ContentProtocol';

// ========== D4 Kit facade 接缝契约 (spec 013) ==========
//   只声明契约, 不 import @kit.*; 实现由 entry 层注入
export type {
  ReviewReminderRequest,
  ReminderFacade,
} from './kit/ReminderFacade';
export type {
  BackgroundTaskTag,
  BackgroundTaskFacade,
} from './kit/BackgroundTaskFacade';
export type {
  CardSnapshot,
  FormCardFacade,
} from './kit/FormCardFacade';
export { CardSnapshotBinding } from './kit/FormCardFacade';
export { CardSnapshotStore } from './kit/CardSnapshotStore';
export type { CardSnapshotLoadResult } from './kit/CardSnapshotStore';

// ========== v7 契约层切片 A (ADR-0019 / #238) ==========
//   纯契约 / 纯函数：零 @kit.* 依赖；CardSnapshotStore 的 Preferences 边界保持原样。
//   StudyPlanItem 与既有 models/StudyPlan 的 UI 类同名，这里改名为 StudyPlanPendingItem 导出。
export { NotePortError, NOTE_WRITE_ERROR_FAILED } from './ports/NoteWritePort';
export type {
  NoteWriteCommand,
  NoteWriteOutcome,
  NoteWritePort,
  NoteWriteSnapshot,
  NoteWriteStore,
} from './ports/NoteWritePort';
export { decideWrite } from './ports/NoteWriteDecisions';
export type { NoteSnapshot, WriteDecisionKind, WriteDecision } from './ports/NoteWriteDecisions';
export {
  CARD_SNAPSHOT_SCHEMA_VERSION,
  encodeCardSnapshot,
  decodeCardSnapshot,
} from './kit/CardSnapshotCodec';
export type { CardSnapshotEnvelope, CardSnapshotDecodeResult } from './kit/CardSnapshotCodec';
export {
  RunStoreError,
  RUN_STORE_ERROR_RUN_NOT_FOUND,
  RUN_STORE_ERROR_RUN_EXISTS,
  RUN_STORE_ERROR_INVALID_RUN,
  RUN_STORE_ERROR_FAILED,
  RUN_EVENTS_DEFAULT_LIMIT,
  RUN_EVENTS_MAX_LIMIT,
} from './ports/RunStore';
export type { RunEvent, RunRecord, RunStatus, RunStorePort, RunStoreStore } from './ports/RunStore';
export { NOTE_READ_ERROR_INVALID_QUERY, NOTE_READ_ERROR_READ_FAILED } from './ports/NoteReadPort';
export type {
  NoteDetail,
  NoteQuery,
  NoteReadPort,
  NoteReadStore,
  NoteSummary,
} from './ports/NoteReadPort';
// 只读实现跨 HAP 共享（ADR-0021）；写实现留在 entry，不经本 barrel 导出。
// 检索端口（ADR-0021）：正文/标签/全文命中归这里，读端口的 search 只匹配元数据。
export { NOTE_SEARCH_DEFAULT_TOP_K, NOTE_SEARCH_MAX_TOP_K } from './ports/NoteSearchPort';
export type { NoteSearchHit, NoteSearchPort, NoteSearchQuery } from './ports/NoteSearchPort';
// 复习读端口（ADR-0022 / #238）：只读投影，SM-2 属 review.plan 工具。
export {
  ReviewPortError,
  REVIEW_DUE_DEFAULT_LIMIT,
  REVIEW_DUE_MAX_LIMIT,
  REVIEW_READ_ERROR_INVALID_QUERY,
  REVIEW_READ_ERROR_READ_FAILED,
  REVIEW_WRITE_ERROR_ITEM_NOT_FOUND,
  REVIEW_WRITE_ERROR_INVALID_ITEM,
  REVIEW_WRITE_ERROR_OPERATION_REQUIRED,
  REVIEW_WRITE_ERROR_WRITE_FAILED,
} from './ports/ReviewPorts';
export type {
  ReviewItem,
  ReviewLogEntry,
  ReviewOperationRecord,
  ReviewReadPort,
  ReviewReadStore,
  ReviewWriteCommand,
  ReviewWriteOutcome,
  ReviewWritePort,
  ReviewWriteStore,
} from './ports/ReviewPorts';
export type { ArtifactDescriptor, ArtifactFileIo, ArtifactStorePort } from './ports/ArtifactStorePort';
export {
  StudyPlanError,
  STUDY_PLAN_ERROR_READ_FAILED,
  STUDY_PLAN_ERROR_OPERATION_REQUIRED,
  STUDY_PLAN_ERROR_INVALID_PLAN,
  STUDY_PLAN_ERROR_NOT_FOUND,
  STUDY_PLAN_ERROR_VERSION_CONFLICT,
  STUDY_PLAN_ERROR_WRITE_FAILED,
} from './ports/StudyPlanPorts';
export type {
  StudyPlanOperationRecord,
  StudyPlanPendingItem,
  StudyPlanReadPort,
  StudyPlanReadStore,
  StudyPlanRecord,
  StudyPlanWriteCommand,
  StudyPlanWriteOutcome,
  StudyPlanWritePort,
  StudyPlanWriteRecord,
  StudyPlanWriteStore,
} from './ports/StudyPlanPorts';

// ========== 业务 DTO（2026-11-03 由 entry/models 下沉，UI 与 :agent 双进程共用） ==========
export type {
  AgentJob, AgentJobEnqueueInput, AgentJobEnqueueResult,
  AgentJobKind, AgentJobPriority, AgentJobStatus,
} from './models/AgentJobModels';
export { agentJobPriorityRank, isTerminalAgentJobStatus, shouldRecoverAgentJob } from './models/AgentJobModels';

export type {
  AgentMemoryContext, AgentMemoryRecord, AgentMemoryType,
  ChatMessageRecord, ChatMessageWriteRequest, ChatRole,
  LearnerLevel, LearnerProfile,
  NoteGenerationContextBuildInput, NoteGenerationContextCandidate,
  NoteGenerationContextCandidateKind, NoteGenerationContextResult,
} from './models/AgentMemoryModels';

export type {
  ChatProjectionWriter, ConversationMessageSnapshot,
  ConversationSessionSnapshot, ConversationSnapshotRole,
} from './models/ConversationSnapshotModels';

export { KnowledgeUnitWriteError, KnowledgeUnitWriteErrorCode } from './models/KnowledgeUnitWriteModels';
export type {
  KnowledgeUnitPersistenceResult, KnowledgeUnitPostCommitEffect,
  KnowledgeUnitRevision, KnowledgeUnitWriteRepository, KnowledgeUnitWriteResult,
  NoteGenerationBaseProvider,
} from './models/KnowledgeUnitWriteModels';

export type {
  NoteEvidenceCitation, NoteEvidenceContext, NoteEvidenceRelation, NoteEvidenceRole,
} from './models/NoteEvidenceModels';

export {
  copyNoteEvidenceCitation, copyNoteEvidenceCitations, copyNoteReviewAnswer,
} from './models/NoteReviewModels';
export type {
  NoteReviewAnswer, NoteReviewFeedback, NoteReviewIntent,
  NoteReviewSourceResolver, NoteReviewSourceResult, NoteReviewSourceStatus,
  NoteReviewStatus,
} from './models/NoteReviewModels';

// ========== 知识星系与检索清洗（2026-11-03 纯算法上移） ==========
export {
  ChapterOrbit, GalaxyLink, PlanetNode, SubjectSystem,
} from './models/GalaxyModels';
export type { GalaxyLinkType } from './models/GalaxyModels';

export { NoteRetrievalQuery } from './utils/NoteRetrievalQuery';
export { stripCitationMarkers } from './utils/CitationText';
export type {
  NoteSimilarityCandidate, NoteSimilarityJudgePort,
  NoteSimilarityVerdict, NoteSimilarityVerdictKind,
} from './models/NoteSimilarityModels';
export { citationSnippet, markdownToPlainText, normalizeEscapedNewlines, stripEchoedEvidence } from './utils/AnswerTextSanitizer';
export { extractMathSignature, normalizeMathText } from './utils/MathSignature';
export {
  buildLexicalVector,
  cosineSimilarity,
  embeddingTokens,
  LEXICAL_DIMENSION,
  LEXICAL_EMBEDDING_MODEL,
  LEXICAL_EMBEDDING_PROVIDER,
  meanVector,
  subtractCentroid,
} from './utils/LexicalEmbedding';
export { fuseRrf, fuseRrfScored, RRF_DEFAULT_K } from './utils/RrfFusion';
export type { RrfChannel, RrfScored } from './utils/RrfFusion';
export {
  defaultEvidencePolicy,
  evidencePolicyFor,
} from './ports/EvidencePolicy';
export type { EvidenceMode, EvidencePolicy } from './ports/EvidencePolicy';
export type { NoteSuggestion, NoteSuggestionAction, NoteSuggestionKind } from './models/NoteSuggestionModels';
export type {
  EvidenceCandidateRef,
  EvidenceJudgePort,
  EvidenceJudgement,
} from './ports/EvidenceJudgePort';
export type { EmbeddingPort, EmbeddingVector } from './ports/EmbeddingPort';
export {
  BGE_ZH_QUERY_PREFIX,
  CLOUD_EMBEDDING_MODEL_PREFIX,
  CLOUD_EMBEDDING_PROVIDER,
  cloudEmbeddingModelId,
  embeddingQueryPrefix,
  isCloudEmbeddingModel,
} from './utils/EmbeddingModels';
export { mergeQueryTerms, normalizeQueryText, planQueryTerms } from './utils/QueryTerms';
export type { QueryTermPlan } from './utils/QueryTerms';

// ========== 对话与笔记纯规则（2026-11-03 由 entry/services 上移） ==========
export {
  PROFILE_GLOBAL_SCOPE_ID,
  ChatMessageIdPolicy, ConversationIdentityError, ConversationRunIdPolicy,
  ProfileScopePolicy, SessionIdPolicy,
  chatMessageIdPolicy, conversationRunIdPolicy, createConversationRunRef,
  requireConversationRunRef, sessionIdPolicy,
} from './utils/ConversationIdentity';
export type {
  ConversationIdentityErrorCode, ConversationIdentityKind,
  ConversationIdentitySource, ConversationRunRef,
} from './utils/ConversationIdentity';

// ========== 调试故障注入端口（2026-11-03） ==========
export type { DebugFault, DebugFaultSource } from './ports/DebugFaultPort';

// ========== 证据链端口（2026-11-03） ==========
export type {
  NoteEvidenceCitationRef,
  NoteEvidencePort,
  NoteEvidenceStreamFilterPort,
} from './ports/NoteEvidencePort';
export type { CitationVersionRef, NoteEvidenceOptions } from './models/NoteEvidenceModels';
export type {
  NoteEvidenceCandidate, NoteEvidenceSearchPort, NoteGraphNeighborhood, NoteGraphNode, NoteGraphPort,
} from './ports/NoteEvidenceDataPorts';

// ========== 复习链端口（2026-11-03） ==========
export type { NoteReviewPort } from './ports/NoteReviewPort';
export type {
  NoteReviewFinalization,
  NoteReviewPlan,
  NoteReviewPlanKind,
} from './models/NoteReviewModels';

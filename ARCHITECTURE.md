# AIHackerHouse Architecture

## Product Direction

AIHackerHouse is a local-only macOS Swift/SwiftUI prototype for visual knowledge capture. The MVP prioritizes a stable end-to-end path: real three-finger double-tap on the trackpad, full-screen capture of the display containing the pointer, a lightweight user remark, Qwen3.6 VLM analysis, local result persistence, and a medium-complexity desktop pet that reacts to capture and analysis states while gaining experience from successful analyses.

## Runtime Constraints

- The app is not intended for App Store distribution.
- Private macOS APIs are acceptable for local prototype input detection.
- Secrets must not be hardcoded, logged, or committed.
- Local configuration is read from `.aihackerhouse.local.json` at the repository root or app working directory.
- Runtime data is stored locally as compressed screenshots plus analysis JSON.

## Directory Layout

```text
AIHackerHouse/
  App/
    AppState.swift
    AppNotifications.swift
  Models/
    CaptureModels.swift
    PetModels.swift
  Services/
    Agent/
      AgentCaptureTools.swift
      AgentExportService.swift
      OpenClawAgentService.swift
    AI/
      QwenVisionService.swift
    Capture/
      ScreenCaptureService.swift
      ImageCompressionService.swift
    Config/
      LocalConfigService.swift
    History/
      CaptureHistoryService.swift
    Input/
      InputMonitor.swift
    Pipeline/
      CapturePipelineController.swift
    Pet/
      PetStateManager.swift
  Views/
    Capture/
      CaptureRemarkWindow.swift
      CaptureResultView.swift
    Pet/
      PetTextDragWindow.swift
      PetWindowController.swift
      PetView.swift
    Settings/
      SettingsView.swift
  Utilities/
    Logger.swift
```

## Core Flow

1. `InputMonitor` detects a three-finger double-tap through the local prototype input layer.
2. `AppState` starts `CapturePipelineController.beginCapture()`.
3. `ScreenCaptureService` captures the full display containing the pointer.
4. `CaptureRemarkWindow` asks for an optional short remark.
5. `ImageCompressionService` creates a compressed JPEG for VLM upload and local history.
6. `QwenVisionService` sends text plus image data URL to DashScope OpenAI-compatible chat completions using `qwen3.6-plus`.
7. The service asks for both natural-language summary and structured JSON fields, including `webURL` when a readable webpage URL is visible in the screenshot.
8. `CaptureHistoryService` persists compressed image and analysis result locally.
9. `PetStateManager` publishes pet state changes for capture, thinking, success, and error.

## Pet Flow

The Pet tab is backed by `PetStateManager`.

1. `ContentView` renders the active pet avatar from the existing SVG sprite infrastructure.
2. `PetStateManager` stores local pet level and experience in `UserDefaults`.
3. Each successful screenshot analysis calls `PetStateManager.awardCaptureExperience()`.
4. The pet gains 25 EXP per successful analysis.
5. When current EXP reaches the level threshold, remaining EXP rolls over and the pet level increases.
6. Friend ranking data is kept local in `PetStateManager.friendRanks` and sorted by level for display.

## Agent Flow

The Agent tab is backed by `OpenClawAgentService`.

1. The UI sends the user prompt from `ContentView`.
2. `OpenClawAgentService` first invokes the local OpenClaw runtime through the `openclaw agent --message ...` CLI boundary.
3. The prompt includes recent local capture history as context.
4. If the OpenClaw CLI/runtime is unavailable, the service falls back to DashScope's OpenAI-compatible chat completions endpoint with `qwen3.6-plus`.
5. The agent can request app-local screenshot operations by emitting an `aihackerhouse-tools` JSON block.
6. `AgentCaptureTools` executes supported tools against `CaptureHistoryService` and returns tool results to the conversation.
7. The service keeps all conversation state in memory for the local prototype.

This project does not vendor OpenClaw source code. OpenClaw is treated as an external local runtime/daemon installed by the user, while the Swift app owns the macOS UI, screenshot history, and fallback Qwen integration.

Supported app-local Agent tools:

- `list_captures`: read recent screenshot analyses.
- `search_captures`: search title, summary, tags, actions, and user remark.
- `update_capture_analysis`: update title, summary, tags, and actions for one screenshot.
- `delete_capture`: delete one history item and its compressed local image.

## Agent Export Flow

The Agent tab includes a dedicated export module backed by `AgentExportService`.

1. The user chooses either NotebookLM or Obsidian export and enters a topic.
2. `AgentExportService` loads all local `CaptureHistoryItem` records.
3. The service calls DashScope's OpenAI-compatible chat completions endpoint with `qwen3.6-plus` to semantically select relevant screenshot analyses.
4. The UI shows a preview list containing matched analyses, relevance scores, and selection reasons.
5. After user confirmation, the app opens a local directory picker.
6. NotebookLM export writes a single Markdown source pack optimized for upload as one source.
7. Obsidian export writes a local folder containing an index note, topic hub, tag nodes, concept nodes, and linked capture notes using Obsidian wiki links.
8. Capture notes link back to the topic hub, export index, tag nodes, concept nodes, and semantically related captures to form an Obsidian knowledge graph.

## Security Rules

- `.aihackerhouse.local.json` is ignored by Git.
- API keys are never printed.
- Agent requests use the same local ignored config file for Qwen fallback credentials.
- Agent tools can mutate local history only through `CaptureHistoryService`; they do not receive raw API keys.
- Request logging must redact authorization headers and image payloads.
- Screenshots are saved only after compression.
- The UI must make local-only storage visible to the user.

## macOS Permissions

- Screen Recording permission is required for screenshot capture.
- Accessibility/Input Monitoring may be required depending on the input detection implementation.
- App Sandbox is disabled for the local prototype target to allow local file config and private API experimentation.

## MVP Scope

### Included

- Real three-finger double-tap path using private API where needed.
- Fallback keyboard trigger for debugging.
- Mouse-screen full screenshot.
- Lightweight remark window.
- Qwen3.6 VLM natural-language and structured output.
- Local compressed screenshot and result history.
- Medium desktop pet: always-on-top window, draggable, edge attach behavior, and state feedback.

### Deferred

- App Store-safe gesture alternative as the primary path.
- Full Agent tool runtime.
- Complex SVG pet animation and precise alpha hit-mask mouse passthrough.
- Cloud sync or multi-device history.

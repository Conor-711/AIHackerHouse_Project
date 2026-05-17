# S 项目 Handoff：桌面宠物、触控板截屏、OpenClaw 风格 Agent、宠物拖拽出窗口

## 1. 项目定位

`S` 是一个 macOS Swift/SwiftUI 桌面知识捕捉与 Agent 应用。核心体验是：用户在任意桌面场景中通过快捷手势截屏，系统将截图与用户备注分析为结构化 Atom/笔记；桌面宠物常驻屏幕边缘，在捕捉、洞察、主动任务、朋友推荐等事件发生时以动画方式参与交互；Agent 页面提供基于本地知识库的工具调用、整理、生成与研究能力。

当前实现以 AppKit + SwiftUI 为主：

- App 生命周期入口：`S/App/AI_Navigator_App.swift`
- 全局状态与输入绑定：`S/App/AppState.swift`
- 截屏与知识流水线：`S/Services/Capture/ScreenCaptureService.swift`、`S/Services/KnowledgeBaseService.swift`、`S/Services/PipelineController.swift`
- 桌面宠物：`S/Views/Pet/`、`S/Models/PetConfig.swift`、`S/Services/Pet/PetStateManager.swift`
- Agent：`S/Views/Settings/AgentView.swift`、`S/Services/Agent/`、`S/Models/Agent/AgentModels.swift`

## 2. 桌面宠物

### 产品功能

桌面宠物是应用的情感化桌面入口，默认以 mini 模式吸附在屏幕右侧：

- 常驻桌面最上层，不激活主应用也可显示。
- mini 模式下半隐藏在屏幕边缘，鼠标悬停时探出，点击可退出 mini 模式。
- 支持 idle、yawn、doze、sleep、wake、happy、drag、mini-idle、mini-peek、mini-sleep、mini-enter 等状态。
- 支持鼠标拖拽移动，拖到右侧边缘会进入 mini 模式。
- 截屏事件发生时，如果宠物在 mini 模式，会跳出屏幕边缘参与捕捉反馈；捕捉流程结束后回到 mini。
- 收到智能洞察、主动发现、主动任务、聚会推荐时，宠物会“跑出屏幕再拖回窗口”。

### 技术实现

#### 核心文件

- `S/Models/PetConfig.swift`
  - 定义 `PetState`、`PetConfig`、`PetConfigState`。
  - `PetConfigState.shared` 是全局单例，保存启用状态、当前状态、mini 模式、mini 前位置等。
  - `loadFromDefaults()` 当前强制默认进入 mini 模式。

- `S/Views/Pet/PetWindow.swift`
  - 包含 `PetWindowController`、`PetWindow`、`PetWebView`、`PetPassthroughWebView`。
  - `PetWindowController.shared` 管理宠物窗口生命周期。
  - `showPet()` 在应用启动时创建/显示宠物。
  - `setupCaptureObservers()` 订阅截图、洞察、主动任务等通知。
  - `enterMiniMode()` / `exitMiniMode()` 控制边缘吸附与退出。

- `S/Services/Pet/PetStateManager.swift`
  - 管理随机动作、睡眠序列、眼球跟随、拖拽开始/结束状态。
  - 通过 `Timer` 定期触发随机 yawning/happy/idle。
  - 鼠标静止超过阈值后进入 dozing/sleeping。

- 资源目录：
  - SVG：`S/Assets/Pet/svg/`
  - PNG hit mask：`S/Assets/Pet/png/`

#### 渲染方式

宠物不是 SwiftUI 原生绘制，而是通过 `WKWebView` 加载内联 SVG：

- `PetWebView.loadSVG(for:)` 根据 `PetState.svgFilename` 找到对应 SVG。
- SVG 内容被包进一段透明 HTML 后通过 `webView.loadHTMLString` 加载。
- WKWebView 设置透明背景，并禁用滚动。

#### 鼠标穿透与命中检测

为了避免透明区域挡住用户桌面操作：

- `PetWebView` 读取对应 PNG 作为 hit mask。
- `isPointInteractive(_:)` 根据 alpha 与背景色差判断鼠标是否落在宠物实体区域。
- `PetWindowController.updateMousePassthrough()` 根据当前鼠标位置切换 `window.ignoresMouseEvents`。
- 这样宠物透明区域会穿透，实体区域才可点击/拖拽。

#### 窗口层级

`PetWindowController.reapplyVisibility()` 将宠物窗口设为接近最高层级：

- `NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.maximumWindow)))`
- `collectionBehavior` 包含 `.canJoinAllSpaces`、`.stationary`、`.ignoresCycle`、`.fullScreenAuxiliary` 等。
- 目标是跨 Space、全屏辅助显示且不参与普通窗口切换。

## 3. 三指双击触控板截屏

### 产品功能

用户可通过全局输入触发视觉笔记捕捉：

- 双击 Option：触发短截图笔记。
- 三指双击触控板：触发短截图笔记。
- 三指双击后按住：触发长笔记模式，先截屏，再打开长备注输入侧栏/流程。

触发后系统会：

1. 播放截屏音效。
2. 发布捕捉事件，宠物和浮动面板响应。
3. 捕获当前屏幕。
4. 保存 pending screenshot。
5. 等待用户备注或窗口超时。
6. 调用分析流水线，把截图和备注转成 Atom 并写入本地历史。

### 技术实现

#### 输入检测入口

- `S/App/AppState.swift`
  - `setupInputMonitor()` 绑定输入回调。
  - `inputMonitor.onDoubleOptionTrigger` 与 `inputMonitor.onThreeFingerDoubleTap` 都调用 `knowledgeBaseService.captureVisualNote()`。
  - `inputMonitor.onThreeFingerDoubleTapHold` 会先发 `.longNoteCaptureTriggered`，再调用 `captureVisualNote()`。

#### 触控板私有 API 桥接

- `S/Services/Voice/InputMonitor.swift`

该文件包含两层：

- `MultitouchBridge`
  - 通过 `dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)` 加载 macOS 私有框架。
  - 通过 `dlsym` 获取 `MTDeviceCreateList`、`MTRegisterContactFrameCallback`、`MTDeviceStart`、可选 `MTDeviceScheduleOnRunLoop`。
  - 使用 C callback `mtTouchCallback` 解析原始触摸结构，统计 touching fingers 数量，并提取 normalized position 与 velocity。

- `InputMonitor`
  - 负责三指 tap/double-tap/hold 状态机。
  - 关键阈值：
    - `doubleTapThreshold = 0.3`
    - `tapMaxDuration = 0.25`
    - `holdThreshold = 0.35`
    - `simultaneousTouchWindow = 0.08`
    - `maxMovementThreshold = 0.05`
  - 通过 finger count 从 0/1/2 到 3 的时序判断是否为同时三指触碰。
  - 通过 velocity 与位置变化排除 swipe。
  - 第二次三指触碰后，如果在 hold 阈值内抬起，触发 `onThreeFingerDoubleTap`；如果保持按住超过阈值，触发 `onThreeFingerDoubleTapHold`。

#### 截屏服务

- `S/Services/Capture/ScreenCaptureService.swift`
  - 使用 ScreenCaptureKit。
  - `SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)` 获取显示器。
  - `SCScreenshotManager.captureImage(contentFilter:configuration:)` 捕获单张截图。
  - `configuration.showsCursor = true`，截图包含鼠标。
  - 通过 `ImageDiffer.hasImageChanged` 避免重复保存未变化屏幕。

#### 捕捉与分析流水线

- `S/Services/KnowledgeBaseService.swift`
  - `captureVisualNote()` 负责即时捕捉阶段。
  - 先播放音效 `SoundEffectService.shared.playCaptureSound()`。
  - 发布 `.captureEventTriggered`，用于浮动面板、宠物等 UI 反馈。
  - 调用 `captureService.captureScreen()`。
  - 将截图存入 `pendingScreenshot`。
  - 生成缩略图并写入 `lastCaptureEvent`。

- `processCapture(withUserNote:)`
  - 从 `pendingScreenshot` 取出截图。
  - 压缩/resize 后做 legacy VLM summary，失败不阻断主流水线。
  - 调用 `pipelineController.execute(screenshot:userNote:)`。
  - 主流水线负责 Atom 分析与持久化到 `CaptureHistoryService`。

#### UI 与通知衔接

- `S/App/AI_Navigator_App.swift`
  - `setupFloatingPanel()` 创建浮动捕捉面板。
  - `setupCaptureEventObserver()` 监听 `.captureEventTriggered` 并显示/管理面板。
  - 长笔记模式下通过 `.longNoteCaptureTriggered` 抑制普通浮动面板。

## 4. 连接 OpenClaw 使用 Agent 功能

### 产品功能

项目中的 Agent 是面向本地知识库的对话式助理，能力包括：

- 搜索笔记。
- 分析知识库。
- 修改/整理分类。
- 查重、总结、知识图谱、智能标签、质量审计、批量操作。
- 联网搜索、天气、深度研究、翻译、写作、代码帮助。
- 生成 HTML 页面、作品集、仪表盘。
- 文件读写与目录浏览。
- 支持附件，包括文本、图片、PDF 等。
- 支持流式输出、工具调用状态、工具调用日志。
- 可被桌面宠物主动任务卡片唤起并自动发送 prompt。

### 与 OpenClaw 的关系

当前代码不是直接 vendor/import OpenClaw 代码库，而是采用“OpenClaw 风格”的架构思想：

- `AgentService.swift` 注释中明确写着 inspired by OpenClaw's Gateway pattern。
- `AgentTools.swift` 注释中明确写着 inspired by OpenClaw's Skills system。
- 技术上实现为 Swift 本地服务：`AgentService` 负责编排 Gateway/tool loop，`AgentToolRegistry` 负责任务能力注册，`AgentToolExecutor` 负责执行。

如果下一个 AI 要继续“连接 OpenClaw”，应先确认产品目标：

- 是继续维护当前 OpenClaw-inspired Swift 实现；还是
- 要真正引入外部 OpenClaw runtime/SDK/服务。

当前没有看到明确的外部 OpenClaw package 依赖或运行时边界。

### 技术实现

#### 核心文件

- `S/Views/Settings/AgentView.swift`
  - Agent 对话 UI。
  - 管理输入、附件、技能选择器、工具日志、会话列表。
  - 顶部有主动任务开关 `@AppStorage("proactiveTaskEnabled")`。

- `S/Services/Agent/AgentService.swift`
  - Agent 核心编排器。
  - 单例：`AgentService.shared`。
  - `sendMessage(_:attachments:)` 是主要入口。
  - 构建 API messages、插入系统 prompt、注入本地笔记上下文。
  - 调用 `QwenLLMService.streamChatCompletion` 进行 OpenAI-compatible 流式请求。
  - 接收 tool calls 后，循环调用 `AgentToolExecutor.execute`。
  - 最大工具轮次：`maxToolCallRounds = 8`。

- `S/Models/Agent/AgentModels.swift`
  - 聊天模型：`ChatMessage`、`ChatSession`、`ChatRole`。
  - 工具模型：`ToolCallInfo`、`ToolStatus`、`ToolLogEntry`。
  - 附件模型：`FileAttachment`、`FileAttachmentType`。
  - OpenAI-compatible API 模型：`QwenChatRequest`、`QwenMessage`、`QwenTool`、`QwenToolCall` 等。
  - 默认 model 字段是 `kimi-k2.5`。

- `S/Services/Agent/AgentTools.swift`
  - `AgentToolRegistry.allTools` 聚合所有工具定义。
  - 核心 note tools：`search_notes`、`analyze_notes`、`update_note_category`、`delete_note`、`list_categories`。
  - 同时追加 skill tools、note skill tools、HTML skill tools、file skill tools。
  - `AgentToolExecutor` 根据 tool name 路由到不同执行器。

- 其他 Agent skill 文件：
  - `S/Services/Agent/AgentSkills.swift`
  - `S/Services/Agent/AgentNoteSkills.swift`
  - `S/Services/Agent/AgentHTMLSkills.swift`
  - `S/Services/Agent/AgentFileSkills.swift`
  - `S/Services/Agent/AgentPrompts.swift`
  - `S/Services/Agent/AgentChatStore.swift`
  - `S/Services/Agent/AgentFileHandler.swift`

#### Agent 数据流

1. 用户在 `AgentView` 输入消息或点击 skill chip。
2. `AgentService.sendMessage` 创建会话、添加 user message、添加 streaming assistant placeholder。
3. `buildAPIMessages()` 组装：
   - system prompt：`AgentSystemPrompts.soulPrompt()`。
   - 本地知识库上下文：从 `CaptureHistoryService.shared.items` 提取 Atom title/description/category/userNote/date。
   - 当前会话历史。
4. 调用 `QwenLLMService.streamChatCompletion`，传入 `AgentToolRegistry.allTools`。
5. 如果模型返回 tool calls：
   - `AgentToolExecutor.execute(toolName:arguments:)` 执行。
   - 结果以 role=`tool` 追加回 messages。
   - 递归进入下一轮 `executeWithToolLoop`。
6. 如果没有 tool calls：结束流式 assistant message。

#### 宠物主动任务打开 Agent

宠物拖出任务卡时，用户点击 Run：

- `S/Views/Pet/PetWindow.swift`
  - `handleProactiveTaskRun(_:)`
  - 关闭拖拽窗口。
  - 调用 `ProactiveTaskService.shared.taskDismissed(task:accepted: true)`。
  - 发布通知 `.openAgentWithPrompt`，携带 `task.prompt`。

- `S/App/AI_Navigator_App.swift`
  - `setupProactiveTaskHandlers()` 监听 `.openAgentWithPrompt`。
  - `handleOpenAgentWithPrompt(_:)` 显示主设置窗口，发布 `.switchToAgentTab`。
  - 延迟 0.25s 后 `AgentService.shared.newSession()` 并自动 `sendMessage(prompt)`。

这条链路是“宠物 -> 主窗口 Agent tab -> 新会话 -> 自动运行任务”的关键入口。

## 5. 桌面宠物拖拽出窗口

### 产品功能

宠物可以把不同类型的信息窗口“从屏幕外拖回来”，类似 Desktop Goose 的拿窗口机制：

- 智能洞察：notepad 或现代卡片。
- 主动发现：discovery card。
- 主动任务：task card，含 Run / Ignore。
- 主动联想/发散洞察：association/divergence card，含 interesting/skip/explore。
- 聚会推荐：envelope 信封窗口。
- 用户可关闭窗口；部分窗口支持两指横向滑动关闭。

### 技术实现

#### 核心文件

- `S/Views/Pet/DragWindowAnimator.swift`
  - 管理拖拽动画状态机。
  - 核心类型：`DragWindowStyle`、`DragStage`、`ScreenDirection`。
  - `startDragSequence(text:entities:style:)` 是启动入口。

- `S/Views/Pet/PetDragWindow.swift`
  - `PetDragWindow` 是实际被拖出的 `NSPanel`。
  - 包含滑动关闭能力。
  - 文件下半部分定义 notepad/discovery card 工厂。

- 相关卡片视图：
  - `S/Views/Pet/PetTaskCardView.swift`
  - `S/Views/Pet/AssociationCardView.swift`
  - `S/Views/Pet/DivergenceCardView.swift`
  - `S/Views/Pet/PetEnvelopeView.swift`

#### 三阶段动画状态机

`DragWindowAnimator` 的注释说明该机制 ported from Desktop Goose `Task_CollectWindow`：

1. `walkingOffscreen`
   - 计算离宠物最近的屏幕边缘：left / right / top。
   - 宠物以约 200 px/s 走到屏幕外。

2. `waiting`
   - 宠物消失 1.5-2.5 秒。
   - 被拖拽窗口先放到对应屏幕边缘外。

3. `draggingBack`
   - 显示 `PetDragWindow`。
   - 计算窗口与宠物嘴/身体的 anchor offset。
   - 以 60fps `Timer` 同步窗口位置，使窗口跟随宠物移动。
   - 宠物把窗口拖回可见区域。
   - 结束后停止同步，窗口独立留在桌面上。

#### 样式工厂

`DragWindowStyle` 支持：

- `.notepad`
- `.card`
- `.envelope`
- `.taskCard(ProactiveTask, onRun:onIgnore:)`
- `.associationCard(ProactiveInsight, onInteresting:onSkip:onExploreInAgent:)`
- `.divergenceCard(ProactiveInsight, onExplore:onInteresting:onSkip:)`

`startDragSequence` 根据 style 调用 `PetDragWindow` 工厂：

- `makeNotepad`
- `makeDiscoveryCard`
- `makeEnvelope`
- `makeTaskCard`
- `makeAssociationCard`
- `makeDivergenceCard`

#### 两指横向滑动关闭

`PetDragWindow` 有全窗口两指横向 swipe-to-dismiss：

- `enableSwipeDismiss()` 在拖拽入场动画结束后才启用，避免动画中误触。
- 通过 `NSEvent.addLocalMonitorForEvents(matching: .scrollWheel)` 监听精确滚动事件。
- 只接受：
  - `event.hasPreciseScrollingDeltas == true`
  - `event.window === self`
  - `event.momentumPhase.isEmpty`
  - 横向距离主导：`dx > dy * 1.4`
  - 横向累计阈值：`dx >= 70`
- 触发后调用 `onSwipeDismiss`。

`DragWindowAnimator` 会根据不同 style 生成 `pendingSwipeDismiss`：

- association/divergence：等价于 Skip。
- task：等价于 Ignore。
- notepad/card/envelope：直接 dismiss。

这很重要：滑动关闭不是单纯视觉关闭，而是对任务/洞察具有业务语义，会记录用户反馈或重新 arm 服务。

#### 生命周期回调

`PetWindowController.createPetWindow()` 创建 `DragWindowAnimator`：

- `onSequenceComplete` -> `handleDragSequenceComplete()`。
- `onWindowDismissed` -> `handleDragWindowDismissed()`。

窗口 dismiss 后会清理 active task/insight，并让宠物回到 mini/silent edge state。

## 6. 事件与通知总览

关键通知链路：

- `.captureEventTriggered`
  - 发布者：`KnowledgeBaseService.captureVisualNote()`。
  - 消费者：浮动面板、`PetWindowController`。
  - 作用：显示捕捉 UI，宠物从 mini 跳出。

- `.longNoteCaptureTriggered`
  - 发布者：`AppState.setupInputMonitor()` 的 hold 回调。
  - 消费者：`AppDelegate`。
  - 作用：标记长笔记模式，抑制普通浮动面板。

- `.captureFlowEnded`
  - 消费者：`PetWindowController`。
  - 作用：宠物回到 mini 模式。

- `.smartInsightReady`
  - 消费者：`PetWindowController.showSmartInsightWindow`。
  - 作用：宠物拖出 smart insight。

- `.proactiveDiscoveryReady`
  - 消费者：`PetWindowController.showProactiveDiscoveryWindow`。
  - 作用：宠物拖出 proactive discovery。

- `.proactiveTaskReady`
  - 消费者：`PetWindowController.showProactiveTaskWindow`。
  - 作用：宠物拖出任务卡。

- `.proactiveInsightReady`
  - 消费者：`PetWindowController.showProactiveInsightWindow`。
  - 作用：宠物拖出 association/divergence 卡。

- `.openAgentWithPrompt`
  - 发布者：`PetWindowController.handleProactiveTaskRun`。
  - 消费者：`AppDelegate.handleOpenAgentWithPrompt`。
  - 作用：打开 Agent tab 并自动发送 prompt。

## 7. 接手注意事项

### 高风险点

- **MultitouchSupport 是私有 API**：可能受 macOS 版本、签名、公证、App Store 分发限制影响。
- **PetWebView 资源路径当前是绝对路径**：`/Users/windz7z/Desktop/S/S/Assets/Pet/...`，如果迁移机器或打包发布，需要改成 Bundle resource 查找。
- **桌面窗口层级很高**：修改 `level` 或 `collectionBehavior` 时要谨慎，容易影响全屏、Space、鼠标穿透体验。
- **滑动关闭有业务语义**：不要把 `onSwipeDismiss` 简化为 close，否则 task/insight 的 ignore/skip 反馈会丢失。
- **Agent 删除工具是危险操作**：`delete_notes`/`deleteNoteTool` 的描述要求先确认，但执行层仍需谨慎审查是否有 UI 二次确认。
- **Agent 当前是 OpenClaw-inspired，不是外部 OpenClaw runtime**：如果需求是“真正连接 OpenClaw”，需要新增清晰边界与依赖说明。

### 推荐排查入口

- 宠物不显示：
  - `AI_Navigator_App.setupDesktopPet()`
  - `PetConfigState.shared.isEnabled`
  - `PetWindowController.showPet()`

- 三指双击不触发：
  - `InputMonitor.startMonitoring()`
  - `MultitouchBridge.start()` 日志
  - `MTDeviceCreateList` 是否返回设备
  - `handleRawTouchCount(_:)` 是否收到 3 fingers

- 截图失败：
  - macOS Screen Recording 权限
  - `ScreenCaptureService.requestPermission()`
  - `ScreenCaptureService.captureScreen()`

- 截图后没入库：
  - `KnowledgeBaseService.pendingScreenshot`
  - `processCapture(withUserNote:)` 是否被调用
  - `PipelineController.execute(screenshot:userNote:)`
  - `CaptureHistoryService`

- 宠物拖窗口不出现：
  - 对应通知是否发布
  - `PetWindowController.setupCaptureObservers()` 是否执行
  - `DragWindowAnimator.startDragSequence(...)`
  - `PetDragWindow` 工厂是否返回有效 contentView

- Agent 不响应或工具不执行：
  - `AgentService.sendMessage`
  - `QwenLLMService.streamChatCompletion`
  - `AgentToolRegistry.allTools`
  - `AgentToolExecutor.execute`
  - API key / model 配置

## 8. 建议后续优化

- 将宠物 SVG/PNG 加载从绝对路径迁移到 `Bundle.main.url(forResource:)`。
- 为 MultitouchSupport 私有 API 增加可降级策略，例如只保留 Double Option 或普通全局快捷键。
- 为 Agent destructive tools 增加 UI 级确认与审计日志。
- 为宠物拖拽窗口状态机补充单元测试或至少抽出可测试的 edge/target 计算逻辑。
- 将通知名集中整理成一份事件协议文档，降低跨模块联动成本。
- 明确 OpenClaw 的下一步策略：继续本地 inspired 架构，或引入真正的外部 OpenClaw 服务层。

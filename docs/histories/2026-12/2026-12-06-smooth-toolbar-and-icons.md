## 2026-12-06 | 任务：流式底部工具栏同帧平滑展开、本地 AI 隐藏链接图标与 Markdown 图标优化

**Links:** 归档计划 [`docs/exec-plans/completed/2026-12/2026-12-06-smooth-toolbar-and-icons.md`](../../exec-plans/completed/2026-12/2026-12-06-smooth-toolbar-and-icons.md)

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

1. 本地/自定义 AI 服务没有网页链接时不再显示灰色禁用的网页链接图标，仅在本地 AI 时直接隐藏该图标。
2. 将当前难以辨认的 `doc.richtext` Markdown 图标替换为大小合适、清晰可辨的 Markdown 图标。
3. 修复流式翻译文本框向下增长时底部按钮栏一顿一顿刷新的问题，使其与窗口展开保持同速平滑，完成后直接提交并 push。

### 变更

- **本地 AI 识别与条件隐藏网页链接按钮**：
  - 在 `Easydict/Swift/Service/Model/QueryService.swift` 新增 `@objc open var isLocalAIService: Bool`。
  - 在 `Easydict/Swift/Service/OpenAI/StreamService.swift` 覆写 `isLocalAIService` 并提供 `isLocalEndpoint(_:)`（识别 `localhost`、`127.*`、`::1`、`0.0.0.0`、`*.local`）；在 `Easydict/Swift/Service/Ollama/OllamaService.swift` 固定返回 `true`。
  - 在 `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m` 中，当 `service.isLocalAIService && wordLink.length == 0` 时不创建 `linkButton`，后续按钮（替换、Anki、Markdown）直接紧接 `textCopyButton` 排列，并追踪 `renderedHasLinkButton` 保证原地更新一致性。
- **清晰矢量模板 Markdown 图标**：
  - 在 `Easydict/Swift/Feature/Markdown/MarkdownToggleButton.swift` 中移除 SF Symbol `doc.richtext`，改为绘制 `17×12` 的 `isTemplate = true` 矢量 `M↓` 圆角徽章图标，自动适配浅色/深色与开关透明度。
- **流式卡片、底部按钮与窗口单帧同步平滑展开**：
  - 在 `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.{h,m}` 中，为流式卡片的 `resultLabel` 包裹 `streamingTextClipView`（`wantsLayer + masksToBounds` 及 macOS 14+ `clipsToBounds`），将底部工具栏按钮锚定到卡片底边，分离 `viewHeight` 与 `targetViewHeight`，并提供 `stepStreamingHeightWithDeltaTime:smoothTime:maxSpeed:` 与 `snapStreamingHeightToTarget`；同步修复 `bigWordLabel` 高度按 `[bigWordLabel oneLineSize].height` 计算，避免流式查词底部裁切。
  - 在 `Easydict/objc/ViewController/View/ResultView/EZResultView.{h,m}` 透传平滑步进与 snap 状态。
  - 在 `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m` 中，于同一 `CADisplayLink`（`stepStreamingWindowHeight`）与关闭隐式动画的 `CATransaction` 内先按限速 `SmoothDamp` 步进流式卡片高度与表格行高，再同帧锁步推进窗口 frame；在 `updateTableViewRowIndexes` 同步纳入 `hasPendingStreamingCellHeightTransitions`，在 Reduce Motion / live resize / 非流式路径自动 snap 至目标高度。
- **测试更新**：
  - 在 `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift` 补充 `@MainActor` 测试验证 `MarkdownToggleButton.makeMarkdownBadgeImage()` 的 `17×12` 模板属性。
  - 在 `EasydictTests/Feature/Query/ReverseTranslationTests.swift` 更新递归文本查找并补充本地 AI 端点识别、无链接隐藏/有链接保留、`showBigWord` 布局防裁切及可见窗口流式卡片平滑步进与 snap 测试。

### 设计意图

- 底部按钮此前一顿一顿刷新是因为外层窗口按 `SmoothDamp` 平滑展开，但内层 `EZWordResultView` 每次换行都瞬间整行跳增并把按钮绑在 `resultLabel.mas_bottom` 下。改由单个 `CADisplayLink` 同帧联动裁剪卡片高度、行高与窗口高度，可保证按钮栏与窗口底边零漂移、零抖动，同时不增加额外的定时器开销。
- 使用 `NSImage(size:flipped:drawingHandler:)` 绘制模板矢量图标，无需改动 `.pbxproj` 或 Asset Catalog，即可在任意 Retina 分辨率下清晰呈现。

### 验证

- `git diff --check`：通过。
- `swiftc -parse`（全部修改的 Swift 源码与测试文件）：通过。
- 独立 Swift 运行时脚本（链接 `MarkdownToggleButton.swift` 验证图标绘制与 `isLocalEndpoint`）：通过（`TOOLBAR_AND_ICON_SWIFT_CHECKS_PASSED`），并目视检查 4× 渲染预览图。
- `clang -x objective-c -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror` 校验 `EZWordResultView.h` 与 `EZResultView.h`：通过。
- 独立只读审查（三轮）：依次修复 `F1`–`F6` 后最终轮次确认无 P0–P3 finding。
- 限制：本机无完整 Xcode，未本地执行 `xcodebuild test` 与真机交互录屏，完整编译测试依赖 GitHub Actions CI。

### 受影响文件

- `Easydict/Swift/Service/Model/QueryService.swift`
- `Easydict/Swift/Service/OpenAI/StreamService.swift`
- `Easydict/Swift/Service/Ollama/OllamaService.swift`
- `Easydict/Swift/Feature/Markdown/MarkdownToggleButton.swift`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.h`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
- `Easydict/objc/ViewController/View/ResultView/EZResultView.h`
- `Easydict/objc/ViewController/View/ResultView/EZResultView.m`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `docs/exec-plans/completed/2026-12/2026-12-06-smooth-toolbar-and-icons.md`
- `docs/histories/2026-12/2026-12-06-smooth-toolbar-and-icons.md`

### 后续事项

- 推送分支后通过 GitHub Actions 完成 `Test (macOS Debug)` 与 `Build & Package (macOS Release)`，并在真机上验收底部按钮平滑度、本地 AI 工具栏与新版 Markdown 图标。

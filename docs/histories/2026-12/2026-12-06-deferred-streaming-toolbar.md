## 2026-12-06 | 任务：流式完成后再平滑展开并淡入底部工具栏

**Links:** 归档计划 [`docs/exec-plans/completed/2026-12/2026-12-06-deferred-streaming-toolbar.md`](../../exec-plans/completed/2026-12/2026-12-06-deferred-streaming-toolbar.md)

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

采纳方案 A：在流式翻译输出期间隐藏底部工具栏按钮且仅保留紧凑文字底边距，等翻译字符全部加载展开完成后再平滑展开底部工具栏区域并柔和淡入图标，改完直接提交推送。

### 变更

- 在 `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift` 新增 `@objc var hasPendingStreamingText` 与 `@objc var onStreamingTextDidCatchUp`，在流式结束且缓冲字流追平的瞬间通知宿主视图。
- 在 `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.{h,m}` 中：
  - 新增只读属性 `isStreamingToolbarHidden`、`kStreamingHiddenBottomPadding = 10` 及 `kStreamingToolbarFadeDuration = 0.22`。
  - 流式进行中隐藏全部底部工具栏按钮，底部仅保留 `10pt` 留白；卡片启用 `masksToBounds = YES`（macOS 14+ 同步 `clipsToBounds = YES`）。
  - 将 `streamingTextClipView` 底边通过 `streamingClipBottomConstraint` 动态绑定至 `self.mas_bottom`，并将 `audioButton` 锚定在 `streamingTextClipView.mas_bottom + 6`。
  - 当流式结束、缓冲字符追平且正文展开到位后，平滑展开 `+24pt` 工具栏高度（沿用正向展开速度无缝衔接），同时保持 `clipView.height == labelSize.height`（零正文裁切）并使底部按钮原地以 `0.22s` 柔和淡入（嵌套事务显式开启隐式动画；保持 `replaceTextButton` 受 `renderedShowReplaceButton` 控制）。
  - 在停止按钮（`finishStreamingPresentation`）、`snapStreamingHeightToTarget`、无窗口 headless 与 Reduce Motion 场景下立即展示底部工具栏并对齐最终高度。
- 在 `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift` 与 `EasydictTests/Feature/Query/ReverseTranslationTests.swift` 中补充 `hasPendingStreamingText` / `onStreamingTextDidCatchUp`（带 Reduce Motion 守卫）、流式隐藏/步进展开防裁切及中途停止显示 `replaceTextButton` 的单元测试。

### 设计意图

- 流式输出期间隐藏按钮并保持紧凑 `10pt` 底边距，既消除高速滚动时 AppKit `NSTableView` 布局相对窗口底边的细微滞后，又贴合 Bob 的清爽视觉节奏。
- 工具栏展开阶段按钮固定在静止的 `clipView` 下方原地淡入，仅由卡片和窗口底边平滑向下展开 `+24pt` 揭开按钮，避免按钮移动滞后，也防止展开瞬间误裁切最后一行文字。

### 验证

- `git diff --check`：通过。
- `swiftc -parse Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift EasydictTests/Feature/Markdown/MarkdownRendererTests.swift EasydictTests/Feature/Query/ReverseTranslationTests.swift`：通过。
- 独立 Swift 运行时脚本（链接 `TranslationResultLabel.swift`）：通过（`ALL_SOFT_FADE_AND_PACER_CHECKS_PASSED`）。
- `clang -x objective-c -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror` 校验 `EZWordResultView.h`：通过。
- 独立只读代码审查两轮：初审生产代码零 P0/P1，修复两处测试建议后复审通过且无残留 P0–P3 finding。
- 限制：本机无完整 Xcode，完整 `xcodebuild test` 与真机视觉验收依赖 GitHub Actions CI。

### 受影响文件

- `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.h`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
- `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `docs/exec-plans/completed/2026-12/2026-12-06-deferred-streaming-toolbar.md`
- `docs/histories/2026-12/2026-12-06-deferred-streaming-toolbar.md`

### 后续事项

- 推送分支后等待 GitHub Actions 完成 `Test (macOS Debug)` 与 `Build & Package (macOS Release)` 并在真机上体验确认。

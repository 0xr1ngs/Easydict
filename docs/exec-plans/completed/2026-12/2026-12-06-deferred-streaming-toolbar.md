# 流式翻译完成后再平滑展开并淡入底部工具栏按钮

- 状态：completed
- 创建日期：2026-12-06
- 负责人：Antigravity
- 关联 Issue/PR：none

## 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

## 背景

上一版已让底部工具栏与窗口同帧平滑展开，但在高速流式展开时 AppKit `NSTableView` 子视图布局相对窗口底边仍可能有细微视觉滞后。用户希望效仿 Bob 的方案 A：流式输出期间隐藏底部工具栏按钮且仅保留紧凑文字底边距，等翻译字符全部加载完成并展开到位后再平滑展开底部工具栏区域并柔和淡入按钮。

## 目标与范围

- 目标结果：
  1. 流式翻译进行中（`service.isStream && !result.isStreamFinished` 或缓冲字流尚未追平、文本高度尚未展开到位）时，底部工具栏按钮隐藏，卡片底部仅保留紧凑留白（`10pt`）。
  2. 流式结束、缓冲字符全部显示且正文展开到位后，底部工具栏平滑展开 `+24pt`（由 `10pt` 增至 `34pt`），按钮固定在文本裁剪区下方原地柔和淡入（`~0.22s`，Reduce Motion 下直接显示），不出现按钮滞后窗口底边或裁切最后一行正文的问题。
  3. 非流式服务、初始即已完成的结果、点击停止按钮、报错与窗口缩放场景均正常立即显示底部按钮。
- 允许修改路径：
  - `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
  - `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.{h,m}`
  - `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
  - `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
  - `docs/exec-plans/`、`docs/histories/`
- 同任务 history：`docs/histories/2026-12/2026-12-06-deferred-streaming-toolbar.md`
- 用户限制：按方案 A 直接修改并提交推送。
- 非目标：不修改 `StreamingTextPacer` / `StreamingFadeTracker` 动画曲线参数，不改动非流式卡片或本地 AI / Markdown 图标逻辑。
- 验收标准：
  - 流式进行中底部按钮全部隐藏且高度紧凑（比显示工具栏时少 `24pt`）。
  - 流式结束且所有字符追平后，底部工具栏平滑展开并柔和淡入，且 `replaceTextButton` 仅在 `renderedShowReplaceButton == YES` 时显示。
  - 点击停止按钮、Reduce Motion、无窗口 headless 测试和已完成的流式结果均立即显示底部按钮且高度准确。

## 工作计划

1. 在 `TranslationResultLabel` 新增 `hasPendingStreamingText` 属性与 `onStreamingTextDidCatchUp` 回调。
2. 在 `EZWordResultView` 实现流式隐藏工具栏状态、`streamingClipBottomConstraint` 动态底距（防止展开 `+24pt` 时裁切最后一行文字）、`audioButton` 锚定在 `streamingTextClipView.mas_bottom + 6` 以及完成后平滑展开 + `0.22s` 淡入逻辑。
3. 补充单元测试覆盖流式隐藏/展开/淡入、紧凑底距、停止按钮与 `replaceTextButton` 显隐保护。
4. 运行本地语法与运行时验证，完成独立代码审查与复验。
5. 归档计划、写入 history、提交并推送至远端，返回 CI 链接。

## 风险与决策

- **正文零裁切**：工具栏展开期间，`streamingClipBottomConstraint` 按 `MAX(10, MIN(34, _viewHeight - (fixed + labelHeight)))` 动态维持 `clipView.height == labelHeight`，因此最后一行正文始终完整静止可见，同时 `audioButton` 锚定在 `clipView.mas_bottom + 6` 原地淡入，彻底消除按钮与窗口底边相对滞后。
- **嵌套事务淡入保护**：`applyStreamingToolbarVisibilityAnimated:YES` 在 `NSAnimationContext` 块内显式设置 `allowsImplicitAnimation = YES` 与 `[CATransaction setDisableActions:NO]`，避免被外层 `stepStreamingWindowHeight` 的 `disableActions = YES` 吞掉淡入动画。
- **不误显 `replaceTextButton`**：统一通过 `applyStreamingToolbarVisibilityAnimated:` 显隐所有工具栏按钮，并保持 `replaceTextButton.hidden = hidden || !self.renderedShowReplaceButton`。
- **无缝衔接速度**：正文 `SmoothDamp` 收尾触达目标高度时若立即触发工具栏展开，保留正向速度连续过渡到 `+24pt` 工具栏展开，无停顿感。

## 进度

- [x] 实现 `TranslationResultLabel` 追平回调
- [x] 实现 `EZWordResultView` 流式隐藏工具栏与完成后平滑展开淡入
- [x] 更新并运行本地验证
- [x] 完成独立代码审查及复验（修复测试 P2/P3 finding）
- [x] 归档计划、记录历史、提交并推送

## 验证

- `git diff --check`：通过。
- `swiftc -parse`（`TranslationResultLabel.swift`、`MarkdownRendererTests.swift`、`ReverseTranslationTests.swift`）：通过。
- 独立 Swift 运行时检查（链接 `TranslationResultLabel.swift`）：通过（`ALL_SOFT_FADE_AND_PACER_CHECKS_PASSED`）。
- `clang -x objective-c -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror` 校验 `EZWordResultView.h`：通过。
- 独立只读审查两轮：初审生产代码无 P0/P1，修复测试 Reduce Motion 守卫与步进展开/停止/替换按钮用例后复审无残留 P0–P3 finding。
- 限制：本机无完整 Xcode，完整 `xcodebuild test` 与真机录屏依赖 GitHub Actions CI。

## 完成条件

- 功能实现与单元测试完成，本地验证通过，独立代码审查无 P0–P3 finding，计划已归档，history 已记录，提交校验通过并已 push。

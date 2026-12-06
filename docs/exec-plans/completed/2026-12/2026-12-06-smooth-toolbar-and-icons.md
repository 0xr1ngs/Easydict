# 流式底部工具栏同帧平滑展开、本地 AI 隐藏链接图标与 Markdown 图标优化

- 状态：completed
- 创建日期：2026-12-06
- 负责人：Antigravity
- 关联 Issue/PR：none

## 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

## 背景

上一版完成 120Hz 柔和淡入与窗口限速 `SmoothDamp` 展开后，实测反馈整体流畅度已非常接近 Bob，但仍有三处体验问题：
1. 翻译文本换行时，`EZWordResultView` 高度与底部工具栏按钮（音频、复制等）仍按整行高度瞬间跳增，而外层窗口用 `SmoothDamp` 平滑下移，导致按钮栏看起来一顿一顿地刷新。
2. 本地 AI 服务（如 Ollama、指向本机地址如 `127.0.0.1:12888` 的自定义 OpenAI / oMLX）没有网页链接，底部链条图标一直处于灰色禁用状态，徒增干扰。
3. Markdown 切换按钮目前使用 SF Symbol `doc.richtext`，肉眼难以辨认其代表 Markdown。

## 目标与范围

- 目标结果：
  1. 流式翻译卡片展开时，文本裁剪区、底部工具栏按钮、`NSTableView` 行高与外层窗口在同一个 `CADisplayLink` 帧内以一致的限速 `SmoothDamp` 同步平滑移动，彻底消除按钮栏顿挫。
  2. 本地 AI 服务在无网页链接时直接隐藏底部网页链接图标，并保持剩余按钮间距自然衔接；非本地服务行为不变。
  3. 为 `MarkdownToggleButton` 替换为清晰易辨、与相邻 `16x16` 按钮视觉比例协调的矢量模板 Markdown（`M↓` 徽章）图标。
- 允许修改路径：
  - `Easydict/Swift/Service/Model/QueryService.swift`
  - `Easydict/Swift/Service/OpenAI/StreamService.swift`
  - `Easydict/Swift/Service/Ollama/OllamaService.swift`
  - `Easydict/Swift/Feature/Markdown/MarkdownToggleButton.swift`
  - `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.{h,m}`
  - `Easydict/objc/ViewController/View/ResultView/EZResultView.{h,m}`
  - `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
  - `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
  - `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
  - `docs/exec-plans/`、`docs/histories/`
- 同任务 history：`docs/histories/2026-12/2026-12-06-smooth-toolbar-and-icons.md`
- 用户限制：按方案修改完成后直接提交并 push。
- 非目标：不改动非流式词典/HTML 卡片布局；不改变 `StreamingTextPacer` / `StreamingFadeTracker` 已验收的字流与淡入参数。
- 验收标准：
  - 本地 AI（`OllamaService` 及指向 loopback / `.local` 的 `StreamService`）无 `wordLink` 时不渲染 `linkButton`；有链接或云端服务行为保持不变。
  - `MarkdownToggleButton` 渲染清晰 `M↓` 矢量模板图标，支持浅色/深色与开关透明度状态，视觉尺寸与相邻按钮一致。
  - 流式换行时底部工具栏贴底平滑移动，新行文字在裁剪区内平滑显露且不与按钮重叠；Reduce Motion、窗口手动调整大小、停流与多服务场景均无错位或卡死。

## 工作计划

1. 原型渲染并肉眼检查 `M↓` 矢量模板图标 PNG，确认比例、线条粗细与居中对齐。
2. 在 `QueryService` / `StreamService` / `OllamaService` 增加 `isLocalAIService` 判断；在 `EZWordResultView` 隐藏无链接本地 AI 的 `linkButton`。
3. 升级 `MarkdownToggleButton` 图标为矢量模板 `M↓` 徽章。
4. 在 `EZWordResultView` 为流式 `resultLabel` 增加裁剪容器并将底部按钮锚定至底边；暴露 `targetViewHeight` 与平滑步进方法，在 `EZResultView` 透传，并由 `EZBaseQueryViewController` 的单个 `CADisplayLink` 同帧联动卡片高度、行高与窗口高度。
5. 补充单元测试并执行本地 Swift/ObjC 语法与运行时验证。
6. 委托独立只读审查并修复有效 finding 后复验。
7. 归档计划、写入 history、提交并 push 至远端，返回 CI 链接。

## 风险与决策

- **兼容性**：`NSView.clipsToBounds` 在 macOS 14+ 才引入，而部署目标为 macOS 13.0；裁剪容器采用 `wantsLayer = YES; layer.masksToBounds = YES;` 并对 macOS 14+ 同步设置 `clipsToBounds = YES`，确保 macOS 13+ 均可靠裁剪。
- **单帧同步防漂移**：不新开第二个 `CADisplayLink`，统一由 `EZBaseQueryViewController.stepStreamingWindowHeight` 在同一 `CATransaction`（关闭隐式动画）中先步进卡片高度与行高，再同步推进窗口 frame；当单帧高度增量完全由已平滑的卡片驱动时直接锁定窗口 frame，避免双级 `SmoothDamp` 串联导致按钮与窗口底边相对滞后。
- **仅流式卡片启用裁剪与延迟高度**：限定 `useStreamingClipContainer` 仅对 `[self.service isStream]` 启用，并在 `shouldSmoothStreamingHeightTransition` 中要求 `self.streamingTextClipView != nil`，避免非流式卡片出现高度延迟或布局回归；同时修复 `bigWordLabel` 预布局高度为 `0` 的既有隐患，防止流式查词底部裁切。
- **不改 `.pbxproj` / Asset Catalog**：使用 `NSImage(size:flipped:drawingHandler:)` 生成 `isTemplate = true` 矢量图标，零工程文件改动且任意 Retina DPI 清晰锐利。

## 进度

- [x] 原型渲染并验收 Markdown 矢量图标
- [x] 实现本地 AI 隐藏网页链接图标
- [x] 替换 `MarkdownToggleButton` 图标
- [x] 实现流式卡片与窗口同帧平滑展开
- [x] 更新测试并完成本地编译/运行时验证
- [x] 完成三轮独立代码审查并修复全部 P1–P3 finding（`F1`–`F6`）
- [x] 归档计划、更新 history、提交并推送

## 验证

- `git diff --check`：通过。
- `swiftc -parse`（全部改动 Swift 源码与测试）：通过。
- 独立 Swift 运行时检查（编译 `MarkdownToggleButton.swift` 并验证 `17×12` 模板图标与 `isLocalEndpoint` 用例）：通过（`TOOLBAR_AND_ICON_SWIFT_CHECKS_PASSED`）。
- 图标渲染目视检查：渲染 `md_icon_preview.png` 对比相邻按钮的 ON/OFF 效果，尺寸与线条粗细协调、清晰易辨。
- `clang -x objective-c -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror` 校验 `EZResultView.h` 与 `EZWordResultView.h`：通过。
- 独立只读审查三轮：修复 `F1`（同步 snap 未启动平滑器）、`F2`（`bigWordLabel` 高度读取 `0` 导致裁切）、`F3`（非流式卡片保护）、`F4`（测试 `@MainActor`）、`F5`（新增布局与平滑测试）、`F6`（只读 `queryFromLanguage` 改为 `queryModel.userSourceLanguage`），最终轮次无残留 P0–P3 finding。
- 限制：本机仅安装 CommandLineTools 无完整 Xcode，完整 `xcodebuild test` 与真机录屏依赖 GitHub Actions CI。

## 完成条件

- 所有功能修改完成，本地语法与运行时验证通过，独立代码审查无残留 P0–P3 finding，计划已归档至 `completed/2026-12/`，history 已记录，本地提交校验通过并已 push。

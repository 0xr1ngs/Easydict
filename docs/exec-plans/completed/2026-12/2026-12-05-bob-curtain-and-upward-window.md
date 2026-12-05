# 复刻 Bob 卷帘式平滑流式呈现与窗口触底向上增长

- 状态：completed
- 创建日期：2026-12-05
- 完成日期：2026-12-05
- 负责人：0xr1ngs
- 关联 Issue/PR：none

## 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

## 背景

用户实测前一版（`f935fc81`）明显改善，但仍观察到两类问题：
1. **局部字符闪烁与多字同时淡入**：`applyFadeAttributes` 使用 `.usingColorSpace(.deviceRGB)` 在广色域屏幕上带来色域亮度跳变，每次整视图 `needsDisplay = true`、不限尾字长度（高速生成时同时 30+ 字半透明），且 pacer 偏慢而窗口偏快导致人眼盯着空白区域看字符跳变，与 Bob 高速“卷帘展开”或行尾 1～4 字柔和淡入的体验相反；
2. **窗口在屏幕下方被截断**：`EZBaseQueryViewController` 的 `heightToScreenBottom` 把窗口高度硬截断在光标到屏幕底缘的距离内，导致在屏幕下方划词弹出迷你窗口时译文内容超出可视高度需手动上拖才能看全。

## 目标与范围

- 目标结果：
  1. 消除渐显色差跳变与整视图重绘，限定尾部最多 4 个 UTF-16 单元柔顺渐显（alpha `0.18 -> 1.0`、`0.16s`），pacer 采用 ~35Hz 沉稳文本提交配 `0.075s` 紧跟追赶，窗口平滑阻尼调柔和至 `7.5` 实现高速“卷帘展开”，并放宽 `NSTextView+Height.m` 宽度容差；
  2. 当窗口向下生长触及 `screenVisibleFrame` 底边时锁定底边并使上沿平滑向上延伸，完整容纳译文。
- 允许修改路径：
  - `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
  - `Easydict/objc/Utility/EZCategory/NSTextView+Height/NSTextView+Height.m`
  - `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.{h,m}`
  - `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
  - `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
  - `docs/exec-plans/`、`docs/histories/`
- 同任务 history：`docs/histories/2026-12/2026-12-05-bob-curtain-and-upward-window.md`
- 用户限制：按确认方案修改，本地验证审查并提交，不自动 push。
- 非目标：不改动 `project.pbxproj`，不新增编译文件。
- 验收标准：
  - 新增/更新单元测试覆盖 4 字符渐显空间上限、28ms 节奏、以及各屏幕边界场景的触底向上扩窗几何逻辑；
  - `git diff --check`、`swiftc -parse`、macOS 13.0 目标编译与运行时检查、ObjC `clang` 检查与独立 Review 全部通过。

## 工作计划

1. 创建 active exec-plan，确认 `EZBaseQueryViewController.h` 声明。
2. 修改 `TranslationResultLabel.swift` 与 `NSTextView+Height.m`，消除 `.deviceRGB` 闪变、实现局部脏矩形重绘、限制尾部 4 字符淡入窗口、调整 Bob 节奏参数与亚像素容差。
3. 在 `EZBaseQueryViewController.{h,m}` 实现 `+safeExpandedWindowFrameForCurrentFrame:targetHeight:maxWindowHeight:screenVisibleFrame:`，打通向下增长 + 触底锁底向上延伸并柔和阻尼至 `7.5`。
4. 更新 `MarkdownRendererTests.swift` 与 `ReverseTranslationTests.swift`。
5. 执行本地编译与运行时校验及独立代码审查，修复发现并归档文档、创建本地提交。

## 风险与决策

- **原生色域透明度**：在 `effectiveAppearance.performAsCurrentDrawingAppearance` 内先调用 `baseColor.usingType(.componentBased) ?? baseColor` 再调 `withAlphaComponent`，在保持 P3/sRGB 原生色域无色差的同时兼容 macOS 13+ 动态系统色。
- **向上扩窗边界与 `getSafeAreaFrame` 交互**：当窗口底部贴紧 `NSMinY(screenVisibleFrame)` 且窗口高度 `<= screenVisibleFrame.height` 时，`getSafeAreaFrame` 保持底边贴底、上沿向上延伸，且上沿始终不超过 `NSMaxY(screenVisibleFrame)`。

## 进度

- [x] 创建 active exec-plan
- [x] 优化 `TranslationResultLabel` 与 `NSTextView+Height`
- [x] 实现窗口平滑阻尼调优与触底向上生长
- [x] 更新单元测试
- [x] 本地验证、独立 Review、归档文档并本地提交

## 验证

- `git diff --check`：通过
- `swiftc -parse Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift EasydictTests/Feature/Markdown/MarkdownRendererTests.swift EasydictTests/Feature/Query/ReverseTranslationTests.swift`：通过
- `clang -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror Easydict/objc/Utility/EZCategory/NSTextView+Height/NSTextView+Height.m`：通过
- `clang -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror -framework Cocoa`（窗口触底向上扩窗几何验证）：通过（`OBJC_WINDOW_GEOMETRY_PASSED`）
- `swiftc -parse-as-library -target arm64-apple-macos13.0`（编译 Markdown/Label 源码并执行 pacer 28ms 节奏、4 字渐显上限、`.componentBased` 动态色透明度与离屏 `NSWindow` 断言）：通过（`ALL_SWIFT_RUNTIME_CHECKS_PASSED`）
- 独立代码审查（`research` subagent）与增补 `.componentBased` 复审：无 P0–P3 缺陷。
- 限制：本地无 `Xcode.app`，完整 Xcode 编译及 `xcodebuild test` 待推送到 GitHub Actions `xcode-27` 执行验证。

## 完成条件

- 所有修改完成、本地检查与 Review 通过、Plan 归档与 History 更新完成、并生成合规本地提交。

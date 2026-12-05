## 2026-12-06 | 任务：升级 120Hz 水平渐变渐显波与限速 SmoothDamp 窗口展开

**Links:** Plan: `docs/exec-plans/completed/2026-12/2026-12-06-smoothdamp-unfold-and-gradient-wave.md`

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

反馈虽然整体已经接近理想效果，但文字出现仍可进一步提升流畅度；同时关注 Bob 在翻译速度快时“缓慢展开一段折叠好的文本框、完全看不到末尾跳字”的观感，希望进一步复刻这两项细节。

### 变更

- `TranslationResultLabel.swift`：移除 28ms 批量提交节流恢复真 60/120Hz `StreamingTextPacer` 推进；将 `StreamingFadeTracker` 扩为末尾 6 个 UTF-16 单元的水平渐变波（按 `NSString.rangeOfComposedCharacterSequence(at:)` 保证非 BMP 代理对与组合字符不被拆分，叠加同帧微错峰时间戳与 `max(timeAlpha, distanceAlpha)` 双重平滑渐显，消除透明度硬跳）。
- `EZBaseQueryViewController.{h,m}`：新增速度封顶的临界阻尼弹簧 `+smoothDampHeightFrom:to:velocity:smoothTime:maxSpeed:deltaTime:`（`smoothTime = 0.22`、`maxSpeed = 360.0`，`velocity` 标注 `nullable` 并防止任何初始/剩余速度超调），接入 `stepStreamingWindowHeight`，并新增 `-hasActiveStreamingWindowHeightSmoother` / `-shouldUseSmoothWindowHeightTransition` 防止快速流结束或次服务完成打断仍在平稳展开的卷帘窗口动画。
- `MarkdownRendererTests.swift`、`ReverseTranslationTests.swift`：更新 120Hz 逐帧推进、6 单元水平渐显梯队、`😀` 代理对保护及 `SmoothDamp` 限速/无超调测试用例（所有 `mutating` 调用结果先赋局部 `let` 再传入 `#expect`）。

### 设计意图

当本地 `oMLX` 高速产出译文时，pacer 迅速把排版完成的实色文本提前填充进 `NSClipView`，同时限速临界阻尼弹簧以平稳匀速（`<= 360 pt/s`）缓缓拉开视口下沿，使最新几行在进入视野前已完成定型，视觉上呈现“摊开折叠卡片”；当生成较慢或处于最后一行时，6 字符原子错峰渐变波在 120Hz 下平滑浮现而不闪烁。

### 验证

- `git diff --check`：通过
- `swiftc -parse`（`TranslationResultLabel.swift`、`MarkdownRendererTests.swift`、`ReverseTranslationTests.swift`）：通过
- `clang -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror -framework Cocoa`（窗口几何 + `SmoothDamp` 测试程序）：通过（`OBJC_WINDOW_GEOMETRY_PASSED`）
- `swiftc -parse-as-library -target arm64-apple-macos13.0`（编译 Markdown/Label 源码与运行时检查）：通过（`ALL_SWIFT_RUNTIME_CHECKS_PASSED`）
- 独立 `research` subagent 审查并复审通过（修复 P2 `F1`、P2 `F2` 与 P3 `F3`），无剩余缺陷；完整 Xcode 编译与 `xcodebuild test` 待 CI 执行。

### 受影响文件

- `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.h`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `docs/exec-plans/completed/2026-12/2026-12-06-smoothdamp-unfold-and-gradient-wave.md`
- `docs/histories/2026-12/2026-12-06-smoothdamp-unfold-and-gradient-wave.md`

### 后续事项

- 等待用户确认是否 `git push` 到 `origin perf/smooth-streaming-translation` 以触发 GitHub Actions 编译打包与单测验证。

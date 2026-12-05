## 2026-12-05 | 任务：复刻 Bob 卷帘式流式节奏与窗口触底向上增长

**Links:** Plan: `docs/exec-plans/completed/2026-12/2026-12-05-bob-curtain-and-upward-window.md`

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

反馈上一版在本地高速吐字下仍有字符闪烁与多字闪动，希望复刻 Bob“高速卷帘展开 / 仅末尾 1～4 字柔和淡入”的平静观感；同时解决鼠标位于屏幕下方弹出迷你窗口时译文受限于底部距离被压在屏下/裁切的问题，使触底后锁定底边并向上增长。

### 变更

- `TranslationResultLabel.swift`：去除渐显前景色 `.deviceRGB` 转换（改用 `usingType(.componentBased)` 保持原生 P3/sRGB 亮度一致），将 `needsDisplay = true` 改为基于 `NSLayoutManager.boundingRect` 的局部脏矩形刷新；在 `StreamingFadeTracker` 中限制末尾最多 4 个 UTF-16 单元处于渐显期（`0.16s`、`0.18 -> 1.0`），并将 `StreamingTextPacer` 调整为 `28ms` 沉稳提交配 `0.075s` 快速追赶。
- `NSTextView+Height.m`：将容器宽度快路径容差从 `0.01` 放宽到 `0.5`，减少流式测量期间无意义的 `TextContainer` 宽度重置。
- `EZBaseQueryViewController.{h,m}`：将流式窗口平滑阻尼调柔和至 `7.5` 实现卷帘展开节奏，提取并应用 `+safeExpandedWindowFrameForCurrentFrame:targetHeight:maxWindowHeight:screenVisibleFrame:` 替代 `heightToScreenBottom` 硬截断——有余量时保持顶部锚定下展，触及屏幕可见底边后锁底并平滑上移顶边，且在 `updateStreamingWindowHeightSmoothly` 中校验完整 frame 差异。
- `MarkdownRendererTests.swift`、`ReverseTranslationTests.swift`：更新渐显尾部 4 字窗口、28ms 提交节拍及上下屏/多屏负坐标触底向上扩窗单元测试（并避免在 `#expect` 宏内直接调用值类型 `mutating` 方法 `advance`）。

### 设计意图

把此前“字慢窗快+全段半透明+`.deviceRGB` 转换”反向校准为“字定窗滑、仅尾字渐显、色域零转换”的 Bob 体感；同时用统一纯几何类方法驱动目标 frame 与每帧插值 frame，消除触底截断与向上延伸转折跳变。

### 验证

- `git diff --check`：通过
- `swiftc -parse Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift EasydictTests/Feature/Markdown/MarkdownRendererTests.swift EasydictTests/Feature/Query/ReverseTranslationTests.swift`：通过
- `clang -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror Easydict/objc/Utility/EZCategory/NSTextView+Height/NSTextView+Height.m`：通过
- `clang -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror -framework Cocoa`（窗口触底向上扩窗几何验证）：通过（`OBJC_WINDOW_GEOMETRY_PASSED`）
- `swiftc -parse-as-library -target arm64-apple-macos13.0` 运行时验证：通过（`ALL_SWIFT_RUNTIME_CHECKS_PASSED`）
- 独立 `research` subagent 两轮审查通过，无 P0–P3 缺陷；本地无 `Xcode.app`，已修复 Swift Testing `#expect` 宏内 `mutating` 调用编译错误并重跑 `git diff --check`、`swiftc -parse` 通过。
- GitHub Actions Run `47535817218` Attempt #1：`Build & Package (macOS Release)` 通过，`Test (macOS Debug)` 因上述测试宏编译错误失败。

### 受影响文件

- `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
- `Easydict/objc/Utility/EZCategory/NSTextView+Height/NSTextView+Height.m`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.h`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `docs/exec-plans/completed/2026-12/2026-12-05-bob-curtain-and-upward-window.md`
- `docs/histories/2026-12/2026-12-05-bob-curtain-and-upward-window.md`

### 后续事项

- 等待用户确认是否 `git push` 到 `origin perf/smooth-streaming-translation` 以触发 GitHub Actions 编译测试与实测。

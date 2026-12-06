## 2026-12-06 | 任务：调整流式字流缓冲与柔和淡入曲线

**Links:** `perf/smooth-streaming-translation`（基于提交 `573e1fb73170adc21d87c0b004b7ca8bb855e371`）

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

实测反馈限速 `SmoothDamp` 窗口展开效果较好，但单个字符依然出现得太快、像直接跳出来，希望进一步复刻类似 Bob 的「缓冲 + 渐渐出现」体感，并在完成后提交推送。

### 变更

- 在 `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift` 中调整 `StreamingTextPacer`：
  - 将 `activeCatchUpSeconds` 调整为 `0.24`、`finishingCatchUpSeconds` 调整为 `0.18`、`minActiveRate` 调整为 `18.0`、`minFinishingRate` 调整为 `32.0`、`velocityResponseRate` 调整为 `5.5`。
  - 增加软启动（低于 `minRate` 时从 `minRate` 起步平滑爬升）、空闲期指数衰减，以及 `flush()` 与非前缀 `snap` 路径下的 `smoothedVelocity = 0` 重置。
- 在 `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift` 中升级 `StreamingFadeTracker`：
  - 将淡入改为从 `0.0` 起步的 `0.30s` smoothstep 纯时间驱动淡入，并采用前向微错落（单调递增起始时间，首包最长 `0.08s` 错落）消除出生帧瞬亮。
  - 将同时活跃安全上限放宽至 `maxActiveUTF16Length = 64`，仅在最旧 `16` 个 UTF-16 单元（`distanceFromEnd > 48`）应用平滑退出斜坡，兼顾常规流式的纯时间渐显与超高速流式的无跳变退场。
- 在 `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift` 中更新并补充单元测试，覆盖软启动、120Hz 小数累积、非前缀 snap 后速度重置、smoothstep 时间曲线、首包后续单调性、>64 字符超高速退出斜坡及 `😀` 代理对边界保护。

### 设计意图

- 旧实现中 `0.18s` ease-out cubic 在前 33ms 即冲至 ~48% 透明度，且 `maxTrailingUTF16Length = 6` 的空间覆盖会在高速流式下 25–50ms 内将字符顶至满亮度，导致视觉上「字符直接跳出」。
- 改为 `0.30s` smoothstep（起点与终点斜率均为 0）搭配更深更温和的字流缓冲池后，常规速度下每个字符都能从 0% 柔和浮现；超高速流式仅在 64 字符安全窗口最旧 16 字符处做平滑收口，避免性能失控或边界闪烁，同时不改动既有的限速 `SmoothDamp` 窗口展开逻辑。

### 验证

- `git diff --check`：通过（exit 0）。
- `swiftc -parse Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`：通过（exit 0）。
- 独立 Swift 运行时脚本（`swiftc -module-cache-path /tmp/swift-module-cache -parse-as-library -target arm64-apple-macos13.0` 链接 `TranslationResultLabel.swift`）：通过（`ALL_SOFT_FADE_AND_PACER_CHECKS_PASSED`，覆盖 `StreamingTextPacer` 软启动/120Hz/RTL 40 帧收尾/snap 重置与 `StreamingFadeTracker` smoothstep/单调波/64 字符超高速斜坡/代理对边界）。
- 独立只读代码审查（两轮）：初审发现 1 个 P2（超高速 64 字符截断跳变）与 1 个 P3（snap 未重置速度），修复后复审通过且无残留 P0–P3 finding。
- 限制：本机仅安装 CommandLineTools 无完整 Xcode，未本地运行 `xcodebuild test` 与实机界面录制，完整编译测试依赖 GitHub Actions CI。

### 受影响文件

- `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
- `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
- `docs/histories/2026-12/2026-12-06-buffered-soft-fade-streaming.md`

### 后续事项

- 推送分支后等待 GitHub Actions 完成 `Test (macOS Debug)` 与 `Build & Package (macOS Release)` 并在真机上体验确认。

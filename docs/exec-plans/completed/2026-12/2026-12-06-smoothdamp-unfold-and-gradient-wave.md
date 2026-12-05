# 升级 120Hz 水平渐变渐显波与限速临界阻尼窗口展开（SmoothDamp）

- 状态：completed
- 创建日期：2026-12-06
- 完成日期：2026-12-06
- 负责人：0xr1ngs
- 关联 Issue/PR：none

## 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

## 背景

用户确认上一版（`46232797` / `2b2c8c8f`）体感显著改善，但与 Bob 仍有两处体验差距：
1. 28ms（~35Hz）文本批量提交叠加“超过 4 字硬切到 100% 不透明”，导致高速下仍有 35Hz 顿挫感与 `50% -> 100%` 透明度跳变；
2. 窗口平滑使用纯比例指数阻尼，差值较大时瞬间展开速度太快，很快追上生成尾端把跳字过程露了出来，缺乏 Bob 高速时“限速缓慢摊开已排完的折叠文本框”之观感。

## 目标与范围

- 目标结果：
  1. 恢复真 60/120Hz 逐帧平滑吐字（取消 28ms 降帧节流），将渐显波扩展到尾部 6 个 UTF-16 单元，按 `NSString.rangeOfComposedCharacterSequence(at:)` 完整保留代理对与组合字符，叠加同帧微错峰时间戳与 `max(timeAlpha, distanceAlpha)` 双重平滑渐显，消除透明度硬跳；
  2. 将窗口高度平滑升级为带最大速度上限的临界阻尼弹簧（`+smoothDampHeightFrom:to:velocity:smoothTime:maxSpeed:deltaTime:`，`smoothTime = 0.22`、`maxSpeed = 360.0`），高速时文本框完整排版超前于稳速下展的视口底边，复刻折叠展开体感并保持触底锁底向上扩展及平滑持续保护不变。
- 允许修改路径：
  - `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
  - `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.{h,m}`
  - `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
  - `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
  - `docs/exec-plans/`、`docs/histories/`
- 同任务 history：`docs/histories/2026-12/2026-12-06-smoothdamp-unfold-and-gradient-wave.md`
- 用户限制：本地验证审查后创建提交，不自动 push；测试文件中不在 `#expect(...)` 宏内直接调用 `mutating` 方法。
- 非目标：不新增需修改 `project.pbxproj` 的源文件。
- 验收标准：
  - `StreamingTextPacer`、`StreamingFadeTracker`（含 emoji 代理对边界）、及 `SmoothDamp` 单元/运行时测试通过；
  - `git diff --check`、`swiftc -parse`、`clang` macOS 13.0 编译与独立 Review 通过。

## 工作计划

1. 创建 active exec-plan。
2. 升级 `TranslationResultLabel.swift` 为 120Hz 推进 + 6 单元原子组合字符微错峰水平渐显波。
3. 在 `EZBaseQueryViewController.{h,m}` 实现 `SmoothDamp` 类方法、平滑进行中保护与 `stepStreamingWindowHeight` 接入。
4. 更新 `MarkdownRendererTests.swift` 与 `ReverseTranslationTests.swift`。
5. 运行本地校验与独立 Review，修复后归档文档并本地提交。

## 风险与决策

- **Swift Testing 宏兼容性**：避免在 `#expect(...)` 内直接调用 `pacer.advance(...)` 等 `mutating` 方法，先用 `let` 绑定返回值。
- **代理对原子性与平滑展开完整性**：`StreamingFadeTracker` 使用 `rangeOfComposedCharacterSequence(at:)` 确保不劈裂非 BMP emoji/组合字符；`shouldUseSmoothWindowHeightTransition` 纳入 `hasActiveStreamingWindowHeightSmoother`，防止快速流结束或次服务完成打断仍在以 360 pt/s 缓慢展开的卷帘动画。

## 进度

- [x] 创建 active exec-plan
- [x] 升级 `TranslationResultLabel` 120Hz 水平渐变渐显波
- [x] 实现窗口 `SmoothDamp` 限速临界阻尼展开
- [x] 更新单元测试
- [x] 本地验证、独立 Review、归档文档并本地提交

## 验证

- `git diff --check`：通过
- `swiftc -parse Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift EasydictTests/Feature/Markdown/MarkdownRendererTests.swift EasydictTests/Feature/Query/ReverseTranslationTests.swift`：通过
- `clang -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror -framework Cocoa`（窗口触底向上扩窗几何 + `SmoothDamp` 速度上限与无超调验证）：通过（`OBJC_WINDOW_GEOMETRY_PASSED`）
- `swiftc -parse-as-library -target arm64-apple-macos13.0`（120Hz pacer、6 单元水平渐显波、`"😀"`/`"a😀bcde"`/`"a😀bcdef"` 代理对保护与离屏窗口断言）：通过（`ALL_SWIFT_RUNTIME_CHECKS_PASSED`）
- 独立 `research` subagent 两轮 Review（识别并修复 P2 `F1` 代理对拆分、P2 `F2` `SmoothDamp` 展开中断与 P3 `F3` `nullable` 声明）：复审无 P0–P3 缺陷。
- 限制：本地无 `Xcode.app`，完整工程编译及 `xcodebuild test` 待推送后由 GitHub Actions `xcode-27` 执行。

## 完成条件

- 修改、测试、本地校验、独立 Review 均通过，文档归档并完成本地提交。

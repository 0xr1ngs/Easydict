## 2026-12-03 | 任务：优化长文本流式翻译顺滑度与云端打包流水线

**Links:** [执行计划](../../exec-plans/completed/2026-12/2026-12-03-smooth-streaming-translation.md)

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

定位并解决 Easydict 在翻译长文本时译文呈“一顿一顿跳出”、不如 Bob 顺滑的问题，补充定向单元测试，并配置 GitHub Actions 云端流水线自动执行编译、单测及打包上传可下载运行的 `Easydict.app`。

### 变更

- 将 `StreamService` 流式节流周期从 `0.3s` 降至 `0.04s`（同时将 `OCRTranslationStreamBuffer` 同步至 `0.04s`），重构 `throttledTranslateStream` 消除节流前逐 token 的重复 `updateResultText` 与全文 `<think>` 正则过滤，跳过无可见文本变化的重复中间帧，并在 `getFinalResultText(_:)` 中先过滤 `<think>` 标签再去外层引号。
- 在 `NSTextView+Height.m` 中为独立标签（非 `NSScrollView` 承载）直接复用自身 `NSLayoutManager` 与 `NSTextContainer` 测量指定宽度高度，避免每次流式刷新克隆整套 TextKit 对象重排全文。
- 在 `EZWordResultView` 与 `EZResultView` 新增结构守卫的原地流式刷新通道（`updateStreamingResultInPlace:` / `updateStreamingResultIfPossible:`），在纯文本与 Markdown 流式增长期间复用现有 `EZTranslationResultLabel` 与底部工具栏按钮并保留用户有效选区；`EZBaseQueryViewController` 在原地更新成功时走 `reloadData:NO`，并在存在活跃流式输出时以 `16ms` 合并直接无阻塞更新窗口高度。
- 在 `CodexStreamInvalidationTests.swift` 与 `ReverseTranslationTests.swift` 补充高频节流、隐藏 `<think>` 去重、空流 `.noResult` 错误及 `EZResultView` 原地复用子视图并增高的定向单元测试。
- 增强 `.github/workflows/build-macos.yml`，新增 `push` 与 `workflow_dispatch` 触发，并行在 `xcode-27` 云端 Runner 执行定向单元测试与 Release 版 `Easydict.app` Ad-hoc 签名、`ditto` 归档及 Artifact 上传。

### 设计意图

直接消除“300ms 慢节流 + 逐分片整行销毁重建子视图与克隆 TextKit 栈 + 窗口帧动画阻塞”三层真实瓶颈，对词典、HTML `WKWebView`、错误态、字号或窗口宽度变化保留全量重建回退边界；同时利用公开 Fork 的 GitHub Actions `xcode-27` 环境免去本机安装完整 Xcode 的成本，产出可直接下载运行的 Release 应用包。

### 验证

- `git diff --check`：通过（退出码 `0`）。
- `swiftc -parse`（覆盖全部 6 个修改的 Swift 源码与测试文件）：通过（退出码 `0`）。
- `clang -fobjc-arc -Wall -Wextra -Werror` 编译并运行 `NSTextView+Height.m` AppKit 实测断言：通过。
- YAML 语法校验（`build-macos.yml`）与内嵌签名脚本 `bash -n` / `plutil -lint` 校验：通过。
- `review` 独立代码审查：通过（Approved）。
- 云端 `xcode-27` 编译、单测与产物打包：推送任务分支后由 GitHub Actions `macOS Build` 工作流执行验收。

### 受影响文件

- `.github/workflows/build-macos.yml`
- `Easydict/Swift/Service/OpenAI/StreamService.swift`
- `Easydict/Swift/Service/OpenAI/StreamService+AsyncStream.swift`
- `Easydict/Swift/Service/OpenAI/StreamService+UpdateResult.swift`
- `Easydict/Swift/Service/OpenAI/StreamService+OCRTranslation.swift`
- `Easydict/objc/Utility/EZCategory/NSTextView+Height/NSTextView+Height.m`
- `Easydict/objc/ViewController/View/ResultView/EZResultView.h`
- `Easydict/objc/ViewController/View/ResultView/EZResultView.m`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.h`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `EasydictTests/Service/Codex/Service/CodexStreamInvalidationTests.swift`
- `docs/exec-plans/completed/2026-12/2026-12-03-smooth-streaming-translation.md`
- `docs/histories/2026-12/2026-12-03-smooth-streaming-translation.md`

### 后续事项

- 核对云端 GitHub Actions 运行通过后下载 `Easydict-macOS-arm64` 产物并在本机实测长文本流式翻译表现；若后续向上游仓库提交 PR，可按需剥离仅面向个人打包下载的工作流改动。

## 2026-12-03 | 任务：对齐 120Hz 流式合并周期与修复长文本列宽原地刷新

**Links:** [执行计划](../../exec-plans/completed/2026-12/2026-12-03-vsync-streaming-and-width-fix.md)

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

针对本地 `oMLX`（`12888` 端口）长文本流式翻译实测仍存在快速顿挫跳出、不如网页版 LLM 顺滑的问题，定位残余瓶颈并完成修复构建。

### 变更

- 将 `StreamService` 流式合并周期从 `0.04s`（`25 FPS`）降至 `0.008s`（`120 FPS`），`OCRTranslationStreamBuffer` 同步降至 `0.016s`，消除本地高速推理模型每 `40ms` 积攒多个 token 批量跳出的顿挫。
- 在 `TranslationResultLabel.updateDisplayedText()` 外层包裹单次 `textStorage.beginEditing()` / `endEditing()`，避免每次更新触发两次 TextKit 排版失效。
- 修复 `EZWordResultView.updateStreamingResultInPlace:` 在出现纵向滚动条或初始布局列宽调整时的回退问题，改为原地更新 `renderedViewWidth` 并重算 `labelSize` 约束，避免长文本流式过程退回 `reloadData:YES` 重建整行视图。
- 在 `EZBaseQueryViewController` 中使 `updateRowHeightsWithoutAnimation:` 返回实际行高变化状态：流式期间未折行时直接跳过冗余窗口布局重算；发生折行时在同一禁用隐式动画的 `CATransaction` 内同步更新行高与窗口高度，消除 `16ms` 跨帧二次跳动。
- 在 `ReverseTranslationTests.swift` 与 `CodexStreamInvalidationTests.swift` 补充列宽缩减原地刷新与 `120Hz` 节流上限测试。

### 设计意图

对齐高刷屏浏览器的 `requestAnimationFrame`（`8.3ms`）逐 token 帧同步模型，在保持已有词典/HTML/错误态安全回退边界的同时，消除长文本滚动条列宽差值触发的整行重建和折行时的跨帧错位跳动。

### 验证

- `git diff --check`：通过（退出码 `0`）。
- `swiftc -parse`（覆盖全部 6 个修改的 Swift 源码与测试文件）：通过（退出码 `0`）。
- `review` 独立代码审查与云端 GitHub Actions `xcode-27` 单测及 Release 打包验收。

### 受影响文件

- `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
- `Easydict/Swift/Service/OpenAI/StreamService.swift`
- `Easydict/Swift/Service/OpenAI/StreamService+UpdateResult.swift`
- `Easydict/Swift/Service/OpenAI/StreamService+OCRTranslation.swift`
- `Easydict/objc/ViewController/View/ResultView/EZResultView.m`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `EasydictTests/Service/Codex/Service/CodexStreamInvalidationTests.swift`
- `docs/exec-plans/completed/2026-12/2026-12-03-vsync-streaming-and-width-fix.md`
- `docs/histories/2026-12/2026-12-03-vsync-streaming-and-width-fix.md`

### 后续事项

- 由用户在本地 `oMLX`（`12888` 端口）实测新构建应用的长文本流式翻译表现。

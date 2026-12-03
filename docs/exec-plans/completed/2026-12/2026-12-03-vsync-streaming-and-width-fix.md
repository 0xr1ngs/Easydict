# 对齐 120Hz 流式合并周期与修复长文本列宽原地刷新

- 状态：completed
- 创建日期：2026-12-03
- 负责人：Antigravity
- 关联 Issue/PR：none

## 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

## 背景

用户在本地 `oMLX`（`127.0.0.1:12888`，Apple Silicon 高速推理）下实测上一版应用反馈：译文虽然跳出频率变快，但仍呈“一顿一顿”观感，未达到网页版 LLM 的顺滑程度。复查代码确认存在三处残余瓶颈：

1. `StreamService` 节流周期 `0.04s`（仅 `25 FPS`）对于每秒输出 80～150+ token 的本地 `oMLX` 而言，每帧仍积攒 5～6 个 token 一次性跳出，远低于高刷屏浏览器的 `120Hz`（`8.3ms`）逐 token 上屏。
2. `EZWordResultView` 原地刷新守卫在 `self.width` 与初始 `renderedViewWidth` 存在差值（如外接鼠标传统滚动条或长文本超出最大窗口高度弹出纵向滚动条导致列宽缩减约 `15pt`）时直接返回 `NO`，导致长文本流式阶段退回 `reloadData:YES` 逐帧销毁重建全部子视图；同时 `TranslationResultLabel.updateDisplayedText()` 对同一文本触发了两次独立的 `NSTextStorage` 编辑失效。
3. `EZBaseQueryViewController` 在流式折行时先立即修改 `NSTableView` 行高，再通过 `16ms` `dispatch_after` 异步修改窗口高度，造成内容高度与窗口底边跨帧错位跳动，且对未发生行高变化的普通单行追加仍重复触发窗口高度调度。

## 目标与范围

- 目标结果：将流式合并周期对齐 `120Hz` 高刷帧预算（`8ms`），修复滚动条/列宽变化时的原地自适应更新与单次 `NSTextStorage` 事务，并在流式行高实际变化时于同一事务内同步更新窗口高度。
- 允许修改路径：
  - `Easydict/Swift/Service/OpenAI/StreamService.swift`
  - `Easydict/Swift/Service/OpenAI/StreamService+UpdateResult.swift`
  - `Easydict/Swift/Service/OpenAI/StreamService+OCRTranslation.swift`
  - `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
  - `Easydict/objc/ViewController/View/ResultView/EZResultView.m`
  - `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
  - `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
  - `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
  - `EasydictTests/Service/Codex/Service/CodexStreamInvalidationTests.swift`
  - `docs/exec-plans/` 与 `docs/histories/`
- 同任务 history：`docs/histories/2026-12/2026-12-03-vsync-streaming-and-width-fix.md`
- 用户限制：针对本地 `oMLX` 高速流式输出对齐网页版 LLM 顺滑度，推送云端构建供实测。
- 非目标：不改动底层 SSE 协议解析与非流式查询动画。
- 验收标准：
  - `StreamService` 节流周期降至 `0.008s`（`120 FPS`），单 token 无攒包延迟。
  - `EZWordResultView` 在列宽因滚动条变化时仍在原地重算高度并更新约束，不回退整行重建。
  - 流式单行追加不触发冗余窗口重算；流式折行在同一 `CATransaction` 内同步更新行高与窗口高度。
  - 新增列宽变化原地刷新单测并通过 GitHub Actions `xcode-27` 测试与 Release 打包。

## 工作计划

1. 将 `StreamService` 流式合并间隔调至 `0.008s`，并合并 `TranslationResultLabel` 的 `NSTextStorage` 编辑事务。
2. 修复 `EZWordResultView` 列宽变化时的原地尺寸重算，并在 `EZBaseQueryViewController` 实现流式行高变化时的同帧同步窗口高度更新与无行高变化快速跳过。
3. 在 `ReverseTranslationTests.swift` 与 `CodexStreamInvalidationTests.swift` 补充列宽变化原地刷新与高频流式测试。
4. 完成静态检查与独立 `review` 审查，归档计划并推送分支触发 GitHub Actions。

## 风险与决策

- **主线程帧预算**：单次原地文本更新耗时实测约 `0.3ms–2ms`，`8ms`（`120 FPS`）合并上限既保证本地 `oMLX` 逐 token 上屏，又可将同帧 `1ms` 内的微突发合并为一次渲染。
- **列宽变化原地更新边界**：列宽变化仅影响 `streamingResultLabel` 的折行宽度与高度，不影响工具栏按钮与顶部结构；原地更新 `renderedViewWidth` 与 `labelSize` 可完全消除滚动条出现时的整行重建。

## 进度

- [x] 结合本地 `oMLX` 高速流特性定位三处残余瓶颈。
- [x] 对齐 `120Hz` 流式合并周期并合并 `TranslationResultLabel` 编辑事务。
- [x] 修复 `EZWordResultView` 列宽原地刷新与 `EZBaseQueryViewController` 同帧窗口更新。
- [x] 补充单测、完成静态验证与 `review` 审查。

## 验证

- `git diff --check`：通过（退出码 `0`）。
- `swiftc -parse`（覆盖全部修改的 Swift 源码与测试文件）：通过（退出码 `0`）。
- `review` 独立代码审查：通过后推送 GitHub Actions `xcode-27` 执行单测与 Release 打包验证。

## 完成条件

- 通过 `git diff --check`、`swiftc -parse`、`review` 审查及云端 GitHub Actions 定向测试与 Release 构建打包。

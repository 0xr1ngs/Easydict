# 重做长文本流式翻译展示管道（DisplayLink 平滑吐字、尾部渐显、增量渲染与窗口高度平滑跟随）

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

此前两轮优化将流式节流间隔从 `0.3s` 降至 `0.04s` 再到 `0.008s`，并改用原地文本刷新与 `0ms` 窗口同步，但实测在本地 `oMLX`（端口 `12888`）流式输出长文本时仍表现为“更频繁地一顿一顿跳出文字”。根本原因在于：
1. SSE chunk 到来本身就是离散且不均匀的（每次吐出 1～4 字或成批到达），直接将 raw chunk 覆盖文本框只会导致字符以 0→1 硬切方式块状蹦出；
2. 缺乏 Gemini 网页端那样的新增字符尾部渐显（trailing fade-in）过渡；
3. `EZLabel.setText:` 先执行 `self.string = displayText;` 后全量重设 `textStorage`，且 `MarkdownLabel` / `TranslationResultLabel` 每帧全篇重解析 Markdown 与段首方向正则，随译文变长导致主线程帧率抖动；
4. 换行触发窗口高度变化时直接 0ms 硬跳，导致卡片与底部栏顿挫下移。

## 目标与范围

- 目标结果：将长文本流式翻译从“原始 chunk 直出”重构为 DisplayLink 驱动的平滑吐字 + 尾部渐显 + 流式增量渲染 + 窗口高度连续平滑跟随。
- 允许修改路径：
  - `Easydict/objc/ViewController/View/EZLabel/EZLabel.{h,m}`
  - `Easydict/Swift/Feature/Markdown/{MarkdownBlockParser,MarkdownRenderer,MarkdownLabel,TranslationResultLabel}.swift`
  - `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.{h,m}`
  - `Easydict/objc/ViewController/View/ResultView/EZResultView.{h,m}`
  - `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
  - `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
  - `.github/workflows/build-macos.yml`
  - `docs/exec-plans/`、`docs/histories/`
- 同任务 history：`docs/histories/2026-12/2026-12-05-smooth-streaming-presentation.md`
- 用户限制：按“DisplayLink 平滑吐字 + 尾部淡入渐显 + 增量渲染 + 高度平滑跟随”方向重做；提交前不自动 push。
- 非目标：不新增需修改 `project.pbxproj` 的独立源文件；不改变非流式词典或网页结果展示路径。
- 验收标准：
  - 新增/扩展的 Markdown 增量解析、`StreamingTextPacer`、`StreamingFadeTracker` 等单元测试完备；
  - `git diff --check`、`swiftc -parse`、macOS 13.0 deployment target 编译验证、ObjC 语法检查与 YAML 校验通过；
  - 独立 Review 无未修复有效缺陷。

## 工作计划

1. 创建 active exec-plan 并消除 `EZLabel` 双重 `NSTextStorage` 重置。
2. 在 `MarkdownBlockParser` / `MarkdownRenderer` / `MarkdownLabel` 中实现稳定前缀切分与 `MarkdownStreamingCache` 增量渲染。
3. 在 `TranslationResultLabel` 中实现 `StreamingTextPacer`、`StreamingFadeTracker`、`StreamingFrameDriver` 与尾部渐显、局部段落方向更新。
4. 在 `EZWordResultView`、`EZResultView` 与 `EZBaseQueryViewController` 中接入异步平滑吐字高度回调、连续指数阻尼窗口高度跟随及流式列宽原地刷新保护。
5. 补充 `MarkdownRendererTests` 用例并在 CI 工作流中纳入该测试集。
6. 运行本地静态/编译验证与独立 Review，修复问题后更新 history、归档 plan 并创建本地提交。

## 风险与决策

- **不新增源码文件**：本地无 `Xcode.app`，为避免手动编辑 `project.pbxproj` 引入引用错误，新增 Swift 辅助类型均内置于 `Easydict/Swift/Feature/Markdown/` 已有编译单元中。
- **macOS 13.0 部署目标兼容性**：主 Target `MACOSX_DEPLOYMENT_TARGET = 13.0`，`CADisplayLink` 仅在 macOS 14.0+ 可用。所有类存储属性统一使用 `AnyObject?`（Swift）/ `id`（ObjC），并配 `if #available(macOS 14.0, *)` / `@available(macOS 14.0, *)` 运行时判断及 60Hz `Timer` / `NSTimer` `.common` 模式回退。
- **文本选中与可测试性**：尾部渐显采用 `NSLayoutManager.addTemporaryAttributes` 仅作用于绘制期透明度，不改动 `textStorage` 正文与属性；当 `window == nil` 或开启 Reduce Motion 时直接同步落盘显示，确保无窗口单元测试行为确定。

## 进度

- [x] 创建 active exec-plan
- [x] `EZLabel` 去重优化
- [x] Markdown 稳定前缀与增量缓存
- [x] `TranslationResultLabel` 平滑吐字与尾部渐显
- [x] `EZWordResultView` / `EZResultView` / `EZBaseQueryViewController` 协同与平滑窗口高度
- [x] 单元测试与 CI 配置更新
- [x] 本地验证与独立 Review
- [x] 归档 plan、更新 history 并创建本地提交

## 验证

- `git diff --check`：通过（零空白/冲突标记）。
- `swiftc -parse Easydict/Swift/Feature/Markdown/MarkdownBlockParser.swift Easydict/Swift/Feature/Markdown/MarkdownRenderer.swift Easydict/Swift/Feature/Markdown/MarkdownLabel.swift Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`：通过。
- `clang -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror`（临时验证 harness，覆盖 macOS 13.0 可用性隔离与 `EZDisplayLinkProxy`/`EZLabel` 接口）：通过。
- `swiftc -parse-as-library -target arm64-apple-macos13.0`（编译 `MarkdownBlockParser.swift`、`MarkdownInlineRenderer.swift`、`MarkdownRenderer.swift`、`MarkdownLabel.swift`、`TranslationResultLabel.swift` 与 `EZLabel` ObjC shim 并运行 headless + 离屏 `NSWindow` 运行时检查）：通过（输出 `ALL_SWIFT_RUNTIME_CHECKS_PASSED`）。
- `ruby -ryaml -e 'YAML.load_file(".github/workflows/build-macos.yml")'`：通过。
- 独立代码审查（`research` subagent）两轮审查：首轮定位 1 个 P1（跨编码 `String.Index` 切片）、3 个 P2（RTL 段落对齐粘滞、流式窗口高度与 `animator` 竞态、有序列表嵌套缩进代码块切分）与 2 个 P3，修复后复审无剩余 P0–P3 缺陷。
- 限制：本地未安装 `Xcode.app`（`xcodebuild` 不可用），完整 Xcode 工程联动编译及 `xcodebuild test` 需交由 GitHub Actions `xcode-27` 流水线运行。

## 完成条件

- 所有计划内代码与测试完成，本地编译/静态验证及独立 Review 通过。
- History 与 Plan 归档更新完成，并按 `git-commit` 规范创建本地提交。

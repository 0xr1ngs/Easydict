## 2026-12-05 | 任务：重做长文本流式翻译展示管道

**Links:** Plan: `docs/exec-plans/completed/2026-12/2026-12-05-smooth-streaming-presentation.md`

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

反馈此前仅靠缩短节流间隔仍呈“块状跳字”，要求按“DisplayLink 缓冲平滑吐字 + 尾部淡入渐显 + 增量渲染 + 窗口高度平滑跟随”方向重做流式翻译展示效果。

### 变更

- `EZLabel.{h,m}`：移除 `setText:` 中多余的 `self.string = displayText;` 双重渲染，增加相等文本早退，并新增 `updateStoredTextWithoutRendering:` 供增量流式更新同步 `text` 属性。
- `MarkdownBlockParser.swift`、`MarkdownRenderer.swift`、`MarkdownLabel.swift`：新增块级稳定前缀切分 `splitStablePrefix(in:)`（保护围栏代码块、块级数学公式及含缩进嵌套块的连续列表，兼容 CRLF）与 `MarkdownStreamingCache`，流式更新期间仅增量重渲染及 diff 尾部活跃段落。
- `TranslationResultLabel.swift`：新增 `StreamingTextPacer`（120Hz 小数累计追赶与 Markdown 边界前瞻）、`StreamingFadeTracker`（0.22s 三次 ease-out 渐显时间窗，基于 `NSLayoutManager.addTemporaryAttributes` 仅作用于绘制透明度而不干扰文本选中与排版）、`StreamingFrameDriver`（macOS 14+ `CADisplayLink` / macOS 13 60Hz `Timer`），并改为局部受影响段落更新书写方向与对齐方式。
- `EZWordResultView.{h,m}`、`EZResultView.{h,m}`、`EZBaseQueryViewController.m`：将流式网络推送解耦进 `setStreamingTargetText:markdownEnabled:isStreamFinished:`，仅在 pacer 推动实际换行时触发 `streamingHeightDidChangeBlock`，并加入 `EZDisplayLinkProxy` 驱动的指数阻尼窗口高度平滑跟随、流式呈现期间防动画锁竞态及滚动条宽度变化原地刷新。
- `MarkdownRendererTests.swift` 与 `.github/workflows/build-macos.yml`：补充稳定前缀切分、增量 Markdown 等价性、pacer/fade、RTL 中性前缀对齐及无窗口同步行为测试，并将 `MarkdownRendererTests` 纳入 CI `Test (macOS Debug)`。

### 设计意图

把“网络 SSE chunk 接收速率”与“屏幕展示帧率/视觉呈现”彻底解耦：网络层继续快收聚合，UI 层由显示器刷新率驱动均匀吐字、渐显过渡、冻结历史段落与柔顺扩展窗口，从根本上消除块状蹦字、长文卡顿与整卡跳动，同时严格保持 `MACOSX_DEPLOYMENT_TARGET = 13.0` 与无窗口单元测试的同步确定性。

### 验证

- `git diff --check`：通过
- `swiftc -parse Easydict/Swift/Feature/Markdown/MarkdownBlockParser.swift Easydict/Swift/Feature/Markdown/MarkdownRenderer.swift Easydict/Swift/Feature/Markdown/MarkdownLabel.swift Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`：通过
- `clang -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror`（macOS 13 可用性隔离与弱代理验证 harness）：通过
- `swiftc -parse-as-library -target arm64-apple-macos13.0` 编译真实现有 Swift 文件并运行离屏窗口与 headless 验证程序：通过（`ALL_SWIFT_RUNTIME_CHECKS_PASSED`）
- `ruby -ryaml -e 'YAML.load_file(".github/workflows/build-macos.yml")'`：通过
- 独立 `research` subagent 代码审查：首轮发现并修复 1 个 P1、3 个 P2 与 2 个 P3 问题，复审通过，无剩余未决缺陷
- 本地未安装 `Xcode.app`，未直接执行 `xcodebuild test`

### 受影响文件

- `.github/workflows/build-macos.yml`
- `Easydict/Swift/Feature/Markdown/MarkdownBlockParser.swift`
- `Easydict/Swift/Feature/Markdown/MarkdownLabel.swift`
- `Easydict/Swift/Feature/Markdown/MarkdownRenderer.swift`
- `Easydict/Swift/Feature/Markdown/TranslationResultLabel.swift`
- `Easydict/objc/ViewController/View/EZLabel/EZLabel.h`
- `Easydict/objc/ViewController/View/EZLabel/EZLabel.m`
- `Easydict/objc/ViewController/View/ResultView/EZResultView.h`
- `Easydict/objc/ViewController/View/ResultView/EZResultView.m`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.h`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `EasydictTests/Feature/Markdown/MarkdownRendererTests.swift`
- `docs/exec-plans/completed/2026-12/2026-12-05-smooth-streaming-presentation.md`
- `docs/histories/2026-12/2026-12-05-smooth-streaming-presentation.md`

### 后续事项

- 等待用户确认推送分支到远端以触发 GitHub Actions (`xcode-27`) 完整编译、单元测试及 Release 打包实测。

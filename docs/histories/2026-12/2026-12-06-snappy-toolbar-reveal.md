## 2026-12-06 | 任务：消除流式底部工具栏出现停顿并加快至 0.08s 轻快展开淡入

**Links:** `perf/smooth-streaming-translation`（基于提交 `7bc9cadb08364c3b291136a558e7c18e9c46ffda`）

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

实测反馈底部工具栏在流式结束后会先停顿约 0.5 秒才出现，且展开和淡入偏慢，希望消除停顿并将展开与淡入收紧到 `0.08s`，完成后直接提交推送。

### 变更

- 在 `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m` 中：
  - 新增 `kStreamingToolbarRevealLeadDistance = 8.0` 与 `isReadyToRevealStreamingToolbar`，在流式结束且缓冲字符追平后，只要正文展开剩余距离 `<= 8pt` 即提前衔接展开工具栏，跳过临界阻尼弹簧尾段的慢爬停顿。
  - 新增 `kStreamingToolbarRevealSmoothTime = 0.08` 与 `isRevealingStreamingToolbar` 状态位，使工具栏 `+24pt` 展开改用 `0.08s` 轻快 `SmoothDamp`，并在收敛/snap/重建时自动复位。
  - 将 `kStreamingToolbarFadeDuration` 从 `0.22s` 调整为 `0.08s`。
- 在 `EasydictTests/Feature/Query/ReverseTranslationTests.swift` 中收紧单元测试，验证提前 `<= 8pt` 触发（上下界）、`isRevealingStreamingToolbar` 生命周期、进入 `+24pt` 工具栏区后正文零裁切以及 `0.08s` 展开在 45 帧（0.75s）内快速收敛复位。

### 设计意图

- 此前严格等待 `SmoothDamp` 收敛到 `< 0.5pt` 才触发工具栏显示，导致肉眼已静止的尾段多等约 0.4–0.5 秒；改为在剩余 `<= 8pt` 时携带正向速度无缝衔接，并将工具栏展开与淡入同步缩短至 `0.08s`，既消除停顿又保持与外层窗口 1:1 同帧锁步且不裁切正文。

### 验证

- `git diff --check`：通过。
- `swiftc -parse EasydictTests/Feature/Query/ReverseTranslationTests.swift`：通过。
- 独立只读代码审查：无 P0–P2 缺陷；按审查建议补充了早触发上界与 `isRevealingStreamingToolbar` 步进复位测试断言并复查。
- 限制：本机无完整 Xcode，完整 `xcodebuild test` 与真机视觉体验依赖 GitHub Actions CI。

### 受影响文件

- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `docs/histories/2026-12/2026-12-06-snappy-toolbar-reveal.md`

### 后续事项

- 推送分支后等待 GitHub Actions 完成 `Test (macOS Debug)` 与 `Build & Package (macOS Release)` 并在真机上体验确认。

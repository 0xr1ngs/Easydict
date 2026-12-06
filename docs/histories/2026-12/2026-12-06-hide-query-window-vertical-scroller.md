## 2026-12-06 | 任务：隐藏查询窗口外层垂直滚动条

**Links:** `perf/smooth-streaming-translation`（基于提交 `8b0e72f05350440fce00cd9c446e09c59b7eccf5`）

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

实测发现流式翻译窗口增长期间最右侧会浮现整个窗口的垂直滑动条并随窗口拉长、生成结束后消失，选择方案 B 直接隐藏查询窗口外层垂直滑动条（保留触控板与鼠标滚轮上下滚动）。

### 变更

- 在 `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m` 中将外层 `scrollView.hasVerticalScroller` 设置为 `NO` 并移除不再需要的 `verticalScroller.controlSize` 配置，彻底消除流式增长期间右侧滚动条闪现及潜在占位挤宽。
- 在 `EasydictTests/Feature/Query/ReverseTranslationTests.swift` 的 `floatingQueryWindowsUseBorderlessCompactCornerRadius()` 中补充断言校验外层 `scrollView.hasVerticalScroller == false`。

### 设计意图

- AppKit 的 `NSScrollView` 在 `hasVerticalScroller = NO` 时仍完整支持鼠标滚轮与触控板上下滚动，且不会出现悬浮滚动条闪现或传统模式下占用内容区宽度的情况；输入框内部的滚动条（`EZQueryView`）保持不变。

### 验证

- `git diff --check`：通过。
- `swiftc -parse EasydictTests/Feature/Query/ReverseTranslationTests.swift`：通过。
- 限制：本机仅安装 CommandLineTools 无完整 Xcode，完整 `xcodebuild test` 与真机界面验收需推送后由 CI 或 Xcode 执行。

### 受影响文件

- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `docs/histories/2026-12/2026-12-06-hide-query-window-vertical-scroller.md`

### 后续事项

- 本次仅创建本地提交，未执行 push。

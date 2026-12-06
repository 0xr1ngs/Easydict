## 2026-12-06 | 任务：缩小查询界面圆角并在自定义服务配置增加模型名称显示开关

**Links:** 归档计划 [`docs/exec-plans/completed/2026-12/2026-12-06-corner-radius-and-model-name-toggle.md`](../../exec-plans/completed/2026-12/2026-12-06-corner-radius-and-model-name-toggle.md)

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

### 用户请求

1. 将当前略大的 UI 圆角缩小一点。
2. 在设置中的自定义服务配置页增加一个开关，控制是否展示模型的具体名称，且默认不展示。

### 变更

- **缩小窗口与卡片圆角**：
  - 在 `Easydict/App/EZConst.h` 中将 `EZCornerRadius_8` 替换为 `EZCornerRadius_6 = 6` 并新增 `EZWindowCornerRadius_10 = 10`，同步更新 `EZSelectLanguageCell.m`、`EZCommonView.m`、`EZQueryView.m`、`EZResultView.m`、`EZWordResultView.m` 与 `EZBaseQueryViewController.m`。
  - 在 `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryWindow.m` 与 `EZBaseQueryViewController.m` 中，将本就隐藏系统红黄绿按钮的迷你/固定悬浮窗改为无边框可缩放悬浮面板（`NSWindowStyleMaskBorderless | NSWindowStyleMaskResizable | NSWindowStyleMaskNonactivatingPanel`），由内容根视图提供 `10pt` 圆角、`clipsToBounds`（macOS 14+）与 `0.5pt` 自适应浅深色边框，将 `EZTitlebar` 承载于顶部 `28pt` 区域，并在动画收尾与手动缩放时刷新阴影、覆写 `validateUserInterfaceItem:` / `performClose:` 保持 `Cmd+W` 关闭体验；主窗口 `EZMainQueryWindow` 保留原生标题栏样式。
- **自定义服务模型名称显示开关（默认关闭）**：
  - 在 `Easydict/Swift/Feature/Configuration/ServiceConfigurationKey.swift` 新增 `showModelName`。
  - 在 `Easydict/Swift/Service/OpenAI/StreamService.swift` 新增 `defaultShowModelName`（默认 `true`）、`showModelNameKey` 与 `showModelName`；在 `Easydict/Swift/Service/CustomOpenAI/CustomOpenAIService.swift` 中覆写 `defaultShowModelName = false` 并开启 `showModelNameToggle: true`。
  - 在 `Easydict/Swift/View/SettingView/Tabs/ServiceConfigurationView/StreamConfigurationView.swift` 增加「显示模型名称」开关，切换时通过新增通知 `Notification.Name.serviceModelNameDisplayDidChange`（`Notification+Name.swift`）实时通知结果视图。
  - 在 `Easydict/objc/ViewController/View/ResultView/EZResultView.m` 中监听该通知（并在 `dealloc` 清理观察者），根据 `service.showModelName` 动态显隐 `serviceModelButton` 并收拢宽度至 `0`。
  - 在 `Easydict/App/Localizable.xcstrings` 为 `service.configuration.custom_openai.show_model_name.{title,footnote}` 补齐全部 7 个 locale 翻译。
- **单元测试**：
  - 在 `EasydictTests/Feature/Query/ReverseTranslationTests.swift` 新增 `customOpenAIModelNameDefaultsHiddenAndHonorsToggle()`（验证自定义服务默认隐藏、实时开关切换、非自定义服务默认显示、卡片 `6pt` 圆角与 `Defaults.reset` 清理）及 `floatingQueryWindowsUseBorderlessCompactCornerRadius()`（验证迷你无边框 `10pt` 面板与主窗口原生样式契约）。

### 设计意图

- macOS 26/27 SDK 下带 `NSWindowStyleMaskTitled` 的窗口会强制应用 ~24–26pt 的大圆角，而项目又需避免覆写私有 `_cornerMask` 以防 WindowServer 高 GPU；将隐藏了红黄绿按钮的悬浮查询面板切换为标准无边框可缩放面板配合 `10pt` 外圆角 + `6pt` 内卡片圆角，视觉紧凑且兼容 macOS 13–27。
- 使用独立轻量通知 `serviceModelNameDisplayDidChange` 刷新 `serviceModelButton`，避免复用 `.serviceHasUpdated` 触发整卡重置清空正在查看的翻译结果。

### 验证

- `git diff --check`：通过。
- `swiftc -parse`（全部改动 Swift 源码与测试文件）：通过。
- `Easydict/App/Localizable.xcstrings` JSON 与 7 locale 校验：通过。
- `clang -x objective-c -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror -Wno-unused-const-variable -include Cocoa/Cocoa.h Easydict/App/EZConst.h`：通过；全库零残留 `EZCornerRadius_8`。
- 独立只读审查两轮：修复阴影刷新、`Cmd+W` 支持、macOS 14+ `clipsToBounds` 及测试清理/覆盖后复审确认无 P0–P3 finding。
- 限制：本机仅安装 CommandLineTools 无完整 Xcode，未本地运行 `xcodebuild test` 与真机界面截图，完整构建与测试待推送后由 CI 验证。

### 受影响文件

- `Easydict/App/EZConst.h`
- `Easydict/App/Localizable.xcstrings`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryWindow.m`
- `Easydict/objc/ViewController/Window/BaseQueryWindow/EZBaseQueryViewController.m`
- `Easydict/objc/ViewController/Cell/EZSelectLanguageCell.m`
- `Easydict/objc/ViewController/View/CommonView/EZCommonView.m`
- `Easydict/objc/ViewController/View/QueryView/EZQueryView.m`
- `Easydict/objc/ViewController/View/ResultView/EZResultView.m`
- `Easydict/objc/ViewController/View/WordResultView/EZWordResultView.m`
- `Easydict/Swift/Feature/Configuration/ServiceConfigurationKey.swift`
- `Easydict/Swift/Utility/Extensions/Notification/Notification+Name.swift`
- `Easydict/Swift/Service/OpenAI/StreamService.swift`
- `Easydict/Swift/Service/CustomOpenAI/CustomOpenAIService.swift`
- `Easydict/Swift/View/SettingView/Tabs/ServiceConfigurationView/StreamConfigurationView.swift`
- `EasydictTests/Feature/Query/ReverseTranslationTests.swift`
- `docs/exec-plans/completed/2026-12/2026-12-06-corner-radius-and-model-name-toggle.md`
- `docs/histories/2026-12/2026-12-06-corner-radius-and-model-name-toggle.md`

### 后续事项

- 本次未执行 push；用户确认后可推送分支触发 GitHub Actions 编译打包并在真机验收界面圆角与设置开关。

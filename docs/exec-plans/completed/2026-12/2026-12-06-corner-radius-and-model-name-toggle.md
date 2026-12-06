# 缩小查询界面圆角并在自定义服务配置增加模型名称显示开关

- 状态：completed
- 创建日期：2026-12-06
- 负责人：Antigravity
- 关联 Issue/PR：none

## 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

## 背景

用户反馈两处体验优化：
1. 当前 macOS 26/27（Liquid Glass SDK）下，迷你/固定悬浮查询窗口沿用 `NSWindowStyleMaskTitled` 导致外层窗口圆角过大（约 24–26pt），同时内部卡片圆角（`8pt`）也略大，希望整体缩小一点，使界面更紧凑利落。
2. 设置中的「自定义 OpenAI」服务配置缺少控制是否在结果卡片标题栏展示具体模型名称的开关，希望增加该开关且默认关闭（不展示模型具体名称）。

## 目标与范围

- 目标结果：
  1. 缩小内部查询卡片圆角（`EZCornerRadius_8` `8pt` → `EZCornerRadius_6` `6pt`），并将本就隐藏系统红黄绿按钮的悬浮面板（`EZMiniQueryWindow`、`EZFixedQueryWindow`）改为无边框可缩放悬浮面板，由内容根视图提供精致的 `10pt` 外圆角与 `0.5pt` 自适应浅深色边框，消除 macOS 26/27 过大的系统标题栏圆角（不覆写 `_cornerMask`，避免 WindowServer GPU 退化）。
  2. 在自定义服务（`CustomOpenAIService`）配置页增加「显示模型名称」开关（默认 `false`），支持实时刷新已打开结果卡片的 `serviceModelButton` 显隐与宽度；非自定义服务保持原有默认显示行为不变。
  3. 补齐 `Localizable.xcstrings` 中全部 7 个受支持 locale 的本地化文案。
- 允许修改路径：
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
  - `docs/exec-plans/`、`docs/histories/`
- 同任务 history：`docs/histories/2026-12/2026-12-06-corner-radius-and-model-name-toggle.md`
- 用户限制：未要求 push，仅完成验证、审查与本地提交。
- 非目标：不改动主窗口 `EZMainQueryWindow` 的系统红黄绿标题栏样式；不修改其他内置 AI 服务默认显示模型名称的行为。
- 验收标准：
  - 迷你/固定悬浮窗口外圆角为 `10pt` 且保留拖动、缩放、`Cmd+W` 关闭与实时阴影，内部卡片统一为 `6pt` 圆角。
  - 自定义 OpenAI 服务默认 `showModelName == false`，设置页中提供开关；关闭时结果卡片标题栏隐藏模型按钮且宽度收拢为 `0`，开启后立即显示模型按钮并可点击切换模型。
  - 其他内置流式服务（如 OpenAI / DeepSeek / Ollama）默认仍显示模型名称。

## 工作计划

1. 更新 `EZConst.h` 为 `EZCornerRadius_6 = 6` 与 `EZWindowCornerRadius_10 = 10`，同步更新所有查询卡片圆角及 `EZBaseQueryWindow` / `EZBaseQueryViewController` 无边框悬浮面板圆角、裁剪、`Cmd+W` 关闭、阴影刷新与标题栏承载。
2. 在 `ServiceConfigurationKey`、`StreamService`、`CustomOpenAIService`、`StreamConfigurationView`、`Notification+Name`、`EZResultView` 实现模型名称显示开关、默认关闭策略与实时通知刷新，并更新 `Localizable.xcstrings` 全部 7 个 locale。
3. 补充单元测试覆盖自定义服务默认隐藏、开启后显示、非自定义服务默认显示、卡片圆角与悬浮/主窗口样式契约。
4. 运行本地语法、JSON 及头文件检查，并完成独立只读代码审查与复验。
5. 归档计划、更新 history、完成本地提交并校验。

## 风险与决策

- **不覆写 `_cornerMask`**：项目在 `EZWindowPatch.m` 专门修复了 macOS 26 Tahoe 上覆写 `_cornerMask` 导致 WindowServer 高 GPU 的问题，因此采用标准 `NSWindowStyleMaskBorderless | NSWindowStyleMaskResizable | NSWindowStyleMaskNonactivatingPanel` + `contentView.layer.cornerRadius = 10`（配合 macOS 14+ `clipsToBounds = YES`、`applyWindowHeightAnimated:` / live resize `invalidateShadow` 及 `validateUserInterfaceItem:` / `performClose:` 支持 `Cmd+W`），安全且兼容 macOS 13–27。
- **不复发清空查询**：不使用会重建结果的 `.serviceHasUpdated`，新增轻量通知 `.serviceModelNameDisplayDidChange` 仅刷新 `EZResultView.updateServiceModelButton`，切换设置时不清空当前翻译结果。
- **主窗口保留原生标题栏**：`EZMainQueryWindow` 需保留系统红黄绿关闭/最小化/缩放按钮，因此仍使用 `NSWindowStyleMaskTitled`，仅收紧其内部卡片圆角为 `6pt`。

## 进度

- [x] 更新窗口与内部卡片圆角
- [x] 实现自定义服务模型名称显示开关、实时刷新与多语言本地化
- [x] 补充单元测试并完成本地验证
- [x] 完成两轮独立代码审查并修复全部 4 项 finding（`REV-01`–`REV-04`）
- [x] 归档计划、记录历史并创建本地提交

## 验证

- `git diff --check`：通过。
- `swiftc -parse`（全部改动 Swift 源码与测试）：通过。
- `Easydict/App/Localizable.xcstrings` JSON 合法性与 7 locale 完整性校验：通过。
- `clang -x objective-c -fsyntax-only -fobjc-arc -mmacosx-version-min=13.0 -Wall -Wextra -Werror -Wno-unused-const-variable -include Cocoa/Cocoa.h Easydict/App/EZConst.h`：通过；全库零残留 `EZCornerRadius_8`。
- 独立只读代码审查两轮：修复 `REV-01`（无边框窗动画与缩放阴影刷新）、`REV-02`（无边框窗 `Cmd+W` 支持）、`REV-03`（macOS 14+ `clipsToBounds`）与 `REV-04`（无边框/主窗口测试与 `Defaults.reset` 清理），复审无残留 P0–P3 finding。
- 限制：本机无完整 Xcode，完整 `xcodebuild test` 与真机界面截图验收需在推送触发 CI 或具备 Xcode 环境后执行。

## 完成条件

- 功能与测试完成，本地检查通过，独立代码审查无残留 P0–P3 finding，计划已归档，history 已记录，本地提交校验通过。

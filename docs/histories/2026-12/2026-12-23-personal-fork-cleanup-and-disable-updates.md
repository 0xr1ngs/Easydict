## 2026-12-23 | 任务：说明个人自用分支并移除上游更新检查与指向信息

**Links:** `perf/smooth-streaming-translation`（基于提交 `7685f5df32316bd7b5355f5b62223cfe5ea2e550`）

### 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Unknown`
- **Environment:** `macOS 27.3 / Xcode Unknown (Unknown)`

### 用户请求

在 README 中明确说明当前仓库是基于上游修改的个人自用版本且不出意外不再更新；同时清理应用内对上游版本与作者的指向信息（移除菜单栏版本号点击跳转上游 Release、移除上游更新检查并禁用 Sparkle 自动检查、更新设置页「关于」的版权与仓库链接），随后推送代码并触发 CI 流水线编译发布新 Release。

### 变更

- 更新 `README_ZH.md` 与 `README.md`：在顶部增加个人自用定制版与不再维护说明、列出主要定制改动，将下载与徽章链接指向 `0xr1ngs/Easydict`，保留 GPL-3.0 与上游 `tisfeng/Easydict` 致谢声明。
- 修改 `Easydict/Swift/Utility/Constants/AppConstants.swift`：将 `repoName` 由 `tisfeng/Easydict` 更新为 `0xr1ngs/Easydict`。
- 修改 `Easydict/Swift/View/MenuItemView.swift`：将菜单栏版本号项由可点击跳转按钮改为静态文本显示 `Easydict  <version>`，移除 GitHub Release 拉取与新版本徽标，移除「检查更新」菜单项及 `MenuItemStore`。
- 修改 `Easydict/Swift/View/MenuView/MainMenuCommand.swift`：移除应用主菜单中的「检查更新」命令项。
- 修改 `Easydict/Swift/View/SettingView/Tabs/TabView/GeneralTab.swift`：移除通用设置中的「检查更新」「自动检查应用更新」「包含测试版更新」控件、GitHub Release 拉取与 `CheckUpdaterViewModel`。
- 修改 `Easydict/Swift/View/SettingView/Tabs/TabView/AboutTab.swift`、`Easydict/App/Info.plist`、`Easydict/App/Info-debug.plist` 与 `Easydict/App/InfoPlist.xcstrings`：将「关于」页 GitHub 按钮指向 `AppConstants.repoURL`、移除上游贡献者链接按钮，并将版权信息更新为 `0xr1ngs` 个人定制版（基于 Easydict，GPL-3.0）。
- 修改 `Easydict/Swift/Utility/GlobalContext.swift`、`Easydict/Swift/Feature/Configuration/MyConfiguration.swift`、`Easydict/App/EasydictApp.swift` 及两个 `Info*.plist`：移除 `SUFeedURL` / `SUPublicEDKey`、将 `SUEnableAutomaticChecks` 设为 `false`，且启动时不再初始化 Sparkle `SPUStandardUpdaterController`。

### 设计意图

- 仅移除 UI 入口而不停用 Sparkle 启动器仍会在后台轮询上游 `appcast.xml` 并弹出上游版本更新提示，因此同步移除了 `GlobalContext` 中的 Sparkle 控制器初始化及 `Info.plist` 中的上游 `SUFeedURL`。
- 保留 `GitHubReleaseFetcher.swift` 与 SPM 依赖配置，避免无必要修改 `project.pbxproj` 与 CI 打包脚本。

### 验证

- `swiftc -parse`（全部 8 个修改的 `.swift` 文件）：通过。
- `plutil -lint Easydict/App/Info.plist Easydict/App/Info-debug.plist`：通过。
- `jq -e . Easydict/App/InfoPlist.xcstrings`：通过。
- `git diff --check`：通过。
- 限制：本机仅安装 CommandLineTools 无完整 Xcode，完整 `xcodebuild test` 与 Release 构建打包将在推送后通过 GitHub Actions `build-macos.yml` 验证。

### 受影响文件

- `README.md`
- `README_ZH.md`
- `Easydict/App/EasydictApp.swift`
- `Easydict/App/Info-debug.plist`
- `Easydict/App/Info.plist`
- `Easydict/App/InfoPlist.xcstrings`
- `Easydict/Swift/Feature/Configuration/MyConfiguration.swift`
- `Easydict/Swift/Utility/Constants/AppConstants.swift`
- `Easydict/Swift/Utility/GlobalContext.swift`
- `Easydict/Swift/View/MenuItemView.swift`
- `Easydict/Swift/View/MenuView/MainMenuCommand.swift`
- `Easydict/Swift/View/SettingView/Tabs/TabView/AboutTab.swift`
- `Easydict/Swift/View/SettingView/Tabs/TabView/GeneralTab.swift`
- `docs/histories/2026-12/2026-12-23-personal-fork-cleanup-and-disable-updates.md`

### 后续事项

- 调整 `.github/workflows/build-macos.yml` 为纯云端自动重试与自动发布 Release 模式（每 30 分钟由 `ubuntu-latest` 轻量检查 `v2.27.0-smooth.2` 是否已发布，未发布时在单个 `xcode-27` job 中依次执行单测、Release 构建签名打包并自动创建 `v2.27.0-smooth.2` Release），并将默认分支切至 `perf/smooth-streaming-translation` 以激活云端定时触发与首页 README 展示。

# 优化长文本流式翻译顺滑度

- 状态：completed
- 创建日期：2026-12-03
- 负责人：Antigravity
- 关联 Issue/PR：none

## 执行上下文

- **Agent Name:** `Antigravity`
- **Model:** `Gemini`
- **Environment:** `macOS 27.2.1 / Xcode Unknown (Unknown)`

## 背景

Easydict 在翻译长文本时译文呈“一顿一顿整块跳出”的观感，明显不如 Bob 顺滑。排查确认由三层瓶颈叠加造成：

1. `StreamService` 默认流式节流间隔为 `0.3s`（约 `3.3 FPS`），且 `streamTranslate` 在节流前对每个原始分片都重复执行一次 `updateResultText`（含加锁与全文 `<think>` 正则过滤），节流后再执行第二次。
2. `EZBaseQueryViewController` 在每次流式回调中固定传入 `reloadData:YES`，触发 `NSTableView` 整行重绑与 `EZWordResultView` 全量子视图销毁重建，并在 `NSTextView+Height` 中每次额外新建一套临时 TextKit 栈重算高度，长文本越往后主线程重排开销越高。
3. 查询窗口高度调整在流式输出期间仍走 `80ms` 合并延迟与 `180ms` `EaseOut` 窗口帧动画锁（`isUpdatingWindowFrameInternally`），导致长文本连续换行撑高窗口时出现停顿与阶梯跳跃。

## 目标与范围

- 目标结果：降低流式译文刷新节流延迟、消除节流前重复处理，在流式阶段原地增量更新结果卡片文本与高度，让流式换行时的窗口高度跟手平滑扩展，并通过 GitHub Actions 完成云端 `xcode-27` 定向单测与可下载的 Release `.app` 产物构建。
- 允许修改路径：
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
  - `docs/exec-plans/` 与 `docs/histories/`
- 同任务 history：`docs/histories/2026-12/2026-12-03-smooth-streaming-translation.md`
- 用户限制：采用高频节流 + 原地增量刷新方案，补充定向单元测试，并使用 GitHub Actions 完成编译、单测与 `.app` 打包下载。
- 非目标：不改动非流式翻译、词典 HTML `WKWebView` 渲染行为，也不改变折叠/展开卡片的既有窗口动画。
- 验收标准：
  - 流式节流间隔降至 `0.04s`（约 `25 FPS`），首包立即透传、重复无变化中间帧不重复派发，保留取消、错误与 generation 隔离契约。
  - 同一 `EZQueryResult` 在纯文本/Markdown 流式更新期间原地复用 `EZResultView` 与 `EZTranslationResultLabel` 更新文本、行高和底部按钮状态，不触发整行 `reloadDataForRowIndexes:` 与全量子视图重建。
  - 存在活跃流式输出时，窗口高度按单帧合并直接跟手更新，不再被 `180ms` 窗口动画阻塞；非流式与手动展开/折叠保持原有动画。
  - GitHub Actions `build-macos.yml` 支持分支推送与手动触发，完成定向单测与 Release 版 `Easydict.app` Ad-hoc 签名打包上传。

## 工作计划

1. 精简 `StreamService` 流式文本累积与节流管线，将节流间隔调整至 `0.04s` 并消除节流前重复 `updateResultText` 与无变化中间帧重发。
2. 优化 `NSTextView+Height`、`EZWordResultView`、`EZResultView` 与 `EZBaseQueryViewController`，实现流式译文原地更新及流式期间平滑跟手的窗口高度更新。
3. 在 `CodexStreamInvalidationTests.swift` 与 `ReverseTranslationTests.swift` 补充流式高频节流与原地刷新的定向单元测试。
4. 增强 `.github/workflows/build-macos.yml`，配置云端 `xcode-27` 定向单测与 Release 版 `Easydict.app` 打包上传，完成 `review` 代码审查后提交并推送至用户 Fork 仓库触发流水线。

## 风险与决策

- **生成代数与取消隔离**：`StreamService` 修改严格保持 `updateResultLock` 与 `resultGeneration` 原子性，确保新查询重置、手动停止和错误收尾行为与现有测试契约完全一致。
- **原地刷新回退边界**：仅当 `EZWordResultView` 已挂载同一 `EZQueryResult`、无词典 `wordResult`、无 HTML `WKWebView`、无错误文本、字号比例和顶部结构未变时走原地更新；任一条件不满足立即回退完整 `refreshWithResult:` 与 `reloadData:YES`。
- **云端免证书签名策略**：测试任务在临时 Runner 中移除需付费描述文件的受限 entitlement 后使用项目默认 Ad-hoc 签名执行 `xcodebuild test`；打包任务使用 `CODE_SIGNING_ALLOWED=NO` 编译 Release 产物后由内向外执行 Ad-hoc 签名与 `codesign --verify --deep --strict` 校验，再通过 `ditto` 保留符号链接压缩上传。

## 进度

- [x] 定位流式卡顿三层根因并确认优化方案。
- [x] 完成 `StreamService` 节流与去重管线优化。
- [x] 完成 `EZWordResultView` / `EZResultView` / `EZBaseQueryViewController` 原地更新与窗口平滑增高。
- [x] 补充定向单元测试、增强 GitHub Actions 工作流并通过 `review` 代码审查。

## 验证

- `git diff --check`：通过（退出码 `0`）。
- `swiftc -parse`（覆盖全部 6 个修改的 Swift 源码与测试文件）：通过（退出码 `0`）。
- `clang -fobjc-arc -Wall -Wextra -Werror` 编译并运行 `NSTextView+Height.m` 高度一致性实测断言：通过（`ALL NSTextView+Height assertions passed!`）。
- 本机 `.agents/scripts/agent-xcodebuild.sh build`：因本机未安装 `Xcode.app` 改为按用户要求通过 GitHub Actions `xcode-27` 流水线执行构建、单测与打包。
- `review` 独立代码审查：通过（Approved）。

## 完成条件

- 完成全部范围内代码、测试与 CI 工作流更新，通过静态检查与 `review` 审查，归档计划并推送至用户 Fork 触发云端构建与单测流水线。

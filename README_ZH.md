<p align="center">
  <img src="https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/icon_512x512@2x.png" height="256">
  <h1 align="center">Easydict</h1>
  <h4 align="center"> Easy to look up words or translate text</h4>
<p align="center"> 
<a href="./LICENSE">
<img src="https://img.shields.io/github/license/0xr1ngs/Easydict"
            alt="License"></a>
<a href="https://github.com/0xr1ngs/Easydict/releases">
<img src="https://img.shields.io/github/downloads/0xr1ngs/Easydict/total.svg"
            alt="Downloads"></a>
<a href="https://img.shields.io/badge/-macOS-black?&logo=apple&logoColor=white">
<img src="https://img.shields.io/badge/-macOS-black?&logo=apple&logoColor=white"
            alt="macOS"></a>  
</p>

<div align="center">
<a href="./README_ZH.md">中文</a> &nbsp;&nbsp;|&nbsp;&nbsp; <a href="./README.md">English</a>
</div>

> [!IMPORTANT]
> **个人自用修改版说明**
>
> 本仓库（[`0xr1ngs/Easydict`](https://github.com/0xr1ngs/Easydict)）是基于上游项目 [`tisfeng/Easydict`](https://github.com/tisfeng/Easydict)（`2.27.0` / `8fca323f`）修改的个人自用定制版本。
> **不出意外，本版本后续不再维护，也不会跟随上游更新。** 如需获取持续维护的官方最新版本，请前往上游仓库 [`tisfeng/Easydict`](https://github.com/tisfeng/Easydict)。
>
> **主要自用定制改动：**
> - 重做流式翻译渲染链路（120Hz 字流缓冲、柔和水平渐显波、限速 SmoothDamp 窗口展开与触底向上增长）与底部工具栏平滑显现
> - 隐藏查询窗口外层垂直滚动条，消除流式展开期间右侧滚动条闪现
> - 收紧迷你/固定悬浮查询窗（`10pt`）与内部结果卡片（`6pt`）圆角，优化本地 AI 工具栏与 Markdown 图标
> - 自定义 OpenAI 服务新增「显示模型名称」开关（默认关闭）
> - 移除上游更新检查与菜单栏版本跳转，并将应用内仓库指向与关于信息调整为当前个人定制版

## Easydict

`Easydict` 是一个简洁易用的词典翻译 macOS App，能够轻松优雅地查找单词或翻译文本。

Easydict 开箱即用，能自动识别输入文本语言，支持输入翻译、划词翻译和 OCR 截图翻译，可同时查询多个翻译服务结果。

**支持的服务：** 覆盖 Apple Dictionary、MDict、Apple 翻译、OpenAI、Gemini、Claude、
DeepSeek、Ollama、Claude Code、Codex、DeepL、Google、Bing 等 20+ 词典、翻译、AI、
本地模型和 CLI 服务。完整清单和配置条件见[服务总览](./docs/user-docs/zh/SERVICES.md)。

[**Codex**](./docs/user-docs/zh/GUIDE.md#codex-翻译)支持两种方式：**本机 Codex CLI** 使用已安装并登录的 CLI；
**ChatGPT 登录（内置）** 在 Easydict 中下载 Codex 组件后登录，无需自行安装 CLI。

![Log](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/Log-1688378715.png)

<table>
    <td> <img src="https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-05-28_16.32.18-1685262784.png">
    <td> <img src="https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-05-28_16.32.26-1685262803.png">
</table>

![immerse-1686534718.gif](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/immerse-1686534718.gif)

## 功能特性

- 🚀 开箱即用，自动识别输入语言
- 🖱️ 鼠标自动划词和快捷键划词
- 📸 OCR 截图翻译，静默截图 OCR
- 🔊 多种 TTS 语音服务
- 📚 支持 🍎 [苹果系统词典](./docs/user-docs/zh/How-to-use-macOS-system-dictionary-in-Easydict.md) 和 [系统翻译](./docs/user-docs/zh/How-to-use-macOS-system-translation-in-Easydict.md)
- 🌐 支持 20+ 词典、翻译、AI、本地模型和 CLI 服务
- 🗣️ 支持 52 种可选翻译语言

## 安装

### 下载本定制版（macOS Apple Silicon）

前往本仓库的 [Releases](https://github.com/0xr1ngs/Easydict/releases) 下载最新打包的 `Easydict-macOS-arm64.zip`。

> [!NOTE]
> 本仓库 Release 为 GitHub Actions 自动构建的 ad-hoc 签名包（`arm64`）。下载解压后若 macOS 提示无法打开，请先在终端移除隔离属性后启动：
>
> ```bash
> xattr -cr /path/to/Easydict.app && open /path/to/Easydict.app
> ```

### 上游官方版本

如需持续更新的官方签名版本，请前往 [`tisfeng/Easydict`](https://github.com/tisfeng/Easydict/releases) 或通过 Homebrew 安装：

```bash
brew install --cask easydict
```

---

## 使用方式

| 使用方式 | 说明 | 预览 |
| --- | --- | --- |
| 输入翻译 | 按输入快捷键（默认 ⌥ + A），输入文本后回车翻译 | ![iShot_2023-01-20_11.28.46-1674185354](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-01-20_11.28.46-1674185354.gif) |
| 鼠标划词翻译 | 选中文本后出现查询图标，鼠标悬停即可翻译 | ![iShot_2023-01-20_11.01.35-1674183779](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-01-20_11.01.35-1674183779.gif) |
| 快捷键划词翻译 | 选中文本后按快捷键（默认 ⌥ + D）翻译 | ![iShot_2023-01-20_11.24.37-1674185125](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-01-20_11.24.37-1674185125.gif) |
| 截图翻译 | 按截图快捷键（默认 ⌥ + S）截取区域翻译 | ![iShot_2023-01-20_11.26.25-1674185209](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-01-20_11.26.25-1674185209.gif) |
| 静默截图 OCR   | 按下静默截图快捷键（默认 `⌥ + ⇧ + S`），截取需要 OCR 的区域，截图 OCR 结果将自动保存到剪贴板 | ![屏幕录制 2023-05-20 22 39 11](https://github.com/Jerry23011/Easydict/assets/89069957/c16f3c20-1748-411e-be04-11d8fe0e61af)                    |

---

## 文档

- 📖 [完整使用指南](./docs/user-docs/zh/GUIDE.md) - 详细功能说明和配置方法
- 🌐 [服务总览](./docs/user-docs/zh/SERVICES.md) - 完整服务清单和配置条件
- 🔧 [开发者构建指南](./docs/user-docs/zh/GUIDE.md#开发者构建) - 从源码编译运行
- 🍎 [如何使用 macOS 系统词典](./docs/user-docs/zh/How-to-use-macOS-system-dictionary-in-Easydict.md)
- 📚 [如何使用 MDict](./docs/user-docs/zh/How-to-use-MDict-in-Easydict.md)
- 🍎 [如何使用 macOS 系统翻译](./docs/user-docs/zh/How-to-use-macOS-system-translation-in-Easydict.md)
- 🌍 [如何帮助翻译 Easydict](./docs/user-docs/zh/How-to-translate-Easydict.md)

---

## 致谢

- 这个项目的灵感来自 [saladict](https://github.com/crimx/ext-saladict) 和 [Bob](https://github.com/ripperhe/Bob)，且初始版本是以 [Bob (GPL-3.0)](https://github.com/1xiaocainiao/Bob) 为基础开发。Easydict 在原项目上进行了许多改进和优化，很多功能和 UI 都参考了 Bob。
- 截图功能是基于 [isee15](https://github.com/isee15) 的 [Capture-Screen-For-Multi-Screens-On-Mac](https://github.com/isee15/Capture-Screen-For-Multi-Screens-On-Mac)，并在此基础上进行了优化。
- 鼠标划词功能参考了 [PopClip](https://pilotmoon.com/popclip/)。

## 声明

本项目基于上游 [tisfeng/Easydict](https://github.com/tisfeng/Easydict)（作者 [@tisfeng](https://github.com/tisfeng)）修改并沿用 [GPL-3.0](./LICENSE) 开源协议，仅供个人使用与学习交流。如使用或二次分发源代码，请保留相应的许可证和版权声明。

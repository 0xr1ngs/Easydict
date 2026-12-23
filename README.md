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
> **Personal Fork Notice**
>
> This repository ([`0xr1ngs/Easydict`](https://github.com/0xr1ngs/Easydict)) is a personal customized fork based on upstream [`tisfeng/Easydict`](https://github.com/tisfeng/Easydict) (`2.27.0` / `8fca323f`).
> **Unless unexpected issues arise, this fork is frozen and will not be updated or synced with upstream.** For the actively maintained official releases, please visit upstream [`tisfeng/Easydict`](https://github.com/tisfeng/Easydict).
>
> **Key Customizations:**
> - Reworked streaming translation rendering (120Hz character buffering, smooth horizontal fade-in wave, rate-limited SmoothDamp window unfolding with bottom-anchored upward growth, and deferred bottom toolbar reveal)
> - Hidden outer vertical scrollbar on query windows to prevent scrollbar flashing during streaming growth
> - Tighter floating window (`10pt`) and result card (`6pt`) corner radii, plus local AI toolbar and Markdown icon refinements
> - Default-off "Show Model Name" toggle for Custom OpenAI services
> - Removed upstream update checks and menu bar release redirect, and updated in-app repository links and About metadata for this personal fork

## Easydict

`Easydict` is a concise and easy-to-use translation dictionary macOS App that allows you to easily and elegantly look up words or translate text.

Easydict is ready to use out of the box, can automatically recognize the language of the input text, supports input translate, select translate, and OCR screenshot translate, and can query multiple translation services results at the same time.

**Supported services:** 20+ dictionary, translation, AI, local-model, and CLI services, including
Apple Dictionary, MDict, Apple Translate, OpenAI, Gemini, Claude, DeepSeek, Ollama, Claude Code,
Codex, DeepL, Google, and Bing. See the [services overview](./docs/user-docs/en/SERVICES.md) for
the complete list and access requirements.

[**Codex**](./docs/user-docs/en/GUIDE.md#codex-translation) supports two modes: **Local Codex CLI**
uses the CLI you installed and authenticated; **ChatGPT sign-in (built-in)** downloads the Codex
component in Easydict and lets you sign in without installing the CLI yourself.

![Log](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/Log-1688378715.png)

<table>
    <td> <img src="https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-05-28_16.32.18-1685262784.png">
    <td> <img src="https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-05-28_16.32.26-1685262803.png">
</table>

![immerse-1686534718.gif](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/immerse-1686534718.gif)

## Features

- 🚀 Out of the box, automatic language recognition
- 🖱️ Auto select with mouse and shortcut key
- 📸 OCR screenshot translation and silent screenshot OCR
- 🔊 Multiple TTS voice services
- 📚 Support 🍎 [Apple Dictionary](./docs/user-docs/en/How-to-use-macOS-system-dictionary-in-Easydict.md) and [Apple Translate](./docs/user-docs/en/How-to-use-macOS-system-translation-in-Easydict.md)
- 🌐 Support 20+ dictionary, translation, AI, local-model, and CLI services
- 🗣️ Support 52 selectable translation languages

## Installation

### Download This Personal Fork (macOS Apple Silicon)

Download the latest `Easydict-macOS-arm64.zip` from [Releases](https://github.com/0xr1ngs/Easydict/releases).

> [!NOTE]
> Release builds from this fork are ad-hoc signed (`arm64`) via GitHub Actions. If macOS blocks launching the unzipped app, clear the quarantine attribute in Terminal before opening it:
>
> ```bash
> xattr -cr /path/to/Easydict.app && open /path/to/Easydict.app
> ```

### Upstream Official Version

For actively maintained signed official releases, visit [`tisfeng/Easydict`](https://github.com/tisfeng/Easydict/releases) or install via Homebrew:

```bash
brew install --cask easydict
```

---

## Usage

| Ways                      | Description                                                                                                                                  | Preview                                                                                                                                        |
| ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| Input Translate           | Press the input translate shortcut key (default `⌥ + A`), enter the text to be translated, and `Enter` key to translate          | ![iShot_2023-01-20_11.28.46-1674185354](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-01-20_11.28.46-1674185354.gif) |
| Mouse Select Translate    | The query icon is automatically displayed after the word is selected, and the mouse hovers over it to query                                  | ![iShot_2023-01-20_11.01.35-1674183779](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-01-20_11.01.35-1674183779.gif) |
| Shortcut Select Translate | After selecting the text to be translated, press the shortcut key (default `⌥ + D`)                                                          | ![iShot_2023-01-20_11.24.37-1674185125](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-01-20_11.24.37-1674185125.gif) |
| Screenshot Translate      | Press the screenshot translate shortcut key (default `⌥ + S`) to capture the area to be translated                                           | ![iShot_2023-01-20_11.26.25-1674185209](https://raw.githubusercontent.com/tisfeng/ImageBed/main/uPic/iShot_2023-01-20_11.26.25-1674185209.gif) |
| Silent Screenshot OCR     | Press the Silent Screenshot shortcut key（default `⌥ + ⇧ + S`）to capture the area, the OCR results will be copied directly to the clipboard | ![屏幕录制 2023-05-20 22 39 11](https://github.com/Jerry23011/Easydict/assets/89069957/c16f3c20-1748-411e-be04-11d8fe0e61af)                     |

---

## Documentation

- 📖 [Complete Usage Guide](./docs/user-docs/en/GUIDE.md) - Detailed features, configuration and tips
- 🌐 [Services Overview](./docs/user-docs/en/SERVICES.md) - Complete service list and access requirements
- 🔧 [Developer Build Guide](./docs/user-docs/en/GUIDE.md#developer-build) - Build and run from source code
- 🍎 [How to use Apple Dictionary](./docs/user-docs/en/How-to-use-macOS-system-dictionary-in-Easydict.md)
- 📚 [How to use MDict](./docs/user-docs/en/How-to-use-MDict-in-Easydict.md)
- 🍎 [How to use Apple Translate](./docs/user-docs/en/How-to-use-macOS-system-translation-in-Easydict.md)
- 🌍 [How to translate Easydict](./docs/user-docs/en/How-to-translate-Easydict.md)

---

## Acknowledgements

- This project was inspired by [saladict](https://github.com/crimx/ext-saladict) and [Bob](https://github.com/ripperhe/Bob), and the initial version was made based on [Bob (GPL-3.0)](https://github.com/1xiaocainiao/Bob). Easydict has made many improvements and optimizations on the original project, and many features and UI are referenced from Bob.
- Screenshot feature is based on [isee15](https://github.com/isee15)'s [Capture-Screen-For-Multi-Screens-On-Mac](https://github.com/isee15/Capture-Screen-For-Multi-Screens-On-Mac), and optimized on this project.
- Select text feature is referenced from [PopClip](https://pilotmoon.com/popclip/).

## Statement

This project is a personal fork based on upstream [tisfeng/Easydict](https://github.com/tisfeng/Easydict) (by [@tisfeng](https://github.com/tisfeng)) and remains licensed under [GPL-3.0](./LICENSE). It is provided for personal use, learning, and communication; please preserve the license and copyright notice when redistributing the source code.

<p align="center">
  <img src="assets/StellarFinder-AppIcon.png" alt="StellarFinder 应用图标" width="112">
</p>

<h1 align="center">StellarFinder</h1>

<p align="center"><strong>在 Mac 上浏览文件、按线索找资料、整理磁盘空间。</strong></p>

<p align="center">
  <a href="https://github.com/Stellarsue/StellarFinder/releases/latest">下载 macOS 版</a> ·
  <a href="#开始使用">开始使用</a> ·
  <a href="https://github.com/Stellarsue/StellarFinder/issues">提交反馈</a>
</p>

[![在 YouTube 观看 StellarFinder 演示视频](assets/StellarFinder-Video-Cover.jpg)](https://youtu.be/ME458Wm-p04)

## 你可以用它做什么

- **浏览和整理文件。** 在列表、图标、分栏和画廊之间切换。按空格预览，用熟悉的 Mac 快捷键复制、移动或重命名文件。
- **记得文件名的一部分？用文件快搜。** 输入 `合同 .pdf`，查找文件名中同时包含这两个片段的文件。需要把范围扩大到整台 Mac 时，可以切换到全盘快搜并使用 Spotlight。
- **只记得时间或内容？用智能搜索。** 输入「上周修改的报价单」或「会议纪要」。结果会说明匹配了名称、路径、时间还是正文，正文命中时还能直接查看片段。
- **想腾出空间？用空间优化。** 按类别查看占用，定位大文件，再逐项确认要移到废纸篓的内容。整理建议还能帮你发现重复副本。

## 开始使用

下载 `.dmg`，打开后把 **StellarFinder** 拖到「应用程序」。安装包适用于 macOS 13 或更新版本，支持 Apple 芯片与 Intel Mac。[下载最新版](https://github.com/Stellarsue/StellarFinder/releases/latest)

当前安装包未经 Apple 公证，首次打开时可能出现系统提示。[Apple 官方说明](https://support.apple.com/zh-cn/102445)

StellarFinder 从 0.1.1 起免费使用。打开应用即可进入主界面，无需授权码。

1. 打开常用文件夹，按 `⌘F` 搜索当前目录，或按空格快速预览选中的文件。
2. 切换左侧栏顶部的 **智能** 模式。想按文件名查找，打开 **文件快搜** 并扫描当前文件夹。想按时间或正文查找，打开 **智能搜索** 并分析当前文件夹。
3. 搜到文件后，可以直接打开、在 Finder 中定位，或复制完整路径。

<details>
<summary>从源码构建并启动</summary>

准备 macOS、Xcode 命令行工具、CMake 3.21+ 和 Qt 6.11+。安装 Qt 时选择 Quick、Quick Controls 2、SQL 和 Widgets，并将 Qt 的 `macos/bin` 加入 `PATH`。

```bash
git clone https://github.com/Stellarsue/StellarFinder.git
cd StellarFinder
qt-cmake -S . -B build -DBUILD_TESTING=OFF
cmake --build build --parallel
open build/StellarFinder.app
```

</details>

## 文件留在你的 Mac 上

文件清单和已提取的正文保存在本机，搜索和分析也在本机完成。正文搜索目前覆盖受支持的纯文本文件，PDF、Office 文档和图片可以按名称查找。

## 欢迎试用和反馈

试过之后，欢迎告诉我们你最常用哪种找文件的方式，或者还有哪些文件让你找了很久。想持续关注 StellarFinder，也欢迎给仓库点个 Star。[分享使用体验](https://github.com/Stellarsue/StellarFinder/issues)

仓库目前尚未附带开源许可证。

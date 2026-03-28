# StellarFinder

一个基于 Qt 6 / QML 的 macOS 风格文件夹管理器原型，优先还原 Finder 的侧边栏、工具栏和列表视图体验，后续可以继续扩展预览、标签、收藏、批量操作等能力。

## 本地构建

你的 Qt 已经安装在 `/Users/xiexu/Qt`，当前项目默认按 Qt 6.11.0 构建：

```bash
/Users/xiexu/Qt/6.11.0/macos/bin/qt-cmake -S . -B build
cmake --build build
open build/StellarFinder.app
```

如果想在 Qt Creator 中打开，直接载入当前目录下的 `CMakeLists.txt` 即可。

## 当前能力

- 左侧常用目录侧边栏
- 当前目录文件列表浏览
- 返回 / 前进 / 进入子目录
- 搜索当前目录下的文件名
- 双击文件夹进入，双击文件使用系统默认应用打开
- Finder 风格的浅色 macOS 界面


# StellarFinder

StellarFinder 是一个基于 Qt 6 / QML 的 macOS 风格文件管理器原型项目。当前目标分成两条线并行推进：

1. 常规模式：尽量还原 Finder 的原生浏览体验。
2. 智能模式：先搭建全盘扫描骨架和文件检索，再逐步接入内容提取、语义搜索、资料总览和文件关系图谱。

当前版本重点已经从“单纯界面原型”推进到“可用的 Finder 风格浏览器 + 智能扫描工作台”。

## 技术栈

- Qt 6.11
- Qt Quick / QML
- Qt Quick Controls 2
- C++
- SQLite
- macOS 原生符号图标（SF Symbols）

## 当前功能

### 常规模式

- Finder 风格侧边栏
- 顶部前进 / 后退导航
- 顶部面包屑路径栏
- 列表 / 网格 / 列视图切换
- 当前目录文件名搜索
- 双击文件夹进入目录
- 双击文件使用系统默认应用打开
- 文件与空白区域右键菜单
- 复制完整路径
- 在当前路径打开 Terminal
- 重命名、创建文件夹、移到废纸篓

### 智能模式

- 左侧智能工作台导航
- 默认隐藏常规模式顶部导航控件
- 默认从系统根目录开始全盘扫描骨架
- `资料总览` 页面集中承载扫描控制与进度
- `语义检索` 分组下提供独立的 `文件检索` 页面
- 实时统计：
  - 已扫描文件夹数量
  - 已发现文件数量
  - 待处理目录数量
  - 跳过目录数量
  - 当前扫描路径
- 扫描结果持久化到本地 SQLite
- 基于扫描结果的文件名包含检索（类似 Everything）
- 最近扫描任务恢复
- 目录热度概览
- 第一版语义搜索结果页
- 第一版关系图谱概览页

### 授权管理

- 设置页新增 `授权`，用于普通用户输入授权码并绑定当前设备 MAC 地址
- 设置页新增 `申请授权`、`管理授权`、`删除授权`
- `申请授权`、`管理授权`、`删除授权` 仅在开发模式下显示
- 开发模式默认跟随 Debug 构建，也可在 Release 环境通过 `STELLARFINDER_DEVELOPER_MODE=1` 强制开启
- 授权服务接口前缀固定为 `http://43.143.209.246:6004`
- 授权成功后会把授权码、MAC 地址、鉴权结果和最近校验时间写入本地 SQLite 数据库
- 应用下次启动时会自动读取本地授权记录，再调用一次鉴权接口；失败时会弹出提示并自动切到 `授权` 页面

## 当前阶段说明

智能模式目前是“扫描骨架优先”的版本。

已经完成的部分：

- 全盘扫描工作流
- 扫描文件清单落库与文件名检索
- 扫描状态持久化
- 扫描任务历史
- 热点目录统计
- 为后续语义功能预留的数据结构

尚未完成的部分：

- PDF / Office / 图片 OCR 内容提取
- 真正的全文索引
- 向量检索或语义嵌入搜索
- 自动标签分类
- 真实文件关系抽取
- 项目完整度判断和缺失资料分析

也就是说，当前智能模式更像“资料扫描中台第一阶段”，不是完整 AI 文件管理器。

## 本地构建

本机 Qt 已安装在 `/Users/xiexu/Qt`，当前项目按 Qt 6.11.0 构建。

```bash
/Users/xiexu/Qt/6.11.0/macos/bin/qt-cmake -S . -B build
cmake --build build
open build/StellarFinder.app
```

如果想在 Qt Creator 中打开，直接载入当前目录下的 `CMakeLists.txt` 即可。

## 运行方式

构建完成后，应用产物位于：

```bash
build/StellarFinder.app
```

直接启动：

```bash
open build/StellarFinder.app
```

## 本地数据

智能模式扫描数据库默认保存在：

```bash
~/Library/Application Support/StellarFinder/smart_index.sqlite
```

当前数据库中主要包含这些表：

- `index_runs`
- `indexed_files`
- `scan_runs`
- `scanned_directories`
- `scanned_files`

## 项目结构

```text
.
├── CMakeLists.txt
├── main.cpp
├── qml
│   ├── Main.qml
│   └── components
│       ├── FinderBreadcrumbBar.qml
│       ├── FinderModeSwitcher.qml
│       ├── FinderNavigationControl.qml
│       ├── FinderSymbol.qml
│       ├── FinderToolButton.qml
│       └── MacSymbolIcon.qml
└── src
    ├── columnbrowsermodel.*
    ├── filebrowsermodel.*
    ├── fileiconprovider.*
    ├── macsymbolimageprovider.*
    ├── macwindowstylehelper.*
    ├── sidebarmodel.*
    └── smartindexmanager.*
```

核心模块说明：

- `filebrowsermodel.*`
  - 常规模式下的目录浏览、搜索和文件操作。
- `columnbrowsermodel.*`
  - Finder 风格列视图的数据模型。
- `sidebarmodel.*`
  - 左侧侧边栏数据源。
- `smartindexmanager.*`
  - 智能模式扫描、文件检索、统计、扫描任务持久化、语义页和图谱页的数据入口。
- `qml/Main.qml`
  - 主界面和两种模式的工作台。

## 当前已知限制

- 智能模式默认全盘扫描，首次扫描时间会比较长。
- 扫描阶段当前优先沉淀目录和文件清单，文件检索依赖这份本地扫描库，不做深度内容解析。
- 语义搜索和关系图谱页面已经有界面和部分数据接口，但还不是最终智能效果。
- 项目当前主要针对 macOS 设计和调优，其他平台没有做一致性适配。

## 后续建议路线

推荐按下面顺序继续迭代：

1. 扫描结果目录树和热点目录跳转。
2. 文件内容提取。
3. 全文索引与搜索排序。
4. 标签分类与项目聚合。
5. 文件关系抽取与图谱增强。

## 许可说明

当前仓库未单独附带 License 文件，如需开源发布，建议补充明确的许可证。

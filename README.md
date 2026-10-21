# StellarFinder

<p align="center">
  <img src="assets/StellarFinder-AppIcon.png" alt="StellarFinder 应用图标" width="128">
</p>

StellarFinder 是一个基于 Qt 6 / QML 的 macOS 风格文件管理器项目。当前目标分成两条线并行推进：

1. 常规模式：尽量还原 Finder 的原生浏览体验。
2. 智能模式：把本地文件转化成可搜索、可整理、可解释的个人资料情报台。

当前版本重点已经从“扫描演示页”推进到“可用的 Finder 风格浏览器 + 本地文件智能中心”。

## 技术栈

- Qt 6.11
- Qt Quick / QML
- Qt Quick Controls 2
- C++20
- SQLite（Qt SQL）
- macOS 原生符号图标（SF Symbols）

## 当前功能

### 常规模式

- Finder 风格侧边栏，可调节宽度、隐藏，并自动显示和弹出已挂载磁盘
- 前进 / 后退、父目录、面包屑路径和“前往文件夹”导航
- 列表 / 网格 / 分栏 / 画廊四种视图
- 按名称、修改日期、大小和种类升降序排列，文件夹始终优先
- 当前目录即时搜索；过滤和排序在内存中完成，输入时不重复扫描磁盘
- 单选、`Command` 多选、`Shift` 连选、全选以及方向键导航
- 空格快速查看、系统默认应用打开、在 Finder 中显示、在 Terminal 中打开
- 复制 / 粘贴、移动到此处、制作副本、重命名、创建文件夹、移到废纸篓
- 冲突文件自动生成“副本”名称，不覆盖已有内容
- 显示 / 隐藏点文件；文件系统变化会自动刷新当前目录
- macOS 菜单栏和 Finder 常用快捷键

常用快捷键：

| 操作 | 快捷键 |
| --- | --- |
| 四种视图 | `Command-1` … `Command-4` |
| 快速查看 | `Space` |
| 打开 / 重命名 | `Command-O` / `Return` |
| 新建文件夹 | `Command-Shift-N` |
| 复制 / 粘贴 / 移动到此处 | `Command-C` / `Command-V` / `Command-Option-V` |
| 制作副本 / 移到废纸篓 | `Command-D` / `Command-Delete` |
| 搜索 / 前往文件夹 | `Command-F` / `Command-Shift-G` |
| 显示隐藏文件 | `Command-Shift-.` |
| 显示或隐藏侧边栏 | `Command-Option-S` |

### 智能模式

- `智能中心` 提供自然语言入口、最近文件、整理线索和分析覆盖率
- 支持分析当前目录或个人目录；默认不会在启动时扫描整个系统盘，个人目录会跳过系统资料库、缓存和常见构建产物
- 两阶段本地分析：先建立文件清单，再分批读取受支持的纯文本内容和计算文件指纹
- 智能搜索同时匹配文件名、路径和已提取正文，并说明“名称命中 / 正文命中 / 路径命中”等原因
- 支持“今天”“最近 7 天”“本周”“上周”“今年”等本地时间意图
- `整理建议` 汇总精确重复文件、混乱命名和大文件线索，不自动删除用户文件
- 文件快搜、最近文件、目录热度和文件地图共用同一份 SQLite 本地索引
- 明确触发的“全盘分析”只采集元数据，避免默认深读整个系统盘
- 扫描、索引进度和中止状态统一展示；已产生的部分结果仍可继续使用
- 内容阶段通过短生命周期 keyset 查询分批消费 SQLite 队列，完成后按真实路径范围清理已删除文件的旧记录
- 同一索引库的写入任务使用跨进程锁串行化；写入或提交失败会中止本轮且不会清理旧索引
- 所有分析均在本机完成，不上传文件内容

### 授权管理

- 设置页新增 `授权`，用于普通用户输入授权码并绑定当前设备 MAC 地址
- 设置页新增 `申请授权`、`管理授权`、`删除授权`
- `申请授权`、`管理授权`、`删除授权` 仅在开发模式下显示
- 开发模式默认跟随 Debug 构建，也可在 Release 环境通过 `STELLARFINDER_DEVELOPER_MODE=1` 强制开启
- 授权服务接口前缀固定为 `http://43.143.209.246:6004`
- 授权成功后会把授权码、MAC 地址、鉴权结果和最近校验时间写入本地 SQLite 数据库
- 应用下次启动时会自动读取本地授权记录，再调用一次鉴权接口；失败时会弹出提示并自动切到 `授权` 页面

## 当前阶段说明

智能模式目前是“本地规则搜索 + 文件情报”的可用版本。

已经完成的部分：

- 按目录建立文件清单并落库
- 支持文本 / 源代码等可读文件的正文提取
- 小型文件 SHA-256 指纹与精确重复文件线索
- 文件名、路径、正文多字段检索与命中原因
- 中文多词查询和常用时间范围解析
- 扫描状态持久化
- 扫描任务历史
- 最近文件、热点目录、大文件和混乱命名统计
- 文件地图和目录 / 类型聚合

尚未完成的部分：

- PDF / Office / 图片 OCR 内容提取
- SQLite FTS 或其他专用全文索引
- 向量检索或语义嵌入搜索
- 自动标签分类
- 真实文件关系抽取
- 项目完整度判断和缺失资料分析

当前的自然语言能力由本地查询解析、时间规则和数据库排序实现，并不冒充大模型或向量语义搜索。

## 本地构建

### 环境要求

- macOS 与 Xcode Command Line Tools
- CMake 3.21 或更高版本
- Qt 6.11 或更高版本，并安装 Quick、Quick Controls 2、SQL、Widgets、Network 和 Test 模块

先确保 Qt 的 `macos/bin` 目录已加入 `PATH`，然后执行：

```bash
git clone https://github.com/Stellarsue/StellarFinder.git
cd StellarFinder

qt-cmake -S . -B build -DBUILD_TESTING=ON
cmake --build build --parallel
ctest --test-dir build --output-on-failure
open build/StellarFinder.app
```

如果 `qt-cmake` 不在 `PATH` 中，也可以使用 Qt 安装目录内的完整路径，例如 `<Qt 安装目录>/6.11.0/macos/bin/qt-cmake`。如需使用 Qt Creator，直接打开仓库根目录下的 `CMakeLists.txt`。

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

应用数据默认保存在：

- `~/Library/Application Support/StellarFinder/smart_index.sqlite`：文件扫描、内容索引和分析结果
- `~/Library/Application Support/StellarFinder/license_state.sqlite`：本机授权状态

智能索引数据库主要包含这些表：

- `index_runs`
- `indexed_files`
- `scan_runs`
- `scanned_directories`
- `scanned_files`

## 项目结构

```text
.
├── assets
│   ├── StellarFinder-AppIcon.png
│   └── StellarFinder.icns
├── CMakeLists.txt
├── main.cpp
├── qml
│   ├── Main.qml
│   └── components
│       ├── FinderBreadcrumbBar.qml
│       ├── FinderGalleryView.qml
│       ├── FinderModeSwitcher.qml
│       ├── FinderNavigationControl.qml
│       ├── FinderSortHeader.qml
│       ├── FinderSymbol.qml
│       ├── FinderToolButton.qml
│       ├── MacSymbolIcon.qml
│       ├── Settings*.qml
│       ├── SmartDashboard.qml
│       └── SmartDiscoveries.qml
├── src
│   ├── columnbrowsermodel.*
│   ├── filebrowsermodel.*
│   ├── fileiconprovider.*
│   ├── licensemanager.*
│   ├── macsymbolimageprovider.*
│   ├── macwindowstylehelper.*
│   ├── sidebarmodel.*
│   └── smartindexmanager.*
└── tests
    ├── filebrowsermodel_test.cpp
    └── smartindexmanager_test.cpp
```

核心模块说明：

- `filebrowsermodel.*`
  - 常规模式下的目录浏览、搜索和文件操作。
- `columnbrowsermodel.*`
  - Finder 风格列视图的数据模型。
- `sidebarmodel.*`
  - 左侧侧边栏数据源。
- `smartindexmanager.*`
  - 智能模式扫描、内容索引、查询解析、整理线索、统计和文件地图的数据入口。
- `SmartDashboard.qml` / `SmartDiscoveries.qml`
  - 智能中心和整理建议的独立界面组件。
- `qml/Main.qml`
  - 主界面和两种模式的工作台。

## 当前已知限制

- 超大目录枚举和递归文件复制目前仍在主线程执行，极端情况下可能短暂阻塞界面。
- 画廊视图已具备大预览区和胶片条，但目前以系统文件图标为主，尚未接入 Quick Look 缩略图缓存。
- 尚未实现 Finder 风格的文件拖放、标签和撤销栈。
- 智能分析目前仍以小批次运行在应用线程；超大目录分析时仍可能出现短暂停顿。
- 正文提取只覆盖不超过 1 MiB 的受支持纯文本 / 源代码文件，暂不读取 PDF、Office、图片或音视频内容。
- SHA-256 文件指纹目前只为不超过 16 MiB 的文件计算。
- 智能搜索是本地规则解析和数据库相关度排序，不是大模型或嵌入式语义检索。
- 明确发起的全盘分析可能耗时较长，并且为了控制成本只分析元数据。
- 文件快搜要求至少 2 个字符并由用户显式触发；当前包含匹配尚未使用 FTS，超大清单仍可能等待较久。
- 索引数据库包含文件路径和已提取的文本，保存在本机但尚未额外加密。
- 项目当前主要针对 macOS 设计和调优，其他平台没有做一致性适配。

## 后续建议路线

推荐按下面顺序继续迭代：

1. 把扫描和内容提取迁移到后台工作线程，并完善暂停、恢复和增量更新。
2. 引入 SQLite FTS5（或等价方案），提升大索引下的全文检索速度与排序质量。
3. 接入 PDF、Office 和图片 OCR 内容提取。
4. 增加本地标签、项目聚合和可确认的整理动作。
5. 可选接入本地向量模型，再增强文件关系与项目完整度分析。

## 许可说明

当前仓库尚未附带开源许可证；在添加许可证前，不应视为已授予使用、修改或分发代码的权利。

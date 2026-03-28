import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import StellarFinder

ApplicationWindow {
    id: window

    width: 1160
    height: 720
    minimumWidth: 920
    minimumHeight: 580
    visible: true
    title: window.smartModeActive ? window.smartSelectionTitle() : fileBrowser.currentFolderName
    color: "#F0F1F4"
    font.family: ".AppleSystemUIFont"

    property int selectedIndex: -1
    property string viewMode: "list"
    property string sidebarMode: "regular"
    property string smartSidebarSelection: "overviewDashboard"
    property real sidebarWidth: 220
    property int titlebarInset: Qt.platform.os === "osx" ? 82 : 18
    property color accentColor: "#0A84FF"
    property color accentFill: "#E8F2FF"
    property color accentBorder: "#D1E4FF"
    property color separatorColor: "#DEE0E6"
    property color hoverColor: Qt.rgba(0.953, 0.957, 0.972, 0.92)
    property color textPrimary: "#27272B"
    property color textSecondary: "#6E7078"
    property color textTertiary: "#9EA1A9"
    property color chromeFill: active ? "#F7F8FB" : "#FAFAFC"
    property color sidebarFill: active ? "#F4F5F8" : "#F7F8FA"
    property color sidebarSelectedFill: active ? "#E6F0FF" : "#EDF4FF"
    property color contentFill: "#FCFCFE"
    property string contextEntryPath: ""
    property string contextEntryName: ""
    property bool contextEntryIsDir: false
    property string contextMenuParentPath: ""
    readonly property bool smartModeActive: sidebarMode === "smart"

    onSidebarModeChanged: {
        if (smartModeActive && !smartIndexManager.scanning && !smartIndexManager.hasScanResults)
            smartIndexManager.startFullScan()
    }

    onSmartSidebarSelectionChanged: {
        if (smartSidebarSelection === "relationGraph")
            smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
    }

    Connections {
        target: fileBrowser

        function onCurrentPathChanged() {
            smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
        }
    }

    function isContextMenuTrigger(mouse) {
        return mouse.button === Qt.RightButton
               || (mouse.button === Qt.LeftButton && (mouse.modifiers & Qt.ControlModifier))
    }

    function popupMenuAt(menu) {
        menu.popup()
    }

    function joinedSummary(items, key, limit) {
        if (!items || items.length === 0)
            return "等待建立索引"

        const maxItems = Math.min(limit || 3, items.length)
        const labels = []
        for (let index = 0; index < maxItems; ++index) {
            labels.push(items[index][key])
        }
        return labels.join("、")
    }

    function runStatusLabel(status) {
        if (status === "completed")
            return "已完成"
        if (status === "cancelled")
            return "已停止"
        if (status === "running")
            return "进行中"
        return "待处理"
    }

    function smartSelectionTitle() {
        switch (smartSidebarSelection) {
        case "overviewFiles":
            return "文件总览"
        case "semanticSearch":
            return "语义搜索"
        case "relationGraph":
            return "文件关系图谱"
        default:
            return "资料总览"
        }
    }

    function smartSelectionSubtitle() {
        switch (smartSidebarSelection) {
        case "overviewFiles":
            return "从整理、清理、完整度和缺失项角度审视当前资料范围，帮助你快速决定先处理什么。"
        case "semanticSearch":
            return "围绕全盘索引、内容提取、语义理解和自动聚合搭建下一代资料检索入口。"
        case "relationGraph":
            return "把文件、人物、客户、合同、主题和项目串成关系网络，回答“它和什么有关”。"
        default:
            return "从数量、主题、重要度、混乱度和完整度几个视角，先把资料现状看清楚。"
        }
    }

    function smartOverviewCards() {
        return [
            {
                title: "扫描范围",
                value: smartIndexManager.currentRootPath.length > 0
                       ? smartIndexManager.currentRootPath
                       : smartIndexManager.fullScanRoot,
                detail: "智能模式默认从系统根目录开始做第一轮骨架扫描"
            },
            {
                title: "已扫描文件夹",
                value: smartIndexManager.scannedDirectoryCount + " 个",
                detail: "待处理目录：" + smartIndexManager.pendingDirectoryCount + " 个"
            },
            {
                title: "已发现文件",
                value: smartIndexManager.scannedFileCount + " 个",
                detail: "当前阶段先统计文件和文件夹规模，后续再接内容提取"
            },
            {
                title: "当前扫描位置",
                value: smartIndexManager.currentScanPath.length > 0
                       ? smartIndexManager.currentScanPath
                       : "等待开始扫描",
                detail: smartIndexManager.scanning ? "扫描过程会持续推进到新的目录" : "进入智能模式会默认开始全盘扫描"
            },
            {
                title: "目录进度",
                value: smartIndexManager.scanProgressValue + " / " + smartIndexManager.scanProgressMaximum,
                detail: "总目录数会随着新目录被发现而动态增长"
            },
            {
                title: "跳过目录",
                value: smartIndexManager.skippedDirectoryCount + " 个",
                detail: "无权限目录和符号链接目录会先跳过，避免阻塞扫描"
            }
        ]
    }

    function smartFileCards() {
        return [
            {
                title: "扫描范围",
                value: smartIndexManager.currentRootPath.length > 0
                       ? smartIndexManager.currentRootPath
                       : smartIndexManager.fullScanRoot,
                detail: "第一阶段先做全盘骨架扫描，不做内容解析"
            },
            {
                title: "本轮任务进度",
                value: smartIndexManager.scanProgressValue + " / " + smartIndexManager.scanProgressMaximum,
                detail: "已扫描 " + smartIndexManager.scannedDirectoryCount + " 个文件夹"
            },
            {
                title: "已发现文件",
                value: smartIndexManager.scannedFileCount + " 个文件",
                detail: "用于建立后续内容提取、搜索和图谱的数据范围"
            },
            {
                title: "待处理目录",
                value: smartIndexManager.pendingDirectoryCount + " 个",
                detail: "目录队列会随着扫描深入不断变化"
            },
            {
                title: "当前扫描位置",
                value: smartIndexManager.currentScanPath.length > 0
                       ? smartIndexManager.currentScanPath
                       : "等待开始",
                detail: "便于观察当前扫描跑到哪一层目录"
            },
            {
                title: "当前状态",
                value: smartIndexManager.scanning ? "扫描中" : "已停止",
                detail: smartIndexManager.statusText
            }
        ]
    }

    function semanticFeatureCards() {
        return [
            { title: "全盘索引", detail: "遍历本机目录，建立文件、目录、时间、体积、格式和项目归属索引。" },
            { title: "文件内容提取", detail: "抽取 PDF、Office、Markdown、邮件、字幕、图片 OCR 等文本内容。" },
            { title: "智能标签分类", detail: "自动打上客户、主题、阶段、资料类型、敏感级别和归档状态标签。" },
            { title: "语义搜索", detail: "支持用自然语言搜索，例如“去年给某客户的报价和合同”。" },
            { title: "项目自动聚合", detail: "把分散在不同目录的相关资料按主题、客户或项目自动归并。" },
            { title: "重复 / 近重复发现", detail: "区分精确重复与语义近似材料，帮助瘦身资料库。" },
            { title: "资料总览仪表盘", detail: "持续展示资料规模、热点主题、关键缺口和清理收益。" }
        ]
    }

    function semanticQueryChips() {
        return [
            "找出和“报价单”相关的所有合同",
            "过去 30 天新增的客户资料",
            "某个项目缺少哪些关键文档",
            "内容近似但名字不同的文件",
            "某个人名出现在哪些文档里"
        ]
    }

    function relationQuestionCards() {
        return [
            { title: "这个文件跟什么有关？", detail: "围绕文件节点向外扩展到客户、人物、主题、合同、报价、会议纪要等关联对象。" },
            { title: "这个项目有哪些材料？", detail: "把需求、报价、合同、设计稿、开发说明、交付包和售后记录聚成一条项目链。" },
            { title: "这个主题在哪些地方出现过？", detail: "跨目录追踪同一主题词在不同项目、会议记录和文档版本中的出现位置。" },
            { title: "这个客户对应过哪些合同和报价？", detail: "建立客户节点和合同、报价、发票、回款、会议记录之间的多对多关系。" },
            { title: "这个人名在哪些文档里出现？", detail: "把人名从正文、标题、批注和邮件元数据中抽出来，形成个人知识轨迹。" }
        ]
    }

    function smartGraphNodes() {
        return [
            { title: fileBrowser.currentFolderName, subtitle: "当前主题", x: 0.48, y: 0.42, size: 96, color: "#DDEEFF", border: "#BCD8FF" },
            { title: "合同", subtitle: "正式文件", x: 0.15, y: 0.18, size: 64, color: "#F8F2DE", border: "#EBD8A4" },
            { title: "报价", subtitle: "商务线索", x: 0.78, y: 0.16, size: 64, color: "#E7F6E8", border: "#B9E0BF" },
            { title: "会议纪要", subtitle: "过程记录", x: 0.12, y: 0.68, size: 72, color: "#FDEDE7", border: "#F5C3B4" },
            { title: "客户", subtitle: "关系主体", x: 0.76, y: 0.66, size: 72, color: "#F1EBFF", border: "#D6C8FF" },
            { title: "人名", subtitle: "关键角色", x: 0.38, y: 0.82, size: 60, color: "#EAF4FF", border: "#C9E0FF" },
            { title: "主题词", subtitle: "语义标签", x: 0.62, y: 0.84, size: 60, color: "#EEF8F1", border: "#CCE4D3" }
        ]
    }

    function smartGraphLinks() {
        return [
            [0, 1], [0, 2], [0, 3], [0, 4], [0, 5], [0, 6], [1, 4], [2, 4], [3, 5]
        ]
    }

    function showOperationError(message) {
        if (!message || message.length === 0)
            return

        operationErrorDialog.messageText = message
        operationErrorDialog.open()
    }

    function runFileAction(success) {
        if (!success) {
            showOperationError(fileBrowser.lastErrorMessage || "操作失败。")
            return false
        }

        return true
    }

    function openEntryContextMenu(path, name, isDir, parentPath) {
        contextEntryPath = path
        contextEntryName = name
        contextEntryIsDir = isDir
        contextMenuParentPath = parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath
        popupMenuAt(entryContextMenu)
    }

    function openBackgroundContextMenu(parentPath) {
        contextEntryPath = ""
        contextEntryName = ""
        contextEntryIsDir = false
        contextMenuParentPath = parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath
        popupMenuAt(backgroundContextMenu)
    }

    function requestRename(path, name) {
        renameDialog.targetPath = path
        renameDialog.originalName = name
        renameField.text = name
        renameDialog.open()
    }

    function requestNewFolder(parentPath) {
        newFolderDialog.parentPath = parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath
        newFolderField.text = fileBrowser.suggestedFolderName(newFolderDialog.parentPath)
        newFolderDialog.open()
    }

    Component.onCompleted: {
        smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
        if (smartModeActive && !smartIndexManager.scanning && !smartIndexManager.hasScanResults)
            smartIndexManager.startFullScan()
        const availableWidth = Screen.desktopAvailableWidth || Screen.width
        const availableHeight = Screen.desktopAvailableHeight || Screen.height
        x = Math.max(0, Math.round((availableWidth - width) / 2))
        y = Math.max(24, Math.round((availableHeight - height) / 2))
    }

    header: Rectangle {
        height: 78
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop {
                position: 0.0
                color: window.active ? Qt.rgba(0.985, 0.986, 0.991, 0.78)
                                     : Qt.rgba(0.99, 0.99, 0.994, 0.9)
            }
            GradientStop {
                position: 1.0
                color: window.chromeFill
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: "#E1E3E8"
        }

        RowLayout {
            visible: !window.smartModeActive
            anchors.fill: parent
            anchors.leftMargin: titlebarInset
            anchors.rightMargin: 18
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 12

            FinderNavigationControl {
                Layout.preferredWidth: 74
                Layout.preferredHeight: 30
                canGoBack: fileBrowser.canGoBack
                canGoForward: fileBrowser.canGoForward
                onBackRequested: fileBrowser.goBack()
                onForwardRequested: fileBrowser.goForward()
            }

            FinderBreadcrumbBar {
                Layout.fillWidth: true
                Layout.preferredWidth: 420
                Layout.maximumWidth: 560
                Layout.preferredHeight: 34
                currentPath: fileBrowser.currentPath
                canGoUp: fileBrowser.currentPath !== "/"
                onPathChosen: path => fileBrowser.setCurrentPath(path)
                onUpRequested: fileBrowser.goUp()
                onCopyPathRequested: path => window.runFileAction(fileBrowser.copyPathToClipboard(path))
                onOpenTerminalRequested: path => window.runFileAction(fileBrowser.openTerminalAtPath(path))
            }

            Item {
                Layout.fillWidth: true
            }

            FinderModeSwitcher {
                Layout.preferredWidth: 134
                Layout.preferredHeight: 30
                enabled: !window.smartModeActive
                opacity: enabled ? 1.0 : 0.42
                currentMode: window.viewMode
                onModeChosen: mode => window.viewMode = mode
            }

            Rectangle {
                Layout.preferredWidth: 214
                Layout.preferredHeight: 34
                radius: 10
                color: Qt.rgba(1.0, 1.0, 1.0, 0.74)
                border.color: "#E0E2E8"
                opacity: window.smartModeActive ? 0.56 : 1.0

                MacSymbolIcon {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    pointSize: 14
                    symbolName: "magnifyingglass"
                    tintColor: "#9699A1"
                }

                TextField {
                    id: searchField
                    anchors.fill: parent
                    leftPadding: 34
                    rightPadding: 12
                    enabled: !window.smartModeActive
                    placeholderText: window.smartModeActive ? "智能模式使用下方工作台" : "搜索"
                    color: textPrimary
                    font.pixelSize: 13
                    background: Rectangle {
                        color: "transparent"
                        border.color: "transparent"
                    }
                    onTextEdited: fileBrowser.filterText = text
                }
            }
        }

        RowLayout {
            visible: window.smartModeActive
            anchors.fill: parent
            anchors.leftMargin: titlebarInset
            anchors.rightMargin: 18
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 14
                color: "#EAF3FF"
                border.color: "#D8E8FF"

                MacSymbolIcon {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    pointSize: 18
                    symbolName: "sparkles"
                    tintColor: window.accentColor
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    text: "智能模式"
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    color: window.textPrimary
                }

                Label {
                    text: smartIndexManager.scanning
                          ? ("全盘扫描中 · " + smartIndexManager.currentScanPath)
                          : "默认进行全盘扫描骨架统计，后续逐步接入内容解析和语义能力"
                    font.pixelSize: 12
                    color: window.textSecondary
                    elide: Text.ElideMiddle
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                radius: 9
                color: smartIndexManager.scanning ? "#EAF7F2" : "#F4F6FB"
                border.color: smartIndexManager.scanning ? "#D4EBDD" : "#E2E6EE"
                Layout.preferredHeight: 28
                Layout.preferredWidth: smartHeaderStatus.implicitWidth + 20

                Label {
                    id: smartHeaderStatus
                    anchors.centerIn: parent
                    text: smartIndexManager.scanning
                          ? ("文件 " + smartIndexManager.scannedFileCount + " · 文件夹 " + smartIndexManager.scannedDirectoryCount)
                          : "等待扫描"
                    font.pixelSize: 12
                    color: smartIndexManager.scanning ? "#177D62" : window.textSecondary
                }
            }
        }
    }

    Connections {
        target: fileBrowser

        function onCurrentPathChanged() {
            window.selectedIndex = -1
        }

        function onFilterTextChanged() {
            if (!searchField.activeFocus && searchField.text !== fileBrowser.filterText)
                searchField.text = fileBrowser.filterText
        }

        function onItemCountChanged() {
            if (window.selectedIndex >= fileBrowser.itemCount)
                window.selectedIndex = -1
        }
    }

    ListModel {
        id: smartSidebarModel

        ListElement {
            title: "资料总览"
            section: "资料总览"
            symbolName: "square.grid.2x2"
            smartKey: "overviewDashboard"
        }
        ListElement {
            title: "文件总览"
            section: "资料总览"
            symbolName: "doc.on.doc"
            smartKey: "overviewFiles"
        }
        ListElement {
            title: "语义搜索"
            section: "语义搜索"
            symbolName: "magnifyingglass"
            smartKey: "semanticSearch"
        }
        ListElement {
            title: "文件关系图谱"
            section: "文件关系图谱"
            symbolName: "point.3.connected.trianglepath.dotted"
            smartKey: "relationGraph"
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            id: sidebarPane
            Layout.preferredWidth: window.sidebarWidth
            Layout.minimumWidth: window.sidebarWidth
            Layout.maximumWidth: window.sidebarWidth
            Layout.fillHeight: true
            clip: true

            Rectangle {
                anchors.fill: parent
                color: window.sidebarFill
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.35) }
                    GradientStop { position: 1.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.08) }
                }
            }

            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: "#D9DCE3"
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 8
                anchors.bottomMargin: 10
                spacing: 10

                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: window.smartModeActive ? smartSidebarComponent : regularSidebarComponent
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    Layout.preferredHeight: 74
                    radius: 12
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.56)
                    border.color: "#DCE0E8"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        spacing: 8

                        Label {
                            text: "目录模式"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: window.textTertiary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 10
                            color: Qt.rgba(0.969, 0.973, 0.982, 0.96)
                            border.color: "#D8DCE4"

                            Rectangle {
                                width: (parent.width - 4) / 2
                                height: parent.height - 4
                                radius: 8
                                x: window.smartModeActive ? width + 2 : 2
                                y: 2
                                color: "#FFFFFF"
                                border.color: window.smartModeActive ? "#DCE8FB" : "#D8DCE4"

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 2
                                spacing: 0

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        MacSymbolIcon {
                                            width: 12
                                            height: 12
                                            pointSize: 12
                                            symbolName: "folder"
                                            tintColor: window.smartModeActive ? "#7B808A" : window.accentColor
                                        }

                                        Label {
                                            text: "常规"
                                            font.pixelSize: 12
                                            font.weight: window.smartModeActive ? Font.Medium : Font.DemiBold
                                            color: window.smartModeActive ? "#666B74" : "#1858AF"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: window.sidebarMode = "regular"
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        MacSymbolIcon {
                                            width: 12
                                            height: 12
                                            pointSize: 12
                                            symbolName: "sparkles"
                                            tintColor: window.smartModeActive ? window.accentColor : "#7B808A"
                                        }

                                        Label {
                                            text: "智能"
                                            font.pixelSize: 12
                                            font.weight: window.smartModeActive ? Font.DemiBold : Font.Medium
                                            color: window.smartModeActive ? "#1858AF" : "#666B74"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: window.sidebarMode = "smart"
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: contentPane
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: window.contentFill

            Loader {
                anchors.fill: parent
                sourceComponent: window.smartModeActive ? smartWorkspaceComponent : regularWorkspaceComponent
            }
        }
    }

    Menu {
        id: entryContextMenu
        popupType: Qt.platform.os === "osx" ? Popup.Native : (Qt.platform.pluginName !== "wayland" ? Popup.Window : Popup.Item)

        MenuItem {
            text: "打开"
            onTriggered: window.runFileAction(fileBrowser.openPath(window.contextEntryPath))
        }

        MenuSeparator {
        }

        MenuItem {
            text: "复制完整路径"
            onTriggered: window.runFileAction(fileBrowser.copyPathToClipboard(window.contextEntryPath))
        }

        MenuItem {
            text: "重命名…"
            onTriggered: window.requestRename(window.contextEntryPath, window.contextEntryName)
        }

        MenuItem {
            text: "移到废纸篓"
            onTriggered: {
                if (window.runFileAction(fileBrowser.moveEntryToTrash(window.contextEntryPath)))
                    window.selectedIndex = -1
            }
        }

        MenuSeparator {
        }

        MenuItem {
            text: "在 Terminal 中打开"
            onTriggered: window.runFileAction(fileBrowser.openTerminalAtPath(window.contextMenuParentPath))
        }

        MenuItem {
            text: "新建文件夹…"
            onTriggered: window.requestNewFolder(window.contextMenuParentPath)
        }

        MenuSeparator {
        }

        MenuItem {
            text: "刷新"
            onTriggered: fileBrowser.refresh()
        }
    }

    Menu {
        id: backgroundContextMenu
        popupType: Qt.platform.os === "osx" ? Popup.Native : (Qt.platform.pluginName !== "wayland" ? Popup.Window : Popup.Item)

        MenuItem {
            text: "在 Terminal 中打开"
            onTriggered: window.runFileAction(fileBrowser.openTerminalAtPath(window.contextMenuParentPath))
        }

        MenuItem {
            text: "新建文件夹…"
            onTriggered: window.requestNewFolder(window.contextMenuParentPath)
        }

        MenuItem {
            text: "复制当前目录路径"
            onTriggered: window.runFileAction(fileBrowser.copyPathToClipboard(window.contextMenuParentPath))
        }

        MenuSeparator {
        }

        MenuItem {
            text: "刷新"
            onTriggered: fileBrowser.refresh()
        }
    }

    Dialog {
        id: renameDialog

        property string targetPath: ""
        property string originalName: ""

        modal: true
        width: 368
        padding: 18
        title: "重命名"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        function submit() {
            if (window.runFileAction(fileBrowser.renameEntry(targetPath, renameField.text))) {
                window.selectedIndex = -1
                close()
            }
        }

        onOpened: {
            renameField.forceActiveFocus()
            renameField.selectAll()
        }

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                Layout.fillWidth: true
                text: renameDialog.originalName.length > 0
                      ? "输入“" + renameDialog.originalName + "”的新名称。"
                      : "输入新的名称。"
                wrapMode: Text.Wrap
                color: window.textSecondary
                font.pixelSize: 12
            }

            TextField {
                id: renameField
                Layout.fillWidth: true
                font.pixelSize: 13
                selectByMouse: true
                onAccepted: renameDialog.submit()
            }
        }

        footer: DialogButtonBox {
            standardButtons: DialogButtonBox.Ok | DialogButtonBox.Cancel

            onAccepted: renameDialog.submit()
            onRejected: renameDialog.close()
        }
    }

    Dialog {
        id: newFolderDialog

        property string parentPath: ""

        modal: true
        width: 384
        padding: 18
        title: "新建文件夹"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        function submit() {
            if (window.runFileAction(fileBrowser.createFolder(parentPath, newFolderField.text))) {
                window.selectedIndex = -1
                close()
            }
        }

        onOpened: {
            newFolderField.forceActiveFocus()
            newFolderField.selectAll()
        }

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                Layout.fillWidth: true
                text: "在当前目录中创建一个新的文件夹。"
                wrapMode: Text.Wrap
                color: window.textSecondary
                font.pixelSize: 12
            }

            TextField {
                id: newFolderField
                Layout.fillWidth: true
                font.pixelSize: 13
                selectByMouse: true
                onAccepted: newFolderDialog.submit()
            }
        }

        footer: DialogButtonBox {
            standardButtons: DialogButtonBox.Ok | DialogButtonBox.Cancel

            onAccepted: newFolderDialog.submit()
            onRejected: newFolderDialog.close()
        }
    }

    Dialog {
        id: operationErrorDialog

        property string messageText: ""

        modal: true
        width: 380
        padding: 18
        title: "操作失败"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        contentItem: Label {
            width: parent ? parent.width : undefined
            text: operationErrorDialog.messageText
            wrapMode: Text.Wrap
            color: window.textPrimary
            font.pixelSize: 13
        }

        footer: DialogButtonBox {
            standardButtons: DialogButtonBox.Ok
            onAccepted: operationErrorDialog.close()
        }
    }

    Component {
        id: regularSidebarComponent

        ListView {
            id: sidebarView
            anchors.fill: parent
            clip: true
            model: sidebarModel
            property string selectedSidebarPath: sidebarModel.selectedPathFor(fileBrowser.currentPath)
            spacing: 2
            section.property: "section"
            section.criteria: ViewSection.FullString
            currentIndex: -1

            section.delegate: Item {
                width: sidebarView.width
                height: 24

                Label {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: section
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: "#9599A2"
                }
            }

            delegate: Item {
                id: sidebarDelegate
                width: sidebarView.width
                height: 33

                required property string title
                required property string path
                required property string section
                required property string symbolName

                property bool active: sidebarView.selectedSidebarPath === path
                property bool hovered: rowMouse.containsMouse

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 29
                    radius: 8
                    color: active ? sidebarSelectedFill : (hovered ? hoverColor : "transparent")
                    border.color: active ? accentBorder : "transparent"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    spacing: 8

                    MacSymbolIcon {
                        symbolName: sidebarDelegate.symbolName
                        pointSize: 15
                        width: 18
                        height: 16
                        Layout.minimumWidth: 18
                        Layout.preferredWidth: 18
                        Layout.alignment: Qt.AlignVCenter
                        weight: "medium"
                        tintColor: active
                                   ? accentColor
                                   : (sidebarDelegate.section === "位置" ? "#848892" : "#2B8BFF")
                    }

                    Label {
                        text: title
                        color: active ? "#1758B0" : "#373A40"
                        font.pixelSize: 13
                        font.weight: active ? Font.DemiBold : Font.Medium
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: fileBrowser.setCurrentPath(path)
                }
            }

            ScrollBar.vertical: ScrollBar {
            }
        }
    }

    Component {
        id: smartSidebarComponent

        ListView {
            id: smartSidebarView
            anchors.fill: parent
            clip: true
            model: smartSidebarModel
            spacing: 2
            section.property: "section"
            section.criteria: ViewSection.FullString

            section.delegate: Item {
                width: smartSidebarView.width
                height: 24

                Label {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: section
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: "#9599A2"
                }
            }

            delegate: Item {
                id: smartSidebarDelegate
                width: smartSidebarView.width
                height: 34

                required property string title
                required property string section
                required property string symbolName
                required property string smartKey

                property bool active: window.smartSidebarSelection === smartKey
                property bool hovered: smartSidebarMouse.containsMouse

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 29
                    radius: 8
                    color: active ? sidebarSelectedFill : (hovered ? hoverColor : "transparent")
                    border.color: active ? accentBorder : "transparent"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 14
                    spacing: 8

                    MacSymbolIcon {
                        symbolName: smartSidebarDelegate.symbolName
                        pointSize: 15
                        width: 18
                        height: 16
                        Layout.minimumWidth: 18
                        Layout.preferredWidth: 18
                        Layout.alignment: Qt.AlignVCenter
                        weight: "medium"
                        tintColor: active ? accentColor
                                          : (smartSidebarDelegate.section === "文件关系图谱" ? "#7D68FF"
                                                                                              : (smartSidebarDelegate.section === "语义搜索" ? "#1E9C78" : "#2B8BFF"))
                    }

                    Label {
                        text: title
                        color: active ? "#1758B0" : "#373A40"
                        font.pixelSize: 13
                        font.weight: active ? Font.DemiBold : Font.Medium
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: smartSidebarMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: window.smartSidebarSelection = smartKey
                }
            }

            ScrollBar.vertical: ScrollBar {
            }
        }
    }

    Component {
        id: regularWorkspaceComponent

        Item {
            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? 34 : 0
                    visible: window.viewMode === "list"
                    color: Qt.rgba(0.981, 0.983, 0.988, 0.88)
                    border.color: "#E9EBF0"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        spacing: 14

                        Label {
                            text: "名称"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: textSecondary
                            Layout.fillWidth: true
                        }

                        Label {
                            text: "修改日期"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: textSecondary
                            Layout.preferredWidth: 174
                        }

                        Label {
                            text: "大小"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: textSecondary
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 92
                        }

                        Label {
                            text: "种类"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: textSecondary
                            Layout.preferredWidth: 146
                        }
                    }
                }

                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: window.viewMode === "columns"
                                     ? columnViewComponent
                                     : ((window.viewMode === "grid" || window.viewMode === "gallery")
                                        ? gridViewComponent
                                        : listViewComponent)
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    color: Qt.rgba(0.981, 0.983, 0.988, 0.88)
                    border.color: "#E9EBF0"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22

                        Label {
                            text: fileBrowser.itemCount + " 个项目"
                            font.pixelSize: 11
                            color: textSecondary
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Label {
                            text: fileBrowser.currentPath
                            font.pixelSize: 11
                            color: textTertiary
                            elide: Text.ElideMiddle
                            Layout.maximumWidth: 420
                        }
                    }
                }
            }
        }
    }

    Component {
        id: smartWorkspaceComponent

        Item {
            Flickable {
                id: smartScroll
                anchors.fill: parent
                clip: true
                contentWidth: width
                contentHeight: smartContentColumn.implicitHeight + 36

                Column {
                    id: smartContentColumn
                    x: 18
                    y: 18
                    width: Math.max(520, smartScroll.width - 36)
                    spacing: 18

                    Rectangle {
                        width: parent.width
                        radius: 22
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.82)
                        border.color: "#E6EAF1"
                        implicitHeight: heroColumn.implicitHeight + 34

                        ColumnLayout {
                            id: heroColumn
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true

                                Rectangle {
                                    Layout.preferredWidth: 42
                                    Layout.preferredHeight: 42
                                    radius: 14
                                    color: "#EAF3FF"
                                    border.color: "#D8E8FF"

                                    MacSymbolIcon {
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        pointSize: 18
                                        symbolName: window.smartSidebarSelection === "relationGraph"
                                                    ? "point.3.connected.trianglepath.dotted"
                                                    : (window.smartSidebarSelection === "semanticSearch"
                                                       ? "magnifyingglass"
                                                       : "sparkles")
                                        tintColor: window.smartSidebarSelection === "relationGraph"
                                                   ? "#715CFF"
                                                   : (window.smartSidebarSelection === "semanticSearch" ? "#14896A" : window.accentColor)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: window.smartSelectionTitle()
                                        font.pixelSize: 22
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: window.smartSelectionSubtitle()
                                        wrapMode: Text.Wrap
                                        font.pixelSize: 13
                                        color: window.textSecondary
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            Row {
                                spacing: 8

                                Rectangle {
                                    radius: 8
                                    color: "#F4F6FB"
                                    border.color: "#E2E6EE"
                                    height: 28
                                    width: scopeLabel.implicitWidth + 22

                                    Label {
                                        id: scopeLabel
                                        anchors.centerIn: parent
                                        text: "扫描根目录：" + (smartIndexManager.currentRootPath.length > 0
                                                                ? smartIndexManager.currentRootPath
                                                                : smartIndexManager.fullScanRoot)
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }

                                Rectangle {
                                    radius: 8
                                    color: "#F7F9FC"
                                    border.color: "#E6EAF1"
                                    height: 28
                                    width: countLabel.implicitWidth + 22

                                    Label {
                                        id: countLabel
                                        anchors.centerIn: parent
                                        text: smartIndexManager.scannedFileCount + " 个文件 · "
                                              + smartIndexManager.scannedDirectoryCount + " 个文件夹"
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                Button {
                                    text: smartIndexManager.scanning ? "扫描进行中" : "开始全盘扫描"
                                    enabled: !smartIndexManager.scanning
                                    onClicked: smartIndexManager.startFullScan()
                                }

                                Button {
                                    text: "重新扫描当前目录"
                                    enabled: !smartIndexManager.scanning
                                    onClicked: smartIndexManager.startScan(fileBrowser.currentPath)
                                }

                                Button {
                                    text: "停止"
                                    enabled: smartIndexManager.scanning
                                    visible: smartIndexManager.scanning
                                    onClicked: smartIndexManager.stopScan()
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Label {
                                    text: smartIndexManager.statusText
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 320
                                }
                            }

                            ProgressBar {
                                Layout.fillWidth: true
                                from: 0
                                to: Math.max(1, smartIndexManager.scanProgressMaximum)
                                value: smartIndexManager.scanProgressValue
                                visible: smartIndexManager.scanning || smartIndexManager.hasScanResults
                            }

                            Label {
                                text: "目录进度 " + smartIndexManager.scanProgressValue + " / "
                                      + smartIndexManager.scanProgressMaximum
                                      + " · 待处理 " + smartIndexManager.pendingDirectoryCount + " 个目录"
                                font.pixelSize: 12
                                color: window.textSecondary
                                visible: smartIndexManager.scanning || smartIndexManager.hasScanResults
                            }

                            Label {
                                visible: smartIndexManager.lastErrorMessage.length > 0
                                text: smartIndexManager.lastErrorMessage
                                font.pixelSize: 12
                                color: "#BA3F36"
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    Loader {
                        width: parent.width
                        sourceComponent: window.smartSidebarSelection === "overviewFiles"
                                         ? smartFileOverviewPage
                                         : (window.smartSidebarSelection === "semanticSearch"
                                            ? smartSemanticSearchPage
                                            : (window.smartSidebarSelection === "relationGraph"
                                               ? smartRelationGraphPage
                                               : smartOverviewDashboardPage))
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }
        }
    }

    Component {
        id: smartOverviewDashboardPage

        Item {
            implicitHeight: overviewLayout.implicitHeight

            ColumnLayout {
                id: overviewLayout
                width: parent.width
                spacing: 18

                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 960 ? 3 : (width > 660 ? 2 : 1)
                    rowSpacing: 14
                    columnSpacing: 14

                    Repeater {
                        model: window.smartOverviewCards()

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 132
                            radius: 18
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#E6EAF1"

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Label {
                                    text: modelData.title
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: window.textTertiary
                                }

                                Label {
                                    text: modelData.value
                                    font.pixelSize: 20
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                    wrapMode: Text.Wrap
                                }

                                Label {
                                    text: modelData.detail
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                    border.color: "#E6EAF1"
                    implicitHeight: summaryBlocks.implicitHeight + 32

                    ColumnLayout {
                        id: summaryBlocks
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 16

                        Label {
                            text: "目录热度概览"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: width > 760 ? 2 : 1
                            rowSpacing: 14
                            columnSpacing: 14

                            Rectangle {
                                Layout.fillWidth: true
                                radius: 16
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: dirColumn.implicitHeight + 24

                                Column {
                                    id: dirColumn
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    Label {
                                        text: "热点目录"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                    }

                                    Repeater {
                                        model: smartIndexManager.topDirectories

                                        delegate: Row {
                                            required property var modelData

                                            spacing: 8

                                            Rectangle {
                                                width: 6
                                                height: 6
                                                radius: 3
                                                y: 6
                                                color: "#5A9CFF"
                                            }

                                            Label {
                                                text: modelData.label + " · " + modelData.fileCount + " 个文件"
                                                      + (modelData.childDirectoryCount !== undefined
                                                         ? (" · " + modelData.childDirectoryCount + " 个子目录")
                                                         : "")
                                                font.pixelSize: 12
                                                color: window.textSecondary
                                            }
                                        }
                                    }

                                    Label {
                                        visible: smartIndexManager.topDirectories.length === 0
                                        text: "还没有目录统计，先运行一次扫描。"
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                radius: 16
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: typeColumn.implicitHeight + 24

                                Column {
                                    id: typeColumn
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    Label {
                                        text: "最近扫描摘要"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                    }

                                    Label {
                                        visible: smartIndexManager.recentRuns.length > 0
                                        text: smartIndexManager.recentRuns.length > 0
                                              ? ("范围：" + smartIndexManager.recentRuns[0].rootPath)
                                              : ""
                                        wrapMode: Text.WrapAnywhere
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    Label {
                                        visible: smartIndexManager.recentRuns.length > 0
                                        text: smartIndexManager.recentRuns.length > 0
                                              ? ("已扫描 " + smartIndexManager.recentRuns[0].processedFiles
                                                 + " / " + smartIndexManager.recentRuns[0].queuedFiles
                                                 + " 个目录，发现 " + smartIndexManager.recentRuns[0].indexedFiles + " 个文件")
                                              : ""
                                        wrapMode: Text.Wrap
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    Label {
                                        visible: smartIndexManager.recentRuns.length > 0
                                        text: smartIndexManager.recentRuns.length > 0
                                              ? ("跳过目录：" + smartIndexManager.recentRuns[0].skippedDirectories + " 个")
                                              : ""
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    Label {
                                        visible: smartIndexManager.recentRuns.length === 0
                                        text: "扫描完成后，这里会显示最近一次任务的范围和统计。"
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(0.992, 0.994, 0.998, 0.92)
                    border.color: "#E6EAF1"
                    implicitHeight: adviceColumn.implicitHeight + 32

                    ColumnLayout {
                        id: adviceColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "扫描骨架下一步"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            radius: 14
                            color: "#F7FAFF"
                            border.color: "#DDE8F8"
                            implicitHeight: hintOne.implicitHeight + 22

                            Label {
                                id: hintOne
                                anchors.fill: parent
                                anchors.margins: 12
                                text: "先把全盘扫描跑通并稳定落库。这样每次打开应用，都能直接看到目录热度和扫描历史，不必重新开始。"
                                wrapMode: Text.Wrap
                                font.pixelSize: 13
                                color: window.textSecondary
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            radius: 14
                            color: "#FBFCFF"
                            border.color: "#E6EAF1"
                            implicitHeight: hintTwo.implicitHeight + 22

                            Label {
                                id: hintTwo
                                anchors.fill: parent
                                anchors.margins: 12
                                text: "下一阶段再按目录补文件内容提取、标签分类和关系抽取，这样语义搜索和图谱就能逐步从骨架统计走向真实理解。"
                                wrapMode: Text.Wrap
                                font.pixelSize: 13
                                color: window.textSecondary
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
                    implicitHeight: recentRunsColumn.implicitHeight + 32

                    ColumnLayout {
                        id: recentRunsColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "最近扫描任务"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Repeater {
                            model: smartIndexManager.recentRuns

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: runInfo.implicitHeight + 22

                                Column {
                                    id: runInfo
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 6

                                    Row {
                                        spacing: 8

                                        Label {
                                            text: modelData.rootLabel
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            color: window.textPrimary
                                        }

                                        Label {
                                            text: runStatusLabel(modelData.status)
                                            font.pixelSize: 12
                                            color: modelData.status === "completed" ? "#1E8A6A" : "#8A6A1E"
                                        }
                                    }

                                    Label {
                                        text: "已扫描 " + modelData.processedFiles + " / " + modelData.queuedFiles
                                              + " 个目录，发现 " + modelData.indexedFiles + " 个文件"
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }
                            }
                        }

                        Label {
                            visible: smartIndexManager.recentRuns.length === 0
                            text: "还没有历史任务。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }
                    }
                }
            }
        }
    }

    Component {
        id: smartFileOverviewPage

        Item {
            implicitHeight: fileOverviewLayout.implicitHeight

            ColumnLayout {
                id: fileOverviewLayout
                width: parent.width
                spacing: 18

                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 960 ? 3 : (width > 660 ? 2 : 1)
                    rowSpacing: 14
                    columnSpacing: 14

                    Repeater {
                        model: window.smartFileCards()

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 132
                            radius: 18
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#E6EAF1"

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Label {
                                    text: modelData.title
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: window.textTertiary
                                }

                                Label {
                                    text: modelData.value
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                    wrapMode: Text.WrapAnywhere
                                }

                                Label {
                                    text: modelData.detail
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
                    implicitHeight: fileHintColumn.implicitHeight + 32

                    ColumnLayout {
                        id: fileHintColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "文件总览希望帮你先回答这些问题"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Repeater {
                            model: [
                                "哪些目录最值得先整理，整理后收益最大？",
                                "哪些文件只是导出残留、重复副本或临时中间件？",
                                "哪些项目资料已经接近完整，哪些还缺关键文档？"
                            ]

                            delegate: Rectangle {
                                required property string modelData

                                Layout.fillWidth: true
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: textItem.implicitHeight + 20

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    Rectangle {
                                        width: 8
                                        height: 8
                                        radius: 4
                                        y: 5
                                        color: window.accentColor
                                    }

                                    Label {
                                        id: textItem
                                        width: parent.width - 24
                                        text: modelData
                                        wrapMode: Text.Wrap
                                        font.pixelSize: 13
                                        color: window.textSecondary
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: smartSemanticSearchPage

        Item {
            implicitHeight: semanticLayout.implicitHeight

            ColumnLayout {
                id: semanticLayout
                width: parent.width
                spacing: 18

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
                    implicitHeight: semanticHero.implicitHeight + 30

                    ColumnLayout {
                        id: semanticHero
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: semanticSearchRow.implicitHeight + 18
                            radius: 13
                            color: "#F7FAFE"
                            border.color: "#DDE8F8"

                            RowLayout {
                                id: semanticSearchRow
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                MacSymbolIcon {
                                    width: 16
                                    height: 16
                                    pointSize: 16
                                    symbolName: "magnifyingglass"
                                    tintColor: "#158A6B"
                                }

                                TextField {
                                    id: semanticQueryField
                                    Layout.fillWidth: true
                                    placeholderText: "例如：去年某客户的报价、合同和会议纪要"
                                    text: smartIndexManager.semanticQuery
                                    onAccepted: smartIndexManager.searchSemantic(text)
                                }

                                Button {
                                    text: "搜索"
                                    onClicked: smartIndexManager.searchSemantic(semanticQueryField.text)
                                }

                                Button {
                                    text: "清空"
                                    enabled: semanticQueryField.text.length > 0
                                    onClicked: {
                                        semanticQueryField.clear()
                                        smartIndexManager.searchSemantic("")
                                    }
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: window.semanticQueryChips()

                                delegate: Rectangle {
                                    required property string modelData

                                    radius: 9
                                    color: "#F5F7FB"
                                    border.color: "#E2E7F0"
                                    height: 28
                                    width: chipLabel.implicitWidth + 18

                                    Label {
                                        id: chipLabel
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            semanticQueryField.text = modelData
                                            smartIndexManager.searchSemantic(modelData)
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            Label {
                                text: smartIndexManager.semanticResults.length > 0
                                      ? "已找到 " + smartIndexManager.semanticResults.length + " 条候选结果"
                                      : (smartIndexManager.indexedFileCount > 0
                                         ? "当前没有命中结果"
                                         : "当前阶段先完成扫描骨架")
                                font.pixelSize: 12
                                color: window.textSecondary
                            }

                            Label {
                                text: "可全文检索文件：" + smartIndexManager.extractedTextFileCount
                                font.pixelSize: 12
                                color: window.textSecondary
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Label {
                                text: smartIndexManager.scanning
                                      ? ("扫描进行中 · 目录 " + smartIndexManager.scanProgressValue + "/"
                                         + smartIndexManager.scanProgressMaximum)
                                      : "内容检索将在后续阶段补全"
                                font.pixelSize: 12
                                color: smartIndexManager.scanning ? "#177D62" : window.textSecondary
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                    border.color: "#E6EAF1"
                    implicitHeight: semanticResultColumn.implicitHeight + 32

                    ColumnLayout {
                        id: semanticResultColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "检索结果"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Repeater {
                            model: smartIndexManager.semanticResults

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: resultInfo.implicitHeight + 24

                                ColumnLayout {
                                    id: resultInfo
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            color: window.textPrimary
                                            elide: Text.ElideMiddle
                                        }

                                        Rectangle {
                                            radius: 8
                                            color: "#EAF7F2"
                                            border.color: "#D4EBDD"
                                            width: scoreLabel.implicitWidth + 16
                                            height: 24

                                            Label {
                                                id: scoreLabel
                                                anchors.centerIn: parent
                                                text: modelData.score > 0 ? ("匹配度 " + modelData.score) : modelData.kind
                                                font.pixelSize: 11
                                                color: "#177D62"
                                            }
                                        }
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.preview
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.directoryPath
                                        elide: Text.ElideMiddle
                                        font.pixelSize: 11
                                        color: window.textTertiary
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        Label {
                                            text: modelData.kind + " · " + modelData.sizeText
                                            font.pixelSize: 11
                                            color: window.textSecondary
                                        }

                                        Label {
                                            text: modelData.extractedCharCount > 0
                                                  ? ("已抽取文本 " + modelData.extractedCharCount + " 字")
                                                  : "未抽取正文"
                                            font.pixelSize: 11
                                            color: window.textSecondary
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Button {
                                            text: "打开"
                                            onClicked: fileBrowser.openPath(modelData.path)
                                        }

                                        Button {
                                            text: "复制路径"
                                            onClicked: fileBrowser.copyPathToClipboard(modelData.path)
                                        }

                                        Button {
                                            text: "关系"
                                            onClicked: {
                                                smartIndexManager.refreshRelationGraph(modelData.directoryPath)
                                                window.smartSidebarSelection = "relationGraph"
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Label {
                            visible: smartIndexManager.semanticResults.length === 0
                            text: smartIndexManager.indexedFileCount > 0
                                  ? "没有命中结果，换一个关键词或先扩大索引范围。"
                                  : "先运行索引，语义搜索才会有数据。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 960 ? 3 : (width > 660 ? 2 : 1)
                    rowSpacing: 14
                    columnSpacing: 14

                    Repeater {
                        model: window.semanticFeatureCards()

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 142
                            radius: 18
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#E6EAF1"

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Label {
                                    text: modelData.title
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                    wrapMode: Text.Wrap
                                }

                                Label {
                                    text: modelData.detail
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: smartRelationGraphPage

        Item {
            implicitHeight: relationLayout.implicitHeight

            ColumnLayout {
                id: relationLayout
                width: parent.width
                spacing: 18

                Rectangle {
                    id: graphCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 380
                    radius: 22
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                    border.color: "#E6EAF1"
                    clip: true

                    Canvas {
                        id: relationCanvas
                        anchors.fill: parent
                        anchors.margins: 18

                        onPaint: {
                            const ctx = getContext("2d")
                            const nodes = smartIndexManager.graphNodes
                            const links = smartIndexManager.graphLinks
                            ctx.clearRect(0, 0, width, height)
                            ctx.lineWidth = 1.5
                            ctx.strokeStyle = "rgba(111, 140, 198, 0.32)"

                            for (let index = 0; index < links.length; ++index) {
                                const link = links[index]
                                const fromNode = nodes[link[0]]
                                const toNode = nodes[link[1]]
                                const fromX = fromNode.x * width
                                const fromY = fromNode.y * height
                                const toX = toNode.x * width
                                const toY = toNode.y * height
                                ctx.beginPath()
                                ctx.moveTo(fromX, fromY)
                                ctx.lineTo(toX, toY)
                                ctx.stroke()
                            }
                        }

                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        Connections {
                            target: smartIndexManager

                            function onGraphChanged() {
                                relationCanvas.requestPaint()
                            }
                        }
                    }

                    Repeater {
                        model: smartIndexManager.graphNodes

                        delegate: Rectangle {
                            required property var modelData

                            width: modelData.size
                            height: modelData.size
                            radius: width / 2
                            color: modelData.color
                            border.color: modelData.border
                            border.width: 1
                            x: 18 + modelData.x * (graphCard.width - 36 - width)
                            y: 18 + modelData.y * (graphCard.height - 36 - height)

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 16
                                spacing: 2

                                Label {
                                    width: parent.width
                                    text: modelData.title
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    font.pixelSize: modelData.size > 80 ? 15 : 12
                                    font.weight: Font.DemiBold
                                    color: "#26303A"
                                }

                                Label {
                                    width: parent.width
                                    text: modelData.subtitle
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.Wrap
                                    font.pixelSize: 10
                                    color: "#6D7480"
                                }
                            }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 960 ? 4 : (width > 700 ? 2 : 1)
                    rowSpacing: 14
                    columnSpacing: 14

                    Repeater {
                        model: smartIndexManager.graphHighlights

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 118
                            radius: 18
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#E6EAF1"

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Label {
                                    text: modelData.title
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: window.textTertiary
                                }

                                Label {
                                    text: modelData.value
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                    wrapMode: Text.Wrap
                                }

                                Label {
                                    text: modelData.detail
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
                    implicitHeight: relatedItemColumn.implicitHeight + 32

                    ColumnLayout {
                        id: relatedItemColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true

                            Label {
                                text: "最近关联材料"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: window.textPrimary
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Button {
                                text: "聚焦当前目录"
                                onClicked: smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
                            }
                        }

                        Repeater {
                            model: smartIndexManager.graphRelatedItems

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: relatedInfo.implicitHeight + 22

                                RowLayout {
                                    id: relatedInfo
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.title
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            color: window.textPrimary
                                            elide: Text.ElideMiddle
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.subtitle
                                            font.pixelSize: 12
                                            color: window.textSecondary
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.path
                                            font.pixelSize: 11
                                            color: window.textTertiary
                                            elide: Text.ElideMiddle
                                        }
                                    }

                                    Button {
                                        text: "打开"
                                        onClicked: fileBrowser.openPath(modelData.path)
                                    }
                                }
                            }
                        }

                        Label {
                            visible: smartIndexManager.graphRelatedItems.length === 0
                            text: "当前关系图还没有关联材料，先索引这个目录或切换到有数据的目录。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
                    implicitHeight: relationQuestionsColumn.implicitHeight + 32

                    ColumnLayout {
                        id: relationQuestionsColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "关系图谱应该帮助回答的问题"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Repeater {
                            model: window.relationQuestionCards()

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: relationText.implicitHeight + 22

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 6

                                    Label {
                                        text: modelData.title
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                        wrapMode: Text.Wrap
                                    }

                                    Label {
                                        id: relationText
                                        width: parent.width
                                        text: modelData.detail
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: listViewComponent

        Item {
            ListView {
                id: fileList
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 8
                anchors.bottomMargin: 12
                clip: true
                spacing: 1
                model: fileBrowser

                delegate: Item {
                    width: fileList.width
                    height: 40

                    required property int index
                    required property string name
                    required property string path
                    required property string modified
                    required property string sizeText
                    required property string kind
                    required property string iconSource
                    required property bool isDir

                    property bool selected: window.selectedIndex === index
                    property bool contextSelected: entryContextMenu.opened && window.contextEntryPath === path
                    property bool hovered: listMouse.containsMouse

                    Rectangle {
                        anchors.fill: parent
                        radius: 9
                        color: (selected || contextSelected) ? accentFill : (hovered ? "#F7F8FB" : "transparent")
                        border.color: (selected || contextSelected) ? accentBorder : "transparent"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 14
                        spacing: 10

                        RowLayout {
                            spacing: 10
                            Layout.fillWidth: true

                            Image {
                                source: iconSource
                                sourceSize.width: 20
                                sourceSize.height: 20
                                width: 20
                                height: 20
                                fillMode: Image.PreserveAspectFit
                            }

                            Label {
                                text: name
                                font.pixelSize: 13
                                font.weight: isDir ? Font.DemiBold : Font.Medium
                                color: textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Label {
                            text: modified
                            font.pixelSize: 12
                            color: textSecondary
                            Layout.preferredWidth: 174
                            elide: Text.ElideRight
                        }

                        Label {
                            text: sizeText
                            font.pixelSize: 12
                            color: textSecondary
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 92
                        }

                        Label {
                            text: kind
                            font.pixelSize: 12
                            color: textSecondary
                            Layout.preferredWidth: 146
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        visible: !selected && !contextSelected && index < fileBrowser.itemCount - 1
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 42
                        anchors.bottom: parent.bottom
                        height: 1
                        color: "#F0F0F3"
                    }

                    MouseArea {
                        id: listMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            window.selectedIndex = index
                            if (window.isContextMenuTrigger(mouse)) {
                                window.openEntryContextMenu(path,
                                                            name,
                                                            isDir,
                                                            fileBrowser.currentPath)
                            }
                        }
                        onDoubleClicked: {
                            window.selectedIndex = index
                            fileBrowser.openEntry(index)
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: eventPoint => {
                        const position = eventPoint.position
                        if (fileList.indexAt(position.x, position.y) < 0)
                            window.openBackgroundContextMenu(fileBrowser.currentPath)
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: fileBrowser.itemCount === 0

                Rectangle {
                    width: 64
                    height: 64
                    radius: 20
                    color: "#F4F5F8"
                    anchors.horizontalCenter: parent.horizontalCenter

                    MacSymbolIcon {
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        pointSize: 24
                        symbolName: fileBrowser.filterText.length > 0 ? "magnifyingglass" : "folder"
                        tintColor: "#A5A8B0"
                    }
                }

                Label {
                    text: fileBrowser.filterText.length > 0 ? "没有匹配的文件" : "此文件夹为空"
                    font.pixelSize: 16
                    color: "#4C4D55"
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Label {
                    text: fileBrowser.filterText.length > 0 ? "试试更短的关键词，或切换目录后再搜索。" : "当前目录下暂时没有可显示的项目。"
                    font.pixelSize: 12
                    color: "#8E9098"
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    Component {
        id: columnViewComponent

        Item {
            RowLayout {
                anchors.fill: parent
                spacing: 0

                Flickable {
                    id: columnFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: columnRow.width
                    contentHeight: height

                    Connections {
                        target: columnBrowser

                        function onColumnsChanged() {
                            Qt.callLater(function() {
                                columnFlick.contentX = Math.max(0,
                                                                columnFlick.contentWidth - columnFlick.width)
                            })
                        }
                    }

                    Row {
                        id: columnRow
                        height: columnFlick.height
                        spacing: 0

                        Repeater {
                            model: columnBrowser.columns

                            delegate: Rectangle {
                                id: columnShell

                                required property var modelData

                                width: 220
                                height: columnFlick.height
                                color: index % 2 === 0
                                       ? Qt.rgba(0.991, 0.992, 0.996, 0.82)
                                       : Qt.rgba(0.982, 0.984, 0.99, 0.78)

                                Rectangle {
                                    anchors.right: parent.right
                                    width: 1
                                    height: parent.height
                                    color: "#E8EAF0"
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 32
                                        color: Qt.rgba(1.0, 1.0, 1.0, 0.34)
                                        border.color: "#ECEEF3"

                                        Label {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            verticalAlignment: Text.AlignVCenter
                                            text: columnShell.modelData.title
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            color: textSecondary
                                            elide: Text.ElideRight
                                        }
                                    }

                                    ListView {
                                        id: columnList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.leftMargin: 6
                                        Layout.rightMargin: 6
                                        Layout.topMargin: 6
                                        Layout.bottomMargin: 8
                                        clip: true
                                        spacing: 2
                                        model: columnShell.modelData.items

                                        delegate: Item {
                                            id: itemDelegate

                                            required property var modelData

                                            width: columnList.width
                                            height: 30

                                            property bool selected: columnShell.modelData.selectedPath === modelData.path
                                            property bool contextSelected: entryContextMenu.opened
                                                                           && window.contextEntryPath === itemDelegate.modelData.path
                                            property bool effectiveSelected: selected || contextSelected
                                            property bool hovered: columnMouse.containsMouse

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 8
                                                color: effectiveSelected ? accentFill : (hovered ? "#F2F4F9" : "transparent")
                                                border.color: effectiveSelected ? accentBorder : "transparent"
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 8
                                                spacing: 8

                                                Image {
                                                    source: itemDelegate.modelData.iconSource
                                                    sourceSize.width: 16
                                                    sourceSize.height: 16
                                                    width: 16
                                                    height: 16
                                                    fillMode: Image.PreserveAspectFit
                                                }

                                                Label {
                                                    text: itemDelegate.modelData.name
                                                    font.pixelSize: 12
                                                    font.weight: effectiveSelected ? Font.DemiBold : Font.Medium
                                                    color: effectiveSelected ? "#1758B0" : textPrimary
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                MacSymbolIcon {
                                                    visible: itemDelegate.modelData.isDir
                                                    width: 10
                                                    height: 10
                                                    pointSize: 10
                                                    weight: "semibold"
                                                    symbolName: "chevron.right"
                                                    tintColor: effectiveSelected ? accentColor : "#9A9DA5"
                                                }
                                            }

                                            MouseArea {
                                                id: columnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                onClicked: mouse => {
                                                    if (window.isContextMenuTrigger(mouse)) {
                                                        window.openEntryContextMenu(itemDelegate.modelData.path,
                                                                                    itemDelegate.modelData.name,
                                                                                    itemDelegate.modelData.isDir,
                                                                                    columnShell.modelData.directoryPath)
                                                        return
                                                    }

                                                    columnBrowser.activateEntry(itemDelegate.modelData.path,
                                                                                itemDelegate.modelData.isDir)
                                                }
                                                onDoubleClicked: columnBrowser.openEntry(itemDelegate.modelData.path,
                                                                                        itemDelegate.modelData.isDir)
                                            }
                                        }

                                        TapHandler {
                                            acceptedButtons: Qt.RightButton
                                            onTapped: eventPoint => {
                                                const position = eventPoint.position
                                                if (columnList.indexAt(position.x, position.y) < 0)
                                                    window.openBackgroundContextMenu(columnShell.modelData.directoryPath)
                                            }
                                        }

                                        ScrollBar.vertical: ScrollBar {
                                        }
                                    }
                                }
                            }
                        }
                    }

                    ScrollBar.horizontal: ScrollBar {
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 232
                    Layout.minimumWidth: 200
                    Layout.fillHeight: true
                    color: Qt.rgba(0.985, 0.987, 0.992, 0.9)

                    Rectangle {
                        anchors.left: parent.left
                        width: 1
                        height: parent.height
                        color: "#E4E7ED"
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Rectangle {
                            width: 96
                            height: 96
                            radius: 24
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#ECEEF3"
                            anchors.horizontalCenter: parent.horizontalCenter

                            Image {
                                anchors.centerIn: parent
                                width: 52
                                height: 52
                                source: columnBrowser.previewItem.iconSource || ""
                                sourceSize.width: 52
                                sourceSize.height: 52
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        Label {
                            width: parent.width
                            text: columnBrowser.previewItem.name || fileBrowser.currentFolderName
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                            color: textPrimary
                        }

                        Label {
                            width: parent.width
                            text: columnBrowser.previewItem.caption || ""
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 12
                            color: textSecondary
                            visible: text.length > 0
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: "#EAECF1"
                        }

                        Column {
                            width: parent.width
                            spacing: 10

                            Label {
                                width: parent.width
                                text: "种类"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: textTertiary
                            }

                            Label {
                                width: parent.width
                                text: columnBrowser.previewItem.kind || "-"
                                font.pixelSize: 12
                                color: textPrimary
                                wrapMode: Text.Wrap
                            }

                            Label {
                                width: parent.width
                                text: "修改时间"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: textTertiary
                            }

                            Label {
                                width: parent.width
                                text: columnBrowser.previewItem.modified || "-"
                                font.pixelSize: 12
                                color: textPrimary
                                wrapMode: Text.Wrap
                            }

                            Label {
                                width: parent.width
                                text: "位置"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: textTertiary
                            }

                            Label {
                                width: parent.width
                                text: columnBrowser.previewItem.path || fileBrowser.currentPath
                                font.pixelSize: 12
                                color: textPrimary
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: gridViewComponent

        Item {
            GridView {
                id: gridView
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 14
                anchors.bottomMargin: 18
                model: fileBrowser
                cellWidth: 122
                cellHeight: 106
                clip: true

                delegate: Item {
                    width: gridView.cellWidth
                    height: gridView.cellHeight

                    required property int index
                    required property string name
                    required property string path
                    required property string iconSource
                    required property bool isDir

                    property bool selected: window.selectedIndex === index
                    property bool contextSelected: entryContextMenu.opened && window.contextEntryPath === path
                    property bool hovered: gridMouse.containsMouse

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 6
                        radius: 16
                        color: (selected || contextSelected) ? accentFill : (hovered ? "#F7F8FB" : "transparent")
                        border.color: (selected || contextSelected) ? accentBorder : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 22
                        spacing: 10

                        Rectangle {
                            width: 68
                            height: 68
                            radius: 18
                            color: isDir ? "#F4F5F8" : "#F7F8FB"
                            anchors.horizontalCenter: parent.horizontalCenter

                            Image {
                                anchors.centerIn: parent
                                source: iconSource
                                sourceSize.width: 40
                                sourceSize.height: 40
                                width: 40
                                height: 40
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        Label {
                            width: parent.width
                            text: name
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            color: textPrimary
                            font.pixelSize: 12
                            font.weight: isDir ? Font.DemiBold : Font.Medium
                        }
                    }

                    MouseArea {
                        id: gridMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            window.selectedIndex = index
                            if (window.isContextMenuTrigger(mouse)) {
                                window.openEntryContextMenu(path,
                                                            name,
                                                            isDir,
                                                            fileBrowser.currentPath)
                            }
                        }
                        onDoubleClicked: {
                            window.selectedIndex = index
                            fileBrowser.openEntry(index)
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: eventPoint => {
                        const position = eventPoint.position
                        if (gridView.indexAt(position.x, position.y) < 0)
                            window.openBackgroundContextMenu(fileBrowser.currentPath)
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: fileBrowser.itemCount === 0

                Rectangle {
                    width: 64
                    height: 64
                    radius: 20
                    color: "#F4F5F8"
                    anchors.horizontalCenter: parent.horizontalCenter

                    MacSymbolIcon {
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        pointSize: 24
                        symbolName: fileBrowser.filterText.length > 0 ? "magnifyingglass" : "square.grid.2x2"
                        tintColor: "#A5A8B0"
                    }
                }

                Label {
                    text: fileBrowser.filterText.length > 0 ? "没有匹配的项目" : "此视图中没有项目"
                    font.pixelSize: 16
                    color: "#4C4D55"
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }
}

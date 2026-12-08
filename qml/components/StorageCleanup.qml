pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts

Item {
    id: root
    objectName: "storageCleanupPage"

    property var manager: null
    property var browser: null
    property color accentColor: "#0A84FF"
    property color successColor: "#248A3D"
    property color warningColor: "#9A6700"
    property color primaryTextColor: "#202124"
    property color secondaryTextColor: "#6E7078"
    property color tertiaryTextColor: "#9EA1A9"
    property color surfaceColor: "#FFFFFF"
    property color subtleColor: "#F4F5F7"
    property color borderColor: "#DEE0E6"
    property bool darkAppearance: false

    signal operationError(string message)

    property string activeCategoryId: ""
    property var checkedPaths: ({})

    readonly property bool scanning: !!manager && manager.scanning
    readonly property bool incrementalScan: scanning && !!manager.incrementalScan
    readonly property bool cleaning: !!manager && manager.cleaning
    readonly property bool hasScanned: !!manager && manager.hasScanned
    readonly property real totalBytes: manager ? manager.totalBytes : 0
    readonly property bool hasUsage: totalBytes > 0 && manager.availableBytes >= 0
    readonly property real availableBytes: hasUsage ? Math.min(totalBytes, manager.availableBytes) : -1
    readonly property real usedBytes: hasUsage ? totalBytes - availableBytes : -1
    readonly property real usedFraction: hasUsage ? usedBytes / totalBytes : 0
    readonly property var categories: manager ? manager.categories : []
    readonly property var allEntries: manager ? manager.entries : []
    readonly property var currentCategory: categories.find(category => category.id === activeCategoryId)
                                           || categories[0] || null
    readonly property var categoryEntries: currentCategory
                                           ? allEntries.filter(entry => entry.categoryId === currentCategory.id) : []
    readonly property string query: filterField.text.trim().toLowerCase()
    readonly property var visibleEntries: query.length > 0
                                           ? categoryEntries.filter(entry => entry.path.toLowerCase().includes(query)
                                                                             || entry.name.toLowerCase().includes(query))
                                           : categoryEntries
    readonly property var selectableVisiblePaths: visibleEntries.filter(entry => entry.canTrash)
                                                                .map(entry => entry.path)
    readonly property bool canSelectAllVisible: selectableVisiblePaths.length > 0 && !scanning && !cleaning
    readonly property bool allVisibleSelected: selectableVisiblePaths.length > 0
                                               && selectableVisiblePaths.every(path => checkedPaths[path])
    readonly property bool listCommandsEnabled: !scanning && !cleaning && !filterField.activeFocus
                                                && !reviewDialog.visible && !failureDialog.visible
    readonly property var selectedEntries: allEntries.filter(entry => entry.canTrash && checkedPaths[entry.path])
    readonly property real selectedBytes: selectedEntries.reduce((total, entry) => total + entry.bytes, 0)
    readonly property var cleanupResult: manager ? manager.cleanupResult : ({})
    readonly property var failures: cleanupResult.failures || []
    readonly property string categoryNotice: {
        if (!currentCategory)
            return ""
        if (hasScanned && !currentCategory.available)
            return currentCategory.reason || "无法访问此目录。"
        const notices = []
        if (!currentCategory.canTrash)
            notices.push("只读")
        if (currentCategory.id === "downloads")
            notices.push("100 MiB 起")
        if (hasScanned && currentCategory.partial)
            notices.push(currentCategory.skippedCount > 0 ? "部分可读" : "扫描未完成")
        if (hasScanned && currentCategory.truncated)
            notices.push("仅列较大文件")
        return notices.join(" · ")
    }
    readonly property string statusMessage: {
        if (!manager)
            return ""
        if (scanning || cleaning)
            return manager.statusText
        if (failures.length > 0 || cleanupResult.movedCount > 0) {
            const moved = cleanupResult.movedCount || 0
            const summary = moved + " 项已移到废纸篓"
            return failures.length > 0 ? summary + " · " + failures.length + " 项失败" : summary
        }
        return manager.errorMessage || manager.statusText
    }

    Component.onCompleted: {
        if (manager) {
            manager.refreshDiskSpace()
            manager.restoreAndRefresh()
        }
    }

    onScanningChanged: {
        if (scanning) {
            checkedPaths = ({})
            if (reviewDialog && reviewDialog.visible)
                reviewDialog.reject()
        }
    }

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    function formatBytes(bytes) {
        if (bytes < 0)
            return "—"
        return Qt.locale().formattedDataSize(bytes, 1, Locale.DataSizeSIFormat)
    }

    function categorySymbol(id) {
        const symbols = {
            caches: "square.stack.3d.up",
            logs: "doc.text",
            developer: "hammer",
            downloads: "arrow.down.circle",
            system: "lock.shield",
            library: "books.vertical"
        }
        return symbols[id] || "folder"
    }

    function changeSelection(targetPaths, selected) {
        const paths = Object.assign({}, checkedPaths)
        for (const path of targetPaths) {
            if (selected)
                paths[path] = true
            else
                delete paths[path]
        }
        checkedPaths = paths
    }

    function selectAllVisible() {
        if (canSelectAllVisible)
            changeSelection(selectableVisiblePaths, true)
    }

    function reveal(path) {
        if (browser && !browser.revealInFinder(path))
            root.operationError(browser.lastErrorMessage || "无法在 Finder 中显示该项目。")
    }

    function reviewSelection() {
        if (selectedEntries.length > 0 && !scanning && !cleaning) {
            reviewDialog.entries = selectedEntries.slice()
            reviewDialog.open()
        }
    }

    Connections {
        target: root.manager

        function onResultsChanged() {
            const retainedPaths = {}
            for (const entry of root.selectedEntries)
                retainedPaths[entry.path] = true
            root.checkedPaths = retainedPaths
        }
    }

    component Panel: Rectangle {
        radius: 12
        color: root.surfaceColor
        border.color: root.borderColor
    }

    component SectionLabel: Label {
        font.pixelSize: 12
        font.weight: Font.DemiBold
        color: root.secondaryTextColor
    }

    component DetailLabel: Label {
        font.pixelSize: 12
        color: root.secondaryTextColor
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component RevealButton: FinderToolButton {
        symbolName: "arrow.up.right.square"
        fallbackSymbolName: "arrow.up.right"
        iconSize: 15
        normalColor: root.secondaryTextColor
        Accessible.name: "在 Finder 中显示"
        ToolTip.visible: hovered && enabled
        ToolTip.delay: 450
        ToolTip.text: Accessible.name
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 11

            Rectangle {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                radius: 9
                color: root.withAlpha(root.accentColor, root.darkAppearance ? 0.24 : 0.13)

                MacSymbolIcon {
                    anchors.centerIn: parent
                    width: 19
                    height: 19
                    symbolName: "internaldrive"
                    tintColor: root.accentColor
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    text: "空间优化"
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                    color: root.primaryTextColor
                }

                DetailLabel {
                    Layout.fillWidth: true
                    text: "查看磁盘用量和常见系统目录，逐项选择要移到废纸篓的文件。"
                }
            }

            SettingsButton {
                objectName: "storageScanButton"
                text: root.scanning ? (root.incrementalScan ? "停止更新" : "停止扫描")
                                    : (root.hasScanned ? "增量更新" : "扫描文件")
                accentColor: root.accentColor
                prominent: !root.scanning
                enabled: !!root.manager && !root.cleaning
                onClicked: {
                    if (root.scanning)
                        root.manager.cancelScan()
                    else
                        root.manager.startScan()
                }
            }
        }

        Panel {
            Layout.fillWidth: true
            implicitHeight: diskContent.implicitHeight + 26

            ColumnLayout {
                id: diskContent
                anchors.fill: parent
                anchors.margins: 13
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Label {
                        Layout.fillWidth: true
                        text: root.manager && root.manager.volumeName ? root.manager.volumeName : "启动磁盘"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        color: root.primaryTextColor
                    }

                    DetailLabel {
                        text: root.totalBytes > 0 ? "总容量 " + root.formatBytes(root.totalBytes) : "容量暂不可用"
                    }

                    FinderToolButton {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 22
                        symbolName: "arrow.clockwise"
                        iconSize: 13
                        normalColor: root.secondaryTextColor
                        Accessible.name: "刷新磁盘容量"
                        ToolTip.visible: hovered && enabled
                        ToolTip.delay: 450
                        ToolTip.text: Accessible.name
                        enabled: !!root.manager && !root.cleaning
                        onClicked: root.manager.refreshDiskSpace()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 11
                    radius: 5
                    color: root.subtleColor
                    Accessible.role: Accessible.ProgressBar
                    Accessible.name: root.hasUsage
                                     ? "磁盘已用 " + Math.round(root.usedFraction * 100) + "%" : "磁盘容量暂不可用"

                    Rectangle {
                        width: parent.width * root.usedFraction
                        height: parent.height
                        radius: 5
                        color: root.usedFraction >= 0.95 ? root.warningColor : root.accentColor
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.preferredWidth: 7
                        Layout.preferredHeight: 7
                        radius: 3.5
                        color: root.usedFraction >= 0.95 ? root.warningColor : root.accentColor
                    }

                    DetailLabel {
                        Layout.fillWidth: true
                        text: "已用 " + root.formatBytes(root.usedBytes)
                    }

                    DetailLabel {
                        text: "可用 " + root.formatBytes(root.availableBytes)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10

            Panel {
                Layout.preferredWidth: root.width >= 800 ? 185 : 156
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 7
                    spacing: 4

                    SectionLabel {
                        Layout.leftMargin: 7
                        Layout.topMargin: 3
                        text: "扫描范围"
                    }

                    ListView {
                        id: categoryList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.categories
                        spacing: 2
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Basic.ItemDelegate {
                            id: categoryRow
                            required property var modelData

                            width: ListView.view.width
                            height: 35
                            leftPadding: 6
                            rightPadding: 6
                            topPadding: 3
                            bottomPadding: 3
                            spacing: 6
                            highlighted: !!root.currentCategory && root.currentCategory.id === modelData.id
                            Accessible.name: modelData.label
                            onClicked: {
                                root.activeCategoryId = modelData.id
                                resultsList.positionViewAtBeginning()
                            }

                            background: Rectangle {
                                radius: 7
                                color: categoryRow.highlighted
                                       ? root.withAlpha(root.accentColor, root.darkAppearance ? 0.24 : 0.13)
                                       : (categoryRow.hovered ? root.subtleColor : "transparent")
                                border.width: categoryRow.visualFocus ? 1 : 0
                                border.color: root.accentColor
                            }

                            contentItem: RowLayout {
                                spacing: 7

                                MacSymbolIcon {
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    symbolName: root.categorySymbol(categoryRow.modelData.id)
                                    fallbackSymbolName: "folder"
                                    tintColor: categoryRow.highlighted ? root.accentColor : root.secondaryTextColor
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Label {
                                        Layout.fillWidth: true
                                        text: categoryRow.modelData.label
                                        font.pixelSize: 12
                                        font.weight: categoryRow.highlighted ? Font.DemiBold : Font.Normal
                                        color: root.primaryTextColor
                                        elide: Text.ElideRight
                                    }

                                    DetailLabel {
                                        Layout.fillWidth: true
                                        visible: root.hasScanned
                                        text: !categoryRow.modelData.available
                                              ? (categoryRow.modelData.partial ? "扫描未完成" : "不可访问")
                                              : (categoryRow.modelData.partial ? "已读取 " : "")
                                                + root.formatBytes(categoryRow.modelData.bytes)
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }

                    DetailLabel {
                        Layout.fillWidth: true
                        Layout.leftMargin: 7
                        Layout.rightMargin: 7
                        Layout.bottomMargin: 3
                        text: "按文件大小合计"
                        font.pixelSize: 10
                    }
                }
            }

            Panel {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 1
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.margins: 9
                        spacing: 7

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Label {
                                Layout.fillWidth: true
                                text: root.currentCategory ? root.currentCategory.label : "文件"
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: root.primaryTextColor
                                elide: Text.ElideRight
                            }

                            DetailLabel {
                                id: categoryPath
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: root.currentCategory ? root.currentCategory.path : ""
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                                HoverHandler { id: categoryPathHover }
                                ToolTip.visible: categoryPathHover.hovered && categoryPath.truncated
                                ToolTip.delay: 450
                                ToolTip.text: text
                            }
                        }

                        FinderSearchField {
                            id: filterField
                            objectName: "storageFilterField"
                            Layout.preferredWidth: root.width >= 800 ? 192 : 143
                            Layout.preferredHeight: 29
                            placeholderText: "筛选名称或路径"
                            accentColor: root.accentColor
                            enabled: root.hasScanned || text.length > 0
                            onTextChanged: resultsList.positionViewAtBeginning()
                        }

                        RevealButton {
                            enabled: !!root.browser && !!root.currentCategory
                                     && root.currentCategory.path.length > 0
                            Accessible.name: "在 Finder 中显示目录"
                            onClicked: root.reveal(root.currentCategory.path)
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: root.borderColor
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 11
                        Layout.rightMargin: 11
                        Layout.preferredHeight: 26
                        visible: root.categoryNotice.length > 0 || root.visibleEntries.length > 0
                        spacing: 8

                        DetailLabel {
                            id: categoryStatus
                            Layout.fillWidth: true
                            text: root.categoryNotice
                            color: root.currentCategory && (!root.currentCategory.available || root.currentCategory.partial)
                                   && root.hasScanned ? root.warningColor : root.secondaryTextColor
                            font.pixelSize: 11
                            HoverHandler { id: categoryStatusHover }
                            ToolTip.visible: categoryStatusHover.hovered && (categoryStatus.truncated
                                             || (!!root.currentCategory && !!root.currentCategory.reason))
                            ToolTip.delay: 450
                            ToolTip.text: root.currentCategory && root.currentCategory.reason
                                          ? root.currentCategory.reason : text
                        }

                        DetailLabel {
                            visible: root.visibleEntries.length > 0
                            text: root.visibleEntries.length + " 项 · 按大小排列"
                            font.pixelSize: 11
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ListView {
                            id: resultsList
                            objectName: "storageResultsList"
                            anchors.fill: parent
                            anchors.leftMargin: 3
                            anchors.rightMargin: 3
                            anchors.bottomMargin: 3
                            visible: count > 0
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.visibleEntries
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                            delegate: Rectangle {
                                id: entryRow
                                required property var modelData
                                readonly property bool selected: !!root.checkedPaths[modelData.path]

                                width: ListView.view.width
                                height: 48
                                radius: 5
                                color: selected ? root.withAlpha(root.accentColor, root.darkAppearance ? 0.21 : 0.10)
                                       : (rowHover.hovered ? root.subtleColor : "transparent")

                                HoverHandler { id: rowHover }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 7
                                    anchors.rightMargin: 9
                                    spacing: 7

                                    CheckBox {
                                        objectName: "storageFileCheckbox"
                                        Layout.preferredWidth: 23
                                        Layout.preferredHeight: 26
                                        padding: 0
                                        visible: entryRow.modelData.canTrash
                                        enabled: !root.scanning && !root.cleaning
                                        checked: entryRow.selected
                                        Accessible.name: "选择 " + entryRow.modelData.name
                                        onToggled: root.changeSelection([entryRow.modelData.path], checked)
                                    }

                                    Item {
                                        Layout.preferredWidth: 23
                                        Layout.preferredHeight: 26
                                        visible: !entryRow.modelData.canTrash
                                        Accessible.role: Accessible.StaticText
                                        Accessible.name: entryRow.modelData.reason || "此项目仅供查看"
                                        HoverHandler { id: lockHover }
                                        ToolTip.visible: lockHover.hovered
                                        ToolTip.delay: 450
                                        ToolTip.text: Accessible.name

                                        MacSymbolIcon {
                                            anchors.centerIn: parent
                                            width: 13
                                            height: 13
                                            symbolName: "lock"
                                            tintColor: root.tertiaryTextColor
                                        }
                                    }

                                    MacSymbolIcon {
                                        Layout.preferredWidth: 17
                                        Layout.preferredHeight: 17
                                        symbolName: entryRow.modelData.isDirectory ? "folder" : "doc"
                                        tintColor: root.secondaryTextColor
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Label {
                                            Layout.fillWidth: true
                                            text: entryRow.modelData.name
                                            textFormat: Text.PlainText
                                            elide: Text.ElideMiddle
                                            font.pixelSize: 12
                                            color: root.primaryTextColor
                                        }

                                        DetailLabel {
                                            Layout.fillWidth: true
                                            text: entryRow.modelData.path
                                            font.pixelSize: 10
                                            elide: Text.ElideMiddle
                                            HoverHandler { id: entryPathHover }
                                            ToolTip.visible: entryPathHover.hovered && truncated
                                            ToolTip.delay: 450
                                            ToolTip.text: text
                                        }
                                    }

                                    ColumnLayout {
                                        spacing: 2

                                        DetailLabel {
                                            Layout.alignment: Qt.AlignRight
                                            text: root.formatBytes(entryRow.modelData.bytes)
                                            font.pixelSize: 11
                                        }

                                        DetailLabel {
                                            Layout.alignment: Qt.AlignRight
                                            visible: text.length > 0
                                            text: entryRow.modelData.modified
                                                  ? Qt.formatDate(entryRow.modelData.modified, "yyyy-MM-dd") : ""
                                            font.pixelSize: 10
                                        }
                                    }

                                    RevealButton {
                                        Layout.preferredWidth: 25
                                        enabled: !!root.browser
                                        onClicked: root.reveal(entryRow.modelData.path)
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 24, 265)
                            visible: !resultsList.visible
                            spacing: 7

                            Basic.BusyIndicator {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 29
                                Layout.preferredHeight: 29
                                visible: root.scanning
                                running: visible
                            }

                            MacSymbolIcon {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 22
                                Layout.preferredHeight: 22
                                visible: !root.scanning
                                symbolName: root.query.length > 0 ? "magnifyingglass" : "folder"
                                tintColor: root.tertiaryTextColor
                            }

                            Label {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.scanning ? (root.incrementalScan ? "正在增量更新…" : "正在扫描…")
                                      : (!root.hasScanned ? "扫描后查看文件"
                                      : (root.currentCategory && !root.currentCategory.available
                                          ? (root.currentCategory.partial ? "此范围未完成扫描" : "无法读取此目录")
                                      : (root.query.length > 0 ? "没有符合筛选条件的文件" : "此处没有可列出的文件")))
                                wrapMode: Text.Wrap
                                font.pixelSize: 13
                                color: root.secondaryTextColor
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 7

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    Layout.fillWidth: true
                    text: root.selectedEntries.length > 0
                          ? "已选 " + root.selectedEntries.length + " 项 · " + root.formatBytes(root.selectedBytes)
                          : "未选择文件"
                    elide: Text.ElideRight
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: root.primaryTextColor
                }

                DetailLabel {
                    id: statusLabel
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.statusMessage
                    color: {
                        if (root.scanning || root.cleaning)
                            return root.secondaryTextColor
                        if (root.failures.length > 0 || (root.manager && root.manager.errorMessage))
                            return root.warningColor
                        return root.cleanupResult.movedCount > 0 ? root.successColor : root.secondaryTextColor
                    }
                    font.pixelSize: 11
                    HoverHandler { id: statusHover }
                    ToolTip.visible: statusHover.hovered && statusLabel.truncated
                    ToolTip.delay: 450
                    ToolTip.text: text
                }
            }

            SettingsButton {
                visible: !root.cleaning && root.failures.length > 0
                text: "失败详情"
                accentColor: root.accentColor
                onClicked: failureDialog.open()
            }

            SettingsButton {
                objectName: "storageSelectAllButton"
                text: root.allVisibleSelected ? "取消列表全选" : "全选此列表"
                accentColor: root.accentColor
                enabled: root.canSelectAllVisible
                ToolTip.visible: hovered && enabled
                ToolTip.delay: 450
                ToolTip.text: root.allVisibleSelected ? "取消选择当前筛选结果中的文件"
                              : "选择当前筛选结果中的所有可清理文件"
                onClicked: {
                    if (root.allVisibleSelected)
                        root.changeSelection(root.selectableVisiblePaths, false)
                    else
                        root.selectAllVisible()
                }
            }

            SettingsButton {
                text: "清除选择"
                accentColor: root.accentColor
                enabled: root.selectedEntries.length > 0 && !root.cleaning
                onClicked: root.checkedPaths = ({})
            }

            SettingsButton {
                objectName: "storageReviewButton"
                text: root.cleaning ? "正在移动…" : "移到废纸篓…"
                accentColor: root.accentColor
                prominent: root.selectedEntries.length > 0
                enabled: root.selectedEntries.length > 0 && !root.scanning && !root.cleaning
                onClicked: root.reviewSelection()
            }
        }
    }

    FinderDialog {
        id: reviewDialog
        objectName: "storageReviewDialog"
        property var entries: []
        readonly property real totalBytes: entries.reduce((total, entry) => total + entry.bytes, 0)
        preferredWidth: 530
        title: "将选中文件移到废纸篓？"
        symbolName: "trash"
        accentColor: root.accentColor
        primaryText: "移到废纸篓"
        primaryButtonObjectName: "storageTrashButton"
        primaryEnabled: entries.length > 0 && !root.scanning && !root.cleaning
        destructive: true

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                Layout.fillWidth: true
                text: "共 " + reviewDialog.entries.length + " 项，文件大小合计 " + root.formatBytes(reviewDialog.totalBytes)
                      + "。清倒废纸篓后，可用空间通常才会增加。"
                wrapMode: Text.Wrap
                font.pixelSize: 13
                color: root.secondaryTextColor
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.min(reviewList.contentHeight, 220) + 12
                radius: 9
                color: root.subtleColor
                border.color: root.borderColor

                ListView {
                    id: reviewList

                    anchors.fill: parent
                    anchors.margins: 6
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: reviewDialog.entries
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    delegate: Item {
                        id: reviewRow
                        required property var modelData
                        width: ListView.view.width
                        height: 42

                        ColumnLayout {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 6
                            anchors.rightMargin: 12
                            spacing: 2

                            Label {
                                Layout.fillWidth: true
                                text: reviewRow.modelData.name
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: root.primaryTextColor
                            }

                            DetailLabel {
                                id: reviewPath
                                Layout.fillWidth: true
                                text: reviewRow.modelData.path
                                elide: Text.ElideMiddle
                                font.pixelSize: 11
                                HoverHandler { id: reviewPathHover }
                                ToolTip.visible: reviewPathHover.hovered && reviewPath.truncated
                                ToolTip.delay: 450
                                ToolTip.text: text
                            }
                        }
                    }
                }
            }
        }

        onAccepted: root.manager.moveToTrash(entries.map(entry => entry.path))
    }

    FinderDialog {
        id: failureDialog
        preferredWidth: 530
        height: parent ? Math.min(350, parent.height - 40) : 350
        title: "未能移到废纸篓的文件"
        symbolName: "exclamationmark.triangle"
        symbolColor: dangerColor
        accentColor: root.accentColor
        primaryText: "关闭"
        cancelText: ""

        contentItem: ListView {
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.failures
            spacing: 7
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: ColumnLayout {
                id: failureRow
                required property var modelData
                width: ListView.view.width - 12
                spacing: 2

                DetailLabel {
                    Layout.fillWidth: true
                    text: failureRow.modelData.path
                    color: root.primaryTextColor
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideNone
                }

                DetailLabel {
                    Layout.fillWidth: true
                    text: failureRow.modelData.message
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
        }
    }
}

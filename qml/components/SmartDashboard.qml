pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts

Item {
    id: root

    property var indexManager: null
    property var browser: null
    property color accentColor: "#0A84FF"
    property color successColor: "#248A3D"
    property color warningColor: "#9A6700"
    property color dangerColor: "#D70015"
    property color insightColor: darkAppearance ? "#AB95F5" : "#7657D6"
    property color primaryTextColor: "#202124"
    property color secondaryTextColor: "#6E7078"
    property color tertiaryTextColor: "#9EA1A9"
    property color surfaceColor: "#FFFFFF"
    property color subtleColor: "#F4F5F7"
    property color borderColor: "#DEE0E6"
    property bool darkAppearance: false
    property bool detailsExpanded: false

    signal searchRequested(string query)
    signal navigateRequested(string key)
    signal scanRequested(string path)
    signal fullScanRequested()
    signal stopRequested()
    signal refreshRequested()
    signal operationError(string message)

    readonly property bool hasIndex: indexedCount > 0
    readonly property bool indexing: !!indexManager && indexManager.indexing
    readonly property bool scanning: !!indexManager && (indexManager.scanning || indexing)
    readonly property int indexedCount: indexManager ? indexManager.indexedFileCount : 0
    readonly property int textReadyCount: indexManager ? indexManager.extractedTextFileCount : 0
    readonly property int knownFileCount: indexManager
                                          ? Math.max(indexManager.scannedFileCount, indexedCount) : 0
    readonly property real textCoverage: hasIndex ? Math.min(1, textReadyCount / indexedCount) : 0
    readonly property string scanScope: scanning && indexManager.currentRootPath.length > 0
                                        ? indexManager.currentRootPath
                                        : (browser ? browser.currentPath : "")
    readonly property string indexError: indexManager ? indexManager.lastErrorMessage : ""
    readonly property var recentFiles: indexManager ? indexManager.recentFiles.slice(0, 5) : []

    implicitHeight: dashboardColumn.implicitHeight

    function withAlpha(colorValue, alpha) {
        return Qt.rgba(colorValue.r, colorValue.g, colorValue.b, alpha)
    }

    function submitSearch(query) {
        const value = query.trim()
        if (value.length > 0)
            root.searchRequested(value)
    }

    function openRecentFile(path) {
        if (root.browser && !root.browser.activatePath(path))
            root.operationError(root.browser.lastErrorMessage)
    }

    function insightCards() {
        if (!root.hasIndex)
            return []

        const manager = root.indexManager
        const issueCategoryCount = (manager.duplicateFileCount > 0 ? 1 : 0)
                                   + (manager.messyFileCount > 0 ? 1 : 0)
                                   + (manager.largeFileCount > 0 ? 1 : 0)
        return [
            {
                key: "cleanup",
                title: "整理建议",
                value: issueCategoryCount + " 类线索",
                detail: manager.potentialCleanupBytes > 0
                        ? "重复内容可释放约 " + manager.formatBytes(manager.potentialCleanupBytes)
                        : (issueCategoryCount > 0 ? "查看可整理的文件" : "当前没有整理建议"),
                symbol: "wand.and.stars",
                color: root.warningColor
            },
            {
                key: "recent",
                title: "最近 7 天",
                value: manager.recentFileCount + " 个文件",
                detail: "查看最近修改的文件",
                symbol: "clock",
                color: root.accentColor
            },
            {
                key: "coverage",
                title: "正文可搜索",
                value: root.textReadyCount + " 个文件",
                detail: "已分析 " + root.indexedCount + " 个文件",
                symbol: "doc.text",
                color: root.insightColor
            }
        ]
    }

    function activateInsight(key) {
        if (key === "cleanup")
            root.navigateRequested("overviewFiles")
        else if (key === "recent")
            root.submitSearch("最近 7 天修改的文件")
        else if (key === "coverage")
            root.navigateRequested("semanticSearch")
    }

    component Panel: Rectangle {
        Layout.fillWidth: true
        radius: 12
        color: root.surfaceColor
        border.color: root.borderColor
    }

    component QuietButton: Basic.Button {
        id: control

        flat: true
        hoverEnabled: true
        leftPadding: 9
        rightPadding: 9
        implicitHeight: 28

        contentItem: Label {
            text: control.text
            font.pixelSize: 12
            font.weight: Font.Medium
            color: root.secondaryTextColor
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }

        background: Rectangle {
            radius: 6
            color: control.hovered || control.down ? root.subtleColor : "transparent"
            border.width: control.visualFocus ? 1 : 0
            border.color: root.accentColor
        }
    }

    ColumnLayout {
        id: dashboardColumn
        width: parent.width
        spacing: 14

        Panel {
            implicitHeight: heroContent.implicitHeight + 32

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.tint(root.surfaceColor,
                                   root.withAlpha(root.accentColor, root.darkAppearance ? 0.12 : 0.055))
                }
                GradientStop {
                    position: 1
                    color: root.surfaceColor
                }
            }

            ColumnLayout {
                id: heroContent
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 9
                        color: root.withAlpha(root.accentColor, root.darkAppearance ? 0.22 : 0.12)

                        MacSymbolIcon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            symbolName: "sparkles"
                            tintColor: root.accentColor
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Label {
                            Layout.fillWidth: true
                            text: "智能概览"
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: "搜索文件名、路径和可读正文。索引仅存于本机。"
                            wrapMode: Text.Wrap
                            font.pixelSize: 12
                            color: root.secondaryTextColor
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: 8
                    color: root.surfaceColor
                    border.color: smartQueryField.activeFocus ? root.accentColor : root.borderColor

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 11
                        anchors.rightMargin: 6
                        spacing: 5

                        MacSymbolIcon {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            symbolName: "magnifyingglass"
                            tintColor: root.accentColor
                        }

                        Basic.TextField {
                            id: smartQueryField
                            Layout.fillWidth: true
                            placeholderText: "试试「上周改过的报价单」"
                            font.pixelSize: 14
                            background: Item {}
                            color: root.primaryTextColor
                            placeholderTextColor: root.secondaryTextColor
                            selectByMouse: true
                            Accessible.name: "搜索文件名、路径和正文"
                            onAccepted: root.submitSearch(text)
                        }

                        FinderToolButton {
                            visible: smartQueryField.text.length > 0
                            symbolName: "xmark.circle.fill"
                            iconSize: 14
                            Accessible.name: "清除搜索词"
                            ToolTip.visible: hovered
                            ToolTip.text: Accessible.name
                            onClicked: {
                                smartQueryField.clear()
                                smartQueryField.forceActiveFocus()
                            }
                        }

                        SettingsButton {
                            text: "搜索"
                            prominent: enabled
                            accentColor: root.accentColor
                            enabled: smartQueryField.text.trim().length > 0
                            onClicked: root.submitSearch(smartQueryField.text)
                        }
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: ["最近 7 天修改的文件", "合同 报价", "会议纪要", "final 副本"]

                        delegate: QuietButton {
                            id: quickQuery
                            required property string modelData

                            text: modelData
                            background: Rectangle {
                                radius: 6
                                color: quickQuery.hovered || quickQuery.down
                                       ? root.withAlpha(root.accentColor, 0.12) : root.surfaceColor
                                border.color: quickQuery.visualFocus ? root.accentColor : root.borderColor
                            }
                            onClicked: root.submitSearch(modelData)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    implicitHeight: 1
                    color: root.borderColor
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    MacSymbolIcon {
                        Layout.preferredWidth: 15
                        Layout.preferredHeight: 15
                        symbolName: "folder"
                        tintColor: root.secondaryTextColor
                    }

                    Label {
                        Layout.fillWidth: true
                        text: (root.scanning ? "分析范围 · " : "当前文件夹 · ") + root.scanScope
                        textFormat: Text.PlainText
                        elide: Text.ElideMiddle
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                        HoverHandler { id: scanScopeHover }
                        ToolTip.visible: scanScopeHover.hovered && root.scanScope.length > 0
                        ToolTip.delay: 500
                        ToolTip.text: root.scanScope
                    }

                    SettingsButton {
                        visible: !root.scanning
                        enabled: !!root.indexManager && root.scanScope.length > 0
                        text: "分析当前文件夹"
                        prominent: !root.hasIndex
                        accentColor: root.accentColor
                        onClicked: root.scanRequested(root.scanScope)
                    }

                    FinderToolButton {
                        id: scanMenuButton
                        visible: !root.scanning
                        enabled: !!root.indexManager
                        symbolName: "ellipsis"
                        activeColor: root.primaryTextColor
                        Accessible.name: "更多分析范围"
                        ToolTip.visible: hovered
                        ToolTip.text: Accessible.name
                        onClicked: scanActionsMenu.popup(scanMenuButton, 0, scanMenuButton.height + 4)
                    }

                    SettingsButton {
                        visible: root.scanning
                        text: "停止分析"
                        accentColor: root.accentColor
                        onClicked: root.stopRequested()
                    }
                }

                ColumnLayout {
                    visible: root.scanning
                    Layout.fillWidth: true
                    spacing: 5

                    Label {
                        Layout.fillWidth: true
                        text: {
                            if (root.indexing) {
                                return "读取正文 · "
                                       + root.indexManager.processedFileCount + " / "
                                       + root.indexManager.queuedFileCount + " 个文件"
                            }
                            return root.scanning
                                   ? "扫描文件夹 · 已发现 " + root.indexManager.scannedFileCount + " 个文件"
                                   : ""
                        }
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }

                    ProgressBar {
                        Layout.fillWidth: true
                        from: 0
                        to: root.indexing ? Math.max(1, root.indexManager.queuedFileCount) : 1
                        value: root.indexing ? root.indexManager.processedFileCount : 0
                        indeterminate: root.scanning && !root.indexing
                        Accessible.name: "分析进度"
                    }
                }

                Label {
                    visible: root.indexError.length > 0
                    Layout.fillWidth: true
                    text: root.indexError
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAnywhere
                    font.pixelSize: 12
                    color: root.warningColor
                }
            }
        }

        Panel {
            visible: !root.hasIndex
            implicitHeight: indexEmptyRow.implicitHeight + 28

            RowLayout {
                id: indexEmptyRow
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                MacSymbolIcon {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    symbolName: root.knownFileCount > 0 ? "list.bullet.rectangle" : "doc.text.magnifyingglass"
                    tintColor: root.accentColor
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        Layout.fillWidth: true
                        text: root.knownFileCount > 0 ? "已发现 " + root.knownFileCount + " 个文件" : "等待分析"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        color: root.primaryTextColor
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.scanning
                              ? "完成分析后，这里会显示最近修改的文件和整理建议。"
                              : "分析一个文件夹后，就可以搜索正文并查看整理建议。"
                        wrapMode: Text.Wrap
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }
                }
            }
        }

        GridLayout {
            visible: root.hasIndex
            Layout.fillWidth: true
            columns: width >= 570 ? 3 : 1
            uniformCellWidths: true
            rowSpacing: 8
            columnSpacing: 10

            Repeater {
                model: root.insightCards()

                delegate: Basic.Button {
                    id: insightCard
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    padding: 12
                    hoverEnabled: true
                    Accessible.name: modelData.title + "，" + modelData.value
                    Accessible.description: modelData.detail

                    contentItem: ColumnLayout {
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            MacSymbolIcon {
                                Layout.preferredWidth: 15
                                Layout.preferredHeight: 15
                                symbolName: insightCard.modelData.symbol
                                tintColor: insightCard.modelData.color
                            }

                            Label {
                                Layout.fillWidth: true
                                text: insightCard.modelData.title
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: root.secondaryTextColor
                            }

                            MacSymbolIcon {
                                Layout.preferredWidth: 12
                                Layout.preferredHeight: 12
                                symbolName: "chevron.right"
                                tintColor: root.tertiaryTextColor
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            text: insightCard.modelData.value
                            font.pixelSize: 19
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                            elide: Text.ElideRight
                        }

                        Label {
                            Layout.fillWidth: true
                            text: insightCard.modelData.detail
                            elide: Text.ElideRight
                            font.pixelSize: 11
                            color: root.secondaryTextColor
                        }
                    }

                    background: Rectangle {
                        radius: 10
                        color: insightCard.hovered || insightCard.down
                               ? Qt.tint(root.surfaceColor, root.withAlpha(insightCard.modelData.color, 0.09))
                               : root.surfaceColor
                        border.color: insightCard.visualFocus ? root.accentColor : root.borderColor
                    }

                    onClicked: root.activateInsight(modelData.key)
                }
            }
        }

        Panel {
            visible: root.hasIndex
            implicitHeight: recentColumn.implicitHeight + 24

            ColumnLayout {
                id: recentColumn
                anchors.fill: parent
                anchors.margins: 12
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 3

                    Label {
                        Layout.fillWidth: true
                        text: "最近修改"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: root.primaryTextColor
                    }

                    QuietButton {
                        text: "查看最近 7 天"
                        onClicked: root.submitSearch("最近 7 天修改的文件")
                    }
                }

                Repeater {
                    model: root.recentFiles

                    delegate: Basic.Button {
                        id: recentFileRow
                        required property var modelData

                        Layout.fillWidth: true
                        leftPadding: 8
                        rightPadding: 8
                        topPadding: 5
                        bottomPadding: 5
                        hoverEnabled: true
                        Accessible.name: "打开 " + modelData.name
                        Accessible.description: modelData.directoryPath
                        ToolTip.visible: hovered
                        ToolTip.delay: 550
                        ToolTip.text: modelData.path

                        contentItem: RowLayout {
                            spacing: 9

                            MacSymbolIcon {
                                Layout.preferredWidth: 15
                                Layout.preferredHeight: 15
                                symbolName: "doc"
                                tintColor: root.accentColor
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Label {
                                    Layout.fillWidth: true
                                    text: recentFileRow.modelData.name
                                    textFormat: Text.PlainText
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 12
                                    color: root.primaryTextColor
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: recentFileRow.modelData.directoryPath
                                    textFormat: Text.PlainText
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 11
                                    color: root.secondaryTextColor
                                }
                            }

                            Label {
                                text: recentFileRow.modelData.sizeText
                                font.pixelSize: 11
                                color: root.secondaryTextColor
                            }

                            MacSymbolIcon {
                                Layout.preferredWidth: 12
                                Layout.preferredHeight: 12
                                symbolName: "arrow.up.right"
                                tintColor: root.tertiaryTextColor
                            }
                        }

                        background: Rectangle {
                            radius: 6
                            color: recentFileRow.hovered || recentFileRow.down ? root.subtleColor : "transparent"
                            border.width: recentFileRow.visualFocus ? 1 : 0
                            border.color: root.accentColor
                        }

                        onClicked: root.openRecentFile(modelData.path)
                    }
                }

                Label {
                    visible: root.recentFiles.length === 0
                    Layout.fillWidth: true
                    Layout.margins: 8
                    text: "暂无最近修改的文件"
                    font.pixelSize: 12
                    color: root.secondaryTextColor
                }
            }
        }

        Panel {
            implicitHeight: detailsColumn.implicitHeight + 12

            ColumnLayout {
                id: detailsColumn
                anchors.fill: parent
                anchors.margins: 6
                spacing: 6

                Basic.Button {
                    id: detailsButton
                    Layout.fillWidth: true
                    implicitHeight: 32
                    leftPadding: 8
                    rightPadding: 8
                    hoverEnabled: true
                    Accessible.name: root.detailsExpanded ? "收起分析详情" : "展开分析详情"

                    contentItem: RowLayout {
                        spacing: 8

                        MacSymbolIcon {
                            Layout.preferredWidth: 15
                            Layout.preferredHeight: 15
                            symbolName: "info.circle"
                            tintColor: root.secondaryTextColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: "分析详情"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: root.primaryTextColor
                        }

                        MacSymbolIcon {
                            Layout.preferredWidth: 12
                            Layout.preferredHeight: 12
                            symbolName: root.detailsExpanded ? "chevron.up" : "chevron.down"
                            tintColor: root.secondaryTextColor
                        }
                    }

                    background: Rectangle {
                        radius: 6
                        color: detailsButton.hovered || detailsButton.down ? root.subtleColor : "transparent"
                        border.width: detailsButton.visualFocus ? 1 : 0
                        border.color: root.accentColor
                    }

                    onClicked: root.detailsExpanded = !root.detailsExpanded
                }

                ColumnLayout {
                    visible: root.detailsExpanded
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    Layout.bottomMargin: 6
                    spacing: 7

                    Label {
                        Layout.fillWidth: true
                        text: root.indexManager ? root.indexManager.statusText : "尚未开始分析"
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }

                    Label {
                        Layout.fillWidth: true
                        visible: !!root.indexManager && root.indexManager.currentRootPath.length > 0
                        text: visible ? "分析范围 · " + root.indexManager.currentRootPath : ""
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.indexManager
                              ? root.knownFileCount + " 个文件已登记 · "
                                + root.indexManager.scannedDirectoryCount + " 个已扫描文件夹 · 跳过 "
                                + root.indexManager.skippedDirectoryCount + " 个位置"
                              : ""
                        wrapMode: Text.Wrap
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }

                    Label {
                        visible: root.hasIndex
                        Layout.fillWidth: true
                        text: root.textReadyCount + " / " + root.indexedCount + " 个已分析文件可搜索正文"
                        wrapMode: Text.Wrap
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }

                    ProgressBar {
                        visible: root.hasIndex
                        Layout.fillWidth: true
                        value: root.textCoverage
                        Accessible.name: "可搜索正文的文件比例"
                    }

                    QuietButton {
                        Layout.alignment: Qt.AlignRight
                        text: "刷新结果"
                        onClicked: root.refreshRequested()
                    }
                }
            }
        }
    }

    Menu {
        id: scanActionsMenu

        MenuItem {
            text: "分析个人目录…"
            onTriggered: {
                scanConfirmation.actionKey = "personal"
                scanConfirmation.title = "分析个人目录？"
                scanConfirmation.description =
                        "将读取个人目录中的文件名和受支持的正文，并跳过系统资料库、缓存和常见构建目录。"
                scanConfirmation.open()
            }
        }

        MenuItem {
            text: "仅建立全盘清单…"
            onTriggered: {
                scanConfirmation.actionKey = "full"
                scanConfirmation.title = "建立全盘文件清单？"
                scanConfirmation.description =
                        "将扫描全盘的文件名和位置。大型磁盘可能需要较长时间，停止后仍会保留已完成的清单。"
                scanConfirmation.open()
            }
        }
    }

    Dialog {
        id: scanConfirmation

        property string actionKey: ""
        property string description: ""

        parent: Overlay.overlay
        modal: true
        width: Math.min(430, parent ? parent.width - 32 : 430)
        anchors.centerIn: parent
        standardButtons: Dialog.Ok | Dialog.Cancel
        closePolicy: Popup.CloseOnEscape

        contentItem: Label {
            text: scanConfirmation.description
            wrapMode: Text.Wrap
            font.pixelSize: 13
            color: root.secondaryTextColor
        }

        onAccepted: {
            if (actionKey === "full")
                root.fullScanRequested()
            else if (actionKey === "personal" && root.indexManager)
                root.scanRequested(root.indexManager.homeDirectory)
        }
    }
}

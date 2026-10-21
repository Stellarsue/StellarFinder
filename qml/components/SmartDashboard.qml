pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property var indexManager: null
    property var browser: null
    property color accentColor: "#0A84FF"
    property color successColor: "#248A3D"
    property color warningColor: "#9A6700"
    property color dangerColor: "#D70015"
    property color insightColor: "#7657D6"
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

    readonly property bool hasIndex: indexManager && indexManager.indexedFileCount > 0
    readonly property bool scanning: indexManager && (indexManager.scanning || indexManager.indexing)
    readonly property int indexedCount: indexManager ? indexManager.indexedFileCount : 0
    readonly property int textReadyCount: indexManager ? indexManager.extractedTextFileCount : 0
    readonly property int knownFileCount: indexManager
                                                   ? Math.max(indexManager.scannedFileCount,
                                                              indexManager.indexedFileCount)
                                                   : 0
    readonly property real textCoverage: indexedCount > 0
                                         ? Math.min(1, textReadyCount / indexedCount)
                                         : 0

    implicitHeight: dashboardColumn.implicitHeight

    function withAlpha(colorValue, alpha) {
        return Qt.rgba(colorValue.r, colorValue.g, colorValue.b, alpha)
    }

    function submitSearch(query) {
        const value = (query || "").trim()
        if (value.length === 0)
            return
        root.searchRequested(value)
    }

    function heroTitle() {
        if (root.indexManager && root.indexManager.indexing)
            return "正在读取可搜索内容"
        if (root.scanning)
            return "正在让文件变得可搜索"
        if (root.hasIndex)
            return "你的文件，已经会回答问题"
        return "让文件自己告诉你重点"
    }

    function heroSubtitle() {
        if (root.indexManager && root.indexManager.indexing)
            return "已处理 " + root.indexManager.processedFileCount + " / "
                   + root.indexManager.queuedFileCount + " 个文件；已读取 "
                   + root.indexManager.currentRunExtractedTextCount + " 份文本。"
        if (root.scanning)
            return "已发现 " + root.indexManager.scannedFileCount
                   + " 个文件；已完成的结果现在就能使用。"
        if (root.hasIndex)
            return "已覆盖 " + root.indexedCount + " 个文件，其中 "
                   + root.textReadyCount + " 个可以搜索正文。"
        return "选择一个范围后，StellarFinder 会在本机理解文件名、路径与可读正文，不上传内容。"
    }

    function insightCards() {
        if (!root.indexManager)
            return []

        if (!root.hasIndex) {
            return [
                {
                    key: "scan",
                    symbol: "sparkles",
                    eyebrow: "开始使用",
                    value: "分析当前文件夹",
                    detail: "建立可搜索清单、读取文本并发现重复文件。",
                    color: root.accentColor
                },
                {
                    key: "privacy",
                    symbol: "lock.shield",
                    eyebrow: "隐私保护",
                    value: "仅在本机处理",
                    detail: "文件内容和索引不会上传到服务器。",
                    color: root.successColor
                },
                {
                    key: "coverage",
                    symbol: "scope",
                    eyebrow: "已有清单",
                    value: root.knownFileCount > 0 ? (root.knownFileCount + " 个文件") : "等待选择范围",
                    detail: root.knownFileCount > 0
                            ? "已有名称清单；分析当前文件夹后可搜索正文。"
                            : "从正在浏览的文件夹开始最轻量。",
                    color: root.insightColor
                }
            ]
        }

        const issueCategoryCount = (root.indexManager.duplicateFileCount > 0 ? 1 : 0)
                                   + (root.indexManager.messyFileCount > 0 ? 1 : 0)
                                   + (root.indexManager.largeFileCount > 0 ? 1 : 0)
        return [
            {
                key: "cleanup",
                symbol: "wand.and.stars",
                eyebrow: "整理建议",
                value: issueCategoryCount > 0
                       ? (issueCategoryCount + " 类整理线索") : "状态很整洁",
                detail: root.indexManager.potentialCleanupBytes > 0
                        ? ("重复内容预计可释放 "
                           + root.indexManager.formatBytes(root.indexManager.potentialCleanupBytes))
                        : "暂未发现明显的重复或混乱文件。",
                color: root.warningColor
            },
            {
                key: "recent",
                symbol: "clock.arrow.circlepath",
                eyebrow: "最近 7 天",
                value: root.indexManager.recentFileCount + " 个文件有更新",
                detail: "快速回到最近处理过的资料和项目。",
                color: root.accentColor
            },
            {
                key: "coverage",
                symbol: "chart.bar.fill",
                eyebrow: "分析覆盖",
                value: root.indexManager.intelligenceScore + "%",
                detail: root.textReadyCount + " 个正文可搜 · "
                        + root.indexManager.duplicateGroupCount + " 组重复内容",
                color: root.insightColor
            }
        ]
    }

    function activateInsight(key) {
        if (key === "scan") {
            if (root.browser)
                root.scanRequested(root.browser.currentPath)
            return
        }
        if (key === "cleanup") {
            root.navigateRequested("overviewFiles")
            return
        }
        if (key === "recent") {
            root.submitSearch("最近 7 天修改的文件")
            return
        }
        if (key === "coverage") {
            root.navigateRequested(root.hasIndex ? "semanticSearch" : "overviewFiles")
        }
    }

    ColumnLayout {
        id: dashboardColumn
        width: parent.width
        spacing: 18

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: heroContent.implicitHeight + 44
            radius: 18
            border.color: root.withAlpha(root.accentColor, root.darkAppearance ? 0.34 : 0.18)

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: root.withAlpha(root.accentColor, root.darkAppearance ? 0.24 : 0.105)
                }
                GradientStop {
                    position: 0.62
                    color: root.withAlpha(root.insightColor, root.darkAppearance ? 0.18 : 0.07)
                }
                GradientStop {
                    position: 1
                    color: root.withAlpha(root.surfaceColor, root.darkAppearance ? 0.94 : 0.98)
                }
            }

            ColumnLayout {
                id: heroContent
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        radius: 11
                        color: root.withAlpha(root.accentColor, root.darkAppearance ? 0.30 : 0.14)

                        MacSymbolIcon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            pointSize: 18
                            symbolName: "sparkles"
                            tintColor: root.accentColor
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Label {
                            text: root.heroTitle()
                            font.pixelSize: 25
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: root.heroSubtitle()
                            wrapMode: Text.Wrap
                            font.pixelSize: 13
                            color: root.secondaryTextColor
                        }
                    }

                    Rectangle {
                        radius: 10
                        color: root.withAlpha(root.successColor, root.darkAppearance ? 0.20 : 0.10)
                        border.color: root.withAlpha(root.successColor, 0.24)
                        Layout.preferredHeight: 30
                        Layout.preferredWidth: privacyLabel.implicitWidth + 30

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            MacSymbolIcon {
                                width: 13
                                height: 13
                                pointSize: 13
                                symbolName: "lock.fill"
                                tintColor: root.successColor
                            }

                            Label {
                                id: privacyLabel
                                text: "仅在本机处理"
                                font.pixelSize: 11
                                color: root.successColor
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 58
                    radius: 15
                    color: root.surfaceColor
                    border.color: smartQueryField.activeFocus
                                  ? root.withAlpha(root.accentColor, 0.72)
                                  : root.withAlpha(root.accentColor, 0.24)
                    border.width: smartQueryField.activeFocus ? 2 : 1

                    Behavior on border.color {
                        ColorAnimation { duration: 160 }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 9
                        spacing: 10

                        MacSymbolIcon {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            pointSize: 20
                            symbolName: "sparkle.magnifyingglass"
                            fallbackSymbolName: "magnifyingglass"
                            tintColor: root.accentColor
                        }

                        TextField {
                            id: smartQueryField
                            Layout.fillWidth: true
                            placeholderText: "描述你记得的信息，例如：上周改过的报价单"
                            font.pixelSize: 15
                            background: Item {}
                            color: root.primaryTextColor
                            placeholderTextColor: root.tertiaryTextColor
                            onAccepted: root.submitSearch(text)
                        }

                        Button {
                            text: "搜索"
                            enabled: smartQueryField.text.trim().length > 0 && root.hasIndex
                            highlighted: true
                            onClicked: root.submitSearch(smartQueryField.text)
                        }
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: ["最近 7 天修改的文件", "合同 报价", "会议纪要", "final 副本"]

                        delegate: Rectangle {
                            id: quickQueryChip
                            required property string modelData

                            width: quickQueryLabel.implicitWidth + 22
                            height: 30
                            radius: 10
                            color: quickQueryMouse.containsMouse
                                   ? root.withAlpha(root.accentColor, 0.12)
                                   : root.withAlpha(root.surfaceColor, root.darkAppearance ? 0.72 : 0.82)
                            border.color: quickQueryMouse.containsMouse
                                          ? root.withAlpha(root.accentColor, 0.34)
                                          : root.borderColor

                            Label {
                                id: quickQueryLabel
                                anchors.centerIn: parent
                                text: quickQueryChip.modelData
                                font.pixelSize: 12
                                color: root.secondaryTextColor
                            }

                            MouseArea {
                                id: quickQueryMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: root.hasIndex
                                onClicked: {
                                    smartQueryField.text = quickQueryChip.modelData
                                    root.submitSearch(quickQueryChip.modelData)
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Button {
                        visible: !root.scanning
                        text: root.hasIndex ? "重新分析当前文件夹" : "分析当前文件夹"
                        highlighted: !root.hasIndex
                        onClicked: {
                            if (root.browser)
                                root.scanRequested(root.browser.currentPath)
                        }
                    }

                    Button {
                        visible: !root.scanning
                        text: "分析个人目录"
                        onClicked: {
                            scanConfirmation.actionKey = "personal"
                            scanConfirmation.title = "分析个人目录？"
                            scanConfirmation.description =
                                    "将读取个人目录中的文件名和受支持的文本内容；系统资料库、缓存和常见构建目录会跳过。"
                            scanConfirmation.open()
                        }
                    }

                    Button {
                        visible: root.scanning
                        text: "停止分析"
                        onClicked: root.stopRequested()
                    }

                    BusyIndicator {
                        visible: root.scanning
                        running: visible
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                    }

                    Label {
                        visible: root.scanning
                        Layout.fillWidth: true
                        text: root.indexManager ? root.indexManager.statusText : ""
                        elide: Text.ElideMiddle
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }

                    Item { Layout.fillWidth: !root.scanning }

                    Button {
                        visible: !root.scanning
                        text: "仅建立全盘清单"
                        flat: true
                        onClicked: {
                            scanConfirmation.actionKey = "full"
                            scanConfirmation.title = "建立全盘文件清单？"
                            scanConfirmation.description =
                                    "这不会读取正文，但大型磁盘可能需要很长时间。你可以随时停止，已有结果会保留。"
                            scanConfirmation.open()
                        }
                        ToolTip.visible: hovered
                        ToolTip.text: "只记录文件名和位置，不读取正文。大型磁盘可能需要较长时间。"
                    }
                }
            }
        }

        Label {
            text: root.hasIndex ? "今天值得关注" : "从这里开始"
            font.pixelSize: 17
            font.weight: Font.DemiBold
            color: root.primaryTextColor
        }

        GridLayout {
            Layout.fillWidth: true
            columns: width > 820 ? 3 : 1
            rowSpacing: 12
            columnSpacing: 12

            Repeater {
                model: root.insightCards()

                delegate: Rectangle {
                    id: insightCard
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: 142
                    radius: 13
                    color: insightMouse.containsMouse
                           ? root.withAlpha(insightCard.modelData.color,
                                            root.darkAppearance ? 0.18 : 0.065)
                           : root.surfaceColor
                    border.color: insightMouse.containsMouse
                                  ? root.withAlpha(insightCard.modelData.color, 0.38)
                                  : root.borderColor

                    Behavior on color { ColorAnimation { duration: 160 } }
                    Behavior on border.color { ColorAnimation { duration: 160 } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true

                            MacSymbolIcon {
                                Layout.preferredWidth: 17
                                Layout.preferredHeight: 17
                                pointSize: 17
                                symbolName: insightCard.modelData.symbol
                                tintColor: insightCard.modelData.color
                            }

                            Label {
                                Layout.fillWidth: true
                                text: insightCard.modelData.eyebrow
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: insightCard.modelData.color
                            }

                            MacSymbolIcon {
                                Layout.preferredWidth: 12
                                Layout.preferredHeight: 12
                                pointSize: 12
                                symbolName: "chevron.right"
                                tintColor: root.tertiaryTextColor
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            text: insightCard.modelData.value
                            font.pixelSize: 21
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                            elide: Text.ElideRight
                        }

                        Label {
                            Layout.fillWidth: true
                            text: insightCard.modelData.detail
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            font.pixelSize: 12
                            color: root.secondaryTextColor
                        }
                    }

                    MouseArea {
                        id: insightMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activateInsight(insightCard.modelData.key)
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: width > 760 ? 2 : 1
            columnSpacing: 12
            rowSpacing: 12

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(260, recentColumn.implicitHeight + 32)
                radius: 13
                color: root.surfaceColor
                border.color: root.borderColor

                ColumnLayout {
                    id: recentColumn
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true

                        Label {
                            Layout.fillWidth: true
                            text: "最近文件"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                        }

                        Button {
                            text: "查看最近 7 天"
                            flat: true
                            visible: root.hasIndex
                            onClicked: root.submitSearch("最近 7 天修改的文件")
                        }
                    }

                    Repeater {
                        model: root.indexManager ? root.indexManager.recentFiles.slice(0, 5) : []

                        delegate: Rectangle {
                            id: recentFileRow
                            required property var modelData

                            Layout.fillWidth: true
                            implicitHeight: 36
                            radius: 8
                            color: recentMouse.containsMouse ? root.subtleColor : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

                                MacSymbolIcon {
                                    Layout.preferredWidth: 15
                                    Layout.preferredHeight: 15
                                    pointSize: 15
                                    symbolName: "doc"
                                    tintColor: root.accentColor
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: recentFileRow.modelData.name
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 12
                                    color: root.primaryTextColor
                                }

                                Label {
                                    text: recentFileRow.modelData.sizeText
                                    font.pixelSize: 11
                                    color: root.tertiaryTextColor
                                }
                            }

                            MouseArea {
                                id: recentMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onDoubleClicked: {
                                    if (root.browser)
                                        root.browser.activatePath(recentFileRow.modelData.path)
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: !root.hasIndex

                        Column {
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 24, 300)
                            spacing: 8

                            Label {
                                width: parent.width
                                text: "分析后，最近处理过的文件会出现在这里"
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                font.pixelSize: 13
                                color: root.secondaryTextColor
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(260, coverageColumn.implicitHeight + 32)
                radius: 13
                color: root.surfaceColor
                border.color: root.borderColor

                ColumnLayout {
                    id: coverageColumn
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true

                        Label {
                            Layout.fillWidth: true
                            text: "分析覆盖"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                        }

                        Label {
                            text: (root.indexManager ? root.indexManager.intelligenceScore : 0) + "%"
                            font.pixelSize: 22
                            font.weight: Font.DemiBold
                            color: root.insightColor
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 7

                        Label {
                            text: "文件清单"
                            font.pixelSize: 12
                            color: root.secondaryTextColor
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 7
                            radius: 4
                            color: root.subtleColor

                            Rectangle {
                                width: parent.width * (root.knownFileCount > 0 ? 1 : 0)
                                height: parent.height
                                radius: parent.radius
                                color: root.accentColor
                            }
                        }

                        Label {
                            text: root.knownFileCount + " 个文件已建立名称与路径清单"
                            font.pixelSize: 11
                            color: root.tertiaryTextColor
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 7

                        Label {
                            text: "正文可搜索"
                            font.pixelSize: 12
                            color: root.secondaryTextColor
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 7
                            radius: 4
                            color: root.subtleColor

                            Rectangle {
                                width: parent.width * root.textCoverage
                                height: parent.height
                                radius: parent.radius
                                color: root.insightColor

                                Behavior on width { NumberAnimation { duration: 220 } }
                            }
                        }

                        Label {
                            text: root.textReadyCount + " / " + root.indexedCount
                                  + " 个文件已读取可搜索文本"
                            font.pixelSize: 11
                            color: root.tertiaryTextColor
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Label {
                            text: "整理线索"
                            font.pixelSize: 12
                            color: root.secondaryTextColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: root.indexManager
                                  ? (root.indexManager.duplicateGroupCount + " 组重复 · "
                                     + root.indexManager.messyFileCount + " 个混乱命名 · "
                                     + root.indexManager.largeFileCount + " 个大文件")
                                  : "0 组重复 · 0 个混乱命名 · 0 个大文件"
                            wrapMode: Text.Wrap
                            font.pixelSize: 12
                            color: root.tertiaryTextColor
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: analysisDetailColumn.implicitHeight + 2
            radius: 12
            color: root.surfaceColor
            border.color: root.borderColor

            ColumnLayout {
                id: analysisDetailColumn
                width: parent.width
                spacing: 0

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 48

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 10

                        MacSymbolIcon {
                            Layout.preferredWidth: 15
                            Layout.preferredHeight: 15
                            pointSize: 15
                            symbolName: root.scanning ? "arrow.triangle.2.circlepath" : "checkmark.circle"
                            tintColor: root.scanning ? root.accentColor : root.successColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: root.scanning ? "分析详情 · 正在进行" : "分析详情"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: root.primaryTextColor
                        }

                        MacSymbolIcon {
                            Layout.preferredWidth: 13
                            Layout.preferredHeight: 13
                            pointSize: 13
                            symbolName: root.detailsExpanded ? "chevron.up" : "chevron.down"
                            tintColor: root.tertiaryTextColor
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.detailsExpanded = !root.detailsExpanded
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.bottomMargin: 16
                    spacing: 8
                    visible: root.detailsExpanded

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: root.borderColor
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.indexManager ? root.indexManager.statusText : "尚未开始分析"
                        wrapMode: Text.Wrap
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }

                    Label {
                        Layout.fillWidth: true
                        text: "范围：" + (root.indexManager && root.indexManager.currentRootPath.length > 0
                                           ? root.indexManager.currentRootPath
                                           : "尚未选择")
                        wrapMode: Text.WrapAnywhere
                        font.pixelSize: 11
                        color: root.tertiaryTextColor
                    }

                    ProgressBar {
                        Layout.fillWidth: true
                        visible: root.scanning
                        from: 0
                        to: root.indexManager
                            ? Math.max(1, root.indexManager.indexing
                                       ? root.indexManager.queuedFileCount
                                       : root.indexManager.scanProgressMaximum)
                            : 1
                        value: root.indexManager
                               ? (root.indexManager.indexing
                                  ? root.indexManager.processedFileCount
                                  : root.indexManager.scanProgressValue)
                               : 0
                    }

                    RowLayout {
                        Layout.fillWidth: true

                        Label {
                            Layout.fillWidth: true
                            text: root.indexManager
                                  ? (root.indexManager.scannedDirectoryCount + " 个文件夹 · "
                                     + root.indexManager.scannedFileCount + " 个文件 · 跳过 "
                                     + root.indexManager.skippedDirectoryCount + " 个位置")
                                  : ""
                            font.pixelSize: 11
                            color: root.tertiaryTextColor
                        }

                        Button {
                            text: "刷新结果"
                            flat: true
                            onClicked: root.refreshRequested()
                        }
                    }

                    Label {
                        visible: root.indexManager && root.indexManager.lastErrorMessage.length > 0
                        Layout.fillWidth: true
                        text: "部分位置未能读取，其他分析结果不受影响。"
                        wrapMode: Text.Wrap
                        font.pixelSize: 11
                        color: root.warningColor
                    }
                }
            }
        }
    }

    Dialog {
        id: scanConfirmation

        property string actionKey: ""
        property string description: ""

        parent: Overlay.overlay
        modal: true
        width: 430
        anchors.centerIn: parent
        standardButtons: Dialog.Ok | Dialog.Cancel
        closePolicy: Popup.CloseOnEscape

        contentItem: ColumnLayout {
            spacing: 10

            Label {
                Layout.fillWidth: true
                text: scanConfirmation.description
                wrapMode: Text.Wrap
                font.pixelSize: 13
                color: root.secondaryTextColor
            }

            Label {
                Layout.fillWidth: true
                text: "所有分析结果只写入本机索引，不会自动移动或删除文件。"
                wrapMode: Text.Wrap
                font.pixelSize: 11
                color: root.tertiaryTextColor
            }
        }

        onAccepted: {
            if (actionKey === "full") {
                root.fullScanRequested()
            } else if (actionKey === "personal" && root.indexManager) {
                root.scanRequested(root.indexManager.homeDirectory)
            }
        }
    }
}

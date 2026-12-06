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
    property color insightColor: Application.styleHints.colorScheme === Qt.Dark ? "#AB95F5" : "#7657D6"
    property color primaryTextColor: "#202124"
    property color secondaryTextColor: "#6E7078"
    property color tertiaryTextColor: "#9EA1A9"
    property color surfaceColor: "#FFFFFF"
    property color subtleColor: "#F4F5F7"
    property color borderColor: "#DEE0E6"

    signal scanRequested(string path)
    signal searchRequested(string query)
    signal directoryOpened()
    signal operationError(string message)

    readonly property bool hasIndex: !!indexManager && indexManager.indexedFileCount > 0
    readonly property bool scanning: !!indexManager && (indexManager.scanning || indexManager.indexing)
    readonly property var candidates: indexManager ? indexManager.cleanupCandidates : []

    implicitHeight: discoveryColumn.implicitHeight

    function withAlpha(colorValue, alpha) {
        return Qt.rgba(colorValue.r, colorValue.g, colorValue.b, alpha)
    }

    function summaryCards() {
        if (!root.hasIndex)
            return []

        const manager = root.indexManager
        return [
            {
                title: "重复内容",
                value: manager.duplicateFileCount + " 个文件",
                detail: manager.duplicateGroupCount + " 组内容相同",
                symbol: "doc.on.doc",
                color: root.warningColor
            },
            {
                title: "命名待整理",
                value: manager.messyFileCount + " 个文件",
                detail: "副本、临时稿或截屏类名称",
                symbol: "text.badge.xmark",
                color: root.accentColor
            },
            {
                title: "大型文件",
                value: manager.largeFileCount + " 个文件",
                detail: manager.largeFileBytes > 0
                        ? "合计 " + manager.formatBytes(manager.largeFileBytes)
                        : "暂无超过 100 MB 的文件",
                symbol: "externaldrive",
                color: root.insightColor
            }
        ]
    }

    function colorForReason(reasonKey) {
        if (reasonKey === "duplicate")
            return root.warningColor
        if (reasonKey === "large")
            return root.insightColor
        return root.accentColor
    }

    function symbolForReason(reasonKey) {
        if (reasonKey === "duplicate")
            return "doc.on.doc"
        if (reasonKey === "large")
            return "externaldrive"
        return "pencil"
    }

    function openItem(path, directory) {
        if (!root.browser)
            return
        if (!root.browser.openPath(path))
            root.operationError(root.browser.lastErrorMessage)
        else if (directory)
            root.directoryOpened()
    }

    ColumnLayout {
        id: discoveryColumn
        width: parent.width
        spacing: 14

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: headerColumn.implicitHeight + 32
            radius: 12
            color: root.surfaceColor
            border.color: root.borderColor

            ColumnLayout {
                id: headerColumn
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 9
                        color: root.withAlpha(root.warningColor, 0.12)

                        MacSymbolIcon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            symbolName: "wand.and.stars"
                            tintColor: root.warningColor
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Label {
                            Layout.fillWidth: true
                            text: "整理建议"
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: root.indexManager && root.indexManager.potentialCleanupBytes > 0
                                  ? "重复内容预计可释放 "
                                    + root.indexManager.formatBytes(root.indexManager.potentialCleanupBytes)
                                    + "。打开文件确认后再整理。"
                                  : "查找内容重复、命名易混淆和占用空间较大的文件。"
                            wrapMode: Text.Wrap
                            font.pixelSize: 12
                            color: root.secondaryTextColor
                        }
                    }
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
                        readonly property string folderPath: root.scanning
                                                             ? root.indexManager.currentRootPath
                                                             : (root.browser ? root.browser.currentPath : "")
                        text: (root.scanning ? "分析范围 · " : "当前文件夹 · ") + folderPath
                        textFormat: Text.PlainText
                        elide: Text.ElideMiddle
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                        HoverHandler { id: folderHover }
                        ToolTip.visible: folderHover.hovered && folderPath.length > 0
                        ToolTip.delay: 500
                        ToolTip.text: folderPath
                    }

                    SettingsButton {
                        text: root.scanning ? "正在分析…" : "分析当前文件夹"
                        prominent: !root.hasIndex && !root.scanning
                        accentColor: root.accentColor
                        enabled: !!root.browser && !!root.indexManager && !root.scanning
                                 && root.browser.currentPath.length > 0
                        onClicked: root.scanRequested(root.browser.currentPath)
                    }
                }

                Label {
                    readonly property string errorMessage: root.indexManager ? root.indexManager.lastErrorMessage : ""
                    visible: errorMessage.length > 0
                    Layout.fillWidth: true
                    text: errorMessage
                    textFormat: Text.PlainText
                    wrapMode: Text.WrapAnywhere
                    font.pixelSize: 12
                    color: root.warningColor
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
                model: root.summaryCards()

                delegate: Rectangle {
                    id: summaryCard
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    implicitHeight: summaryContent.implicitHeight + 24
                    radius: 10
                    color: root.surfaceColor
                    border.color: root.borderColor

                    ColumnLayout {
                        id: summaryContent
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            MacSymbolIcon {
                                Layout.preferredWidth: 15
                                Layout.preferredHeight: 15
                                symbolName: summaryCard.modelData.symbol
                                tintColor: summaryCard.modelData.color
                            }

                            Label {
                                Layout.fillWidth: true
                                text: summaryCard.modelData.title
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: root.secondaryTextColor
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            text: summaryCard.modelData.value
                            elide: Text.ElideRight
                            font.pixelSize: 19
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: summaryCard.modelData.detail
                            elide: Text.ElideRight
                            font.pixelSize: 11
                            color: root.secondaryTextColor
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: candidateColumn.implicitHeight + 24
            radius: 12
            color: root.surfaceColor
            border.color: root.borderColor

            ColumnLayout {
                id: candidateColumn
                anchors.fill: parent
                anchors.margins: 12
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 4

                    Label {
                        Layout.fillWidth: true
                        text: "待查看的文件"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: root.primaryTextColor
                    }

                    Label {
                        visible: root.candidates.length > 0
                        text: "显示 " + root.candidates.length + " 条优先建议"
                        font.pixelSize: 11
                        color: root.secondaryTextColor
                    }
                }

                Repeater {
                    model: root.candidates

                    delegate: Rectangle {
                        id: candidateRow
                        required property var modelData
                        readonly property color reasonColor: root.colorForReason(modelData.reasonKey)

                        Layout.fillWidth: true
                        implicitHeight: candidateInfo.implicitHeight + 16
                        radius: 7
                        color: candidateHover.hovered ? root.subtleColor : "transparent"
                        HoverHandler { id: candidateHover }

                        RowLayout {
                            id: candidateInfo
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 9

                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                radius: 7
                                color: root.withAlpha(candidateRow.reasonColor, 0.12)

                                MacSymbolIcon {
                                    anchors.centerIn: parent
                                    width: 15
                                    height: 15
                                    symbolName: root.symbolForReason(candidateRow.modelData.reasonKey)
                                    tintColor: candidateRow.reasonColor
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Label {
                                    Layout.fillWidth: true
                                    text: candidateRow.modelData.name
                                    textFormat: Text.PlainText
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: root.primaryTextColor
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: candidateRow.modelData.reason + " · " + candidateRow.modelData.sizeText
                                    elide: Text.ElideRight
                                    font.pixelSize: 11
                                    color: root.secondaryTextColor
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: candidateRow.modelData.directoryPath
                                    textFormat: Text.PlainText
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 11
                                    color: root.secondaryTextColor
                                }

                                HoverHandler { id: candidatePathHover }
                                ToolTip.visible: candidatePathHover.hovered
                                ToolTip.delay: 500
                                ToolTip.text: candidateRow.modelData.path
                            }

                            SettingsButton {
                                text: "打开"
                                implicitWidth: 52
                                accentColor: root.accentColor
                                Accessible.name: "打开 " + candidateRow.modelData.name
                                onClicked: root.openItem(candidateRow.modelData.path, false)
                            }

                            SettingsButton {
                                text: "查看位置"
                                accentColor: root.accentColor
                                Accessible.name: "查看 " + candidateRow.modelData.name + " 所在文件夹"
                                onClicked: root.openItem(candidateRow.modelData.directoryPath, true)
                            }
                        }
                    }
                }

                RowLayout {
                    visible: root.candidates.length === 0
                    Layout.fillWidth: true
                    Layout.margins: 8
                    spacing: 9

                    MacSymbolIcon {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        symbolName: root.hasIndex && !root.scanning ? "checkmark.circle" : "doc.text.magnifyingglass"
                        tintColor: root.hasIndex && !root.scanning ? root.successColor : root.accentColor
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.scanning ? "分析结束后会更新整理建议。"
                              : (root.hasIndex ? "当前索引中暂无整理建议。"
                                               : "分析一个文件夹后，建议会显示在这里。")
                        wrapMode: Text.Wrap
                        font.pixelSize: 12
                        color: root.secondaryTextColor
                    }
                }
            }
        }
    }
}

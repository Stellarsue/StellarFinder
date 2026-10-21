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
    property color insightColor: "#7657D6"
    property color primaryTextColor: "#202124"
    property color secondaryTextColor: "#6E7078"
    property color tertiaryTextColor: "#9EA1A9"
    property color surfaceColor: "#FFFFFF"
    property color subtleColor: "#F4F5F7"
    property color borderColor: "#DEE0E6"

    signal scanRequested(string path)
    signal searchRequested(string query)

    readonly property bool hasIndex: indexManager && indexManager.indexedFileCount > 0
    readonly property int issueCategoryCount: indexManager
                                              ? (indexManager.duplicateFileCount > 0 ? 1 : 0)
                                                + (indexManager.messyFileCount > 0 ? 1 : 0)
                                                + (indexManager.largeFileCount > 0 ? 1 : 0)
                                              : 0

    implicitHeight: discoveryColumn.implicitHeight

    function withAlpha(colorValue, alpha) {
        return Qt.rgba(colorValue.r, colorValue.g, colorValue.b, alpha)
    }

    function summaryCards() {
        if (!root.indexManager)
            return []
        return [
            {
                key: "duplicate",
                title: "重复内容",
                value: root.indexManager.duplicateFileCount + " 个文件",
                detail: root.indexManager.duplicateGroupCount + " 组内容完全相同",
                symbol: "doc.on.doc",
                color: root.warningColor
            },
            {
                key: "messy",
                title: "命名待整理",
                value: root.indexManager.messyFileCount + " 个文件",
                detail: "副本、draft、final 或截屏类名称",
                symbol: "text.badge.xmark",
                color: root.accentColor
            },
            {
                key: "large",
                title: "大型文件",
                value: root.indexManager.largeFileCount + " 个文件",
                detail: root.indexManager.largeFileBytes > 0
                        ? ("合计 " + root.indexManager.formatBytes(root.indexManager.largeFileBytes))
                        : "超过 100 MB 的文件会显示在这里",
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

    ColumnLayout {
        id: discoveryColumn
        width: parent.width
        spacing: 16

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: discoveryHero.implicitHeight + 36
            radius: 14
            color: root.surfaceColor
            border.color: root.borderColor

            ColumnLayout {
                id: discoveryHero
                anchors.fill: parent
                anchors.margins: 18
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        radius: 11
                        color: root.withAlpha(root.warningColor, 0.11)

                        MacSymbolIcon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            pointSize: 18
                            symbolName: "wand.and.stars"
                            tintColor: root.warningColor
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Label {
                            text: root.hasIndex
                                  ? (root.issueCategoryCount > 0
                                     ? ("发现 " + root.issueCategoryCount + " 类整理线索")
                                     : "当前资料很整洁")
                                  : "分析一个文件夹，获得真实整理建议"
                            font.pixelSize: 20
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: root.hasIndex
                                  ? (root.indexManager.potentialCleanupBytes > 0
                                     ? ("重复内容预计最多可释放 "
                                        + root.indexManager.formatBytes(root.indexManager.potentialCleanupBytes)
                                        + "；删除前请逐项确认。")
                                     : "这里仅给出线索，不会自动删除或移动任何文件。")
                                  : "StellarFinder 会检查重复内容、大文件和容易混淆的命名。"
                            wrapMode: Text.Wrap
                            font.pixelSize: 12
                            color: root.secondaryTextColor
                        }
                    }

                    Button {
                        text: root.hasIndex ? "重新分析当前文件夹" : "分析当前文件夹"
                        highlighted: !root.hasIndex
                        enabled: root.browser && root.indexManager
                                 && !root.indexManager.scanning && !root.indexManager.indexing
                        onClicked: root.scanRequested(root.browser.currentPath)
                    }
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: width > 820 ? 3 : 1
            rowSpacing: 12
            columnSpacing: 12

            Repeater {
                model: root.summaryCards()

                delegate: Rectangle {
                    id: summaryCard
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: 126
                    radius: 12
                    color: root.surfaceColor
                    border.color: root.borderColor

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true

                            MacSymbolIcon {
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                pointSize: 16
                                symbolName: summaryCard.modelData.symbol
                                tintColor: summaryCard.modelData.color
                            }

                            Label {
                                Layout.fillWidth: true
                                text: summaryCard.modelData.title
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: summaryCard.modelData.color
                            }
                        }

                        Label {
                            text: summaryCard.modelData.value
                            font.pixelSize: 21
                            font.weight: Font.DemiBold
                            color: root.primaryTextColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: summaryCard.modelData.detail
                            wrapMode: Text.Wrap
                            font.pixelSize: 11
                            color: root.secondaryTextColor
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: candidateColumn.implicitHeight + 32
            radius: 13
            color: root.surfaceColor
            border.color: root.borderColor

            ColumnLayout {
                id: candidateColumn
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    Label {
                        Layout.fillWidth: true
                        text: "优先建议（最多 12 条）"
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        color: root.primaryTextColor
                    }

                    Label {
                        text: "优先展示重复内容，其次是混乱命名和大型文件"
                        font.pixelSize: 11
                        color: root.tertiaryTextColor
                    }
                }

                Repeater {
                    model: root.indexManager ? root.indexManager.cleanupCandidates : []

                    delegate: Rectangle {
                        id: candidateRow
                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: candidateInfo.implicitHeight + 22
                        radius: 9
                        color: candidateMouse.containsMouse ? root.subtleColor : "transparent"
                        border.color: candidateMouse.containsMouse
                                      ? root.withAlpha(root.colorForReason(candidateRow.modelData.reasonKey), 0.28)
                                      : root.borderColor

                        RowLayout {
                            id: candidateInfo
                            anchors.fill: parent
                            anchors.margins: 11
                            spacing: 11

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 9
                                color: root.withAlpha(
                                           root.colorForReason(candidateRow.modelData.reasonKey), 0.11)

                                MacSymbolIcon {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    pointSize: 16
                                    symbolName: candidateRow.modelData.reasonKey === "duplicate"
                                                ? "doc.on.doc"
                                                : (candidateRow.modelData.reasonKey === "large"
                                                   ? "externaldrive" : "pencil")
                                    tintColor: root.colorForReason(candidateRow.modelData.reasonKey)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Label {
                                    Layout.fillWidth: true
                                    text: candidateRow.modelData.name
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: root.primaryTextColor
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: candidateRow.modelData.reason + " · "
                                          + candidateRow.modelData.sizeText
                                    elide: Text.ElideRight
                                    font.pixelSize: 11
                                    color: root.colorForReason(candidateRow.modelData.reasonKey)
                                }

                                Label {
                                    Layout.fillWidth: true
                                    text: candidateRow.modelData.directoryPath
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 10
                                    color: root.tertiaryTextColor
                                }
                            }

                            Button {
                                text: "打开"
                                onClicked: {
                                    if (root.browser)
                                        root.browser.openPath(candidateRow.modelData.path)
                                }
                            }

                            Button {
                                text: "查看位置"
                                onClicked: {
                                    if (root.browser)
                                        root.browser.openPath(candidateRow.modelData.directoryPath)
                                }
                            }
                        }

                        MouseArea {
                            id: candidateMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    Layout.bottomMargin: 12
                    spacing: 8
                    visible: !root.indexManager || root.indexManager.cleanupCandidates.length === 0

                    MacSymbolIcon {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        pointSize: 28
                        symbolName: root.hasIndex ? "checkmark.circle.fill" : "sparkles"
                        tintColor: root.hasIndex ? root.successColor : root.accentColor
                    }

                    Label {
                        Layout.fillWidth: true
                        text: root.hasIndex
                              ? "暂未发现明显的整理线索"
                              : "完成一次当前文件夹分析后，这里会出现可执行的整理线索"
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        font.pixelSize: 13
                        color: root.secondaryTextColor
                    }
                }
            }
        }
    }
}

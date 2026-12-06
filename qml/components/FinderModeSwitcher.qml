pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

Control {
    id: control

    property string currentMode: "list"
    property bool embedded: false
    property int iconSize: 16
    property string iconWeight: "regular"
    property var items: [
        { mode: "grid", symbol: "square.grid.2x2", title: "图标" },
        { mode: "list", symbol: "list.bullet", title: "列表" },
        { mode: "columns", symbol: "rectangle.split.3x1", title: "分栏" },
        { mode: "gallery", symbol: "rectangle.stack", title: "画廊" }
    ]
    property color backgroundColor: Qt.rgba(control.palette.buttonText.r,
                                            control.palette.buttonText.g,
                                            control.palette.buttonText.b,
                                            0.055)
    property color borderColor: Qt.rgba(control.palette.buttonText.r,
                                        control.palette.buttonText.g,
                                        control.palette.buttonText.b,
                                        0.10)
    property color selectionColor: control.palette.button
    property color selectionBorderColor: Qt.rgba(control.palette.buttonText.r,
                                                 control.palette.buttonText.g,
                                                 control.palette.buttonText.b,
                                                 0.14)
    property color iconColor: Qt.rgba(control.palette.buttonText.r,
                                      control.palette.buttonText.g,
                                      control.palette.buttonText.b,
                                      0.64)
    property color activeIconColor: control.palette.buttonText
    property color separatorColor: Qt.rgba(control.palette.buttonText.r,
                                           control.palette.buttonText.g,
                                           control.palette.buttonText.b,
                                           0.10)

    signal modeChosen(string mode)

    implicitWidth: 122
    implicitHeight: 30
    padding: 0

    function indexForMode(mode) {
        for (let i = 0; i < control.items.length; ++i) {
            if (control.items[i].mode === mode)
                return i
        }
        return 0
    }

    readonly property int currentIndex: indexForMode(currentMode)
    readonly property real segmentWidth: width / Math.max(1, items.length)

    background: Rectangle {
        radius: control.embedded ? 0 : 10
        color: control.embedded ? "transparent" : control.backgroundColor
        border.width: control.embedded ? 0 : 1
        border.color: control.embedded ? "transparent" : control.borderColor
    }

    contentItem: Item {
        clip: true

        Rectangle {
            id: selectionPill
            x: 2 + control.currentIndex * control.segmentWidth
            y: 2
            width: control.segmentWidth - 4
            height: parent.height - 4
            radius: 8
            color: control.selectionColor
            border.color: control.selectionBorderColor

            Behavior on x {
                NumberAnimation {
                    duration: 120
                    easing.type: Easing.OutCubic
                }
            }
        }

        Repeater {
            model: control.items

            delegate: Item {
                id: segment

                required property var modelData
                required property int index

                x: segment.index * control.segmentWidth
                width: control.segmentWidth
                height: parent.height

                property bool selected: control.currentMode === modelData.mode
                property bool hovered: hitArea.containsMouse

                Rectangle {
                    visible: !segment.selected && segment.hovered
                    x: 3
                    y: 3
                    width: parent.width - 6
                    height: parent.height - 6
                    radius: 5
                    color: Qt.rgba(control.palette.buttonText.r,
                                   control.palette.buttonText.g,
                                   control.palette.buttonText.b,
                                   0.055)
                }

                Rectangle {
                    visible: segment.index > 0 && !segment.selected
                             && control.currentIndex !== segment.index - 1
                    width: 1
                    height: 13
                    radius: 1
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    color: control.separatorColor
                }

                MacSymbolIcon {
                    anchors.centerIn: parent
                    width: control.iconSize
                    height: control.iconSize
                    pointSize: control.iconSize
                    weight: control.iconWeight
                    symbolName: segment.modelData.symbol
                    tintColor: segment.selected ? control.activeIconColor : control.iconColor
                }

                MouseArea {
                    id: hitArea
                    anchors.fill: parent
                    hoverEnabled: true
                    Accessible.role: Accessible.Button
                    Accessible.name: segment.modelData.title + "视图"
                    onClicked: {
                        if (control.currentMode !== segment.modelData.mode)
                            control.modeChosen(segment.modelData.mode)
                    }

                    ToolTip.visible: containsMouse
                    ToolTip.text: segment.modelData.title + "视图"
                    ToolTip.delay: 500
                }
            }
        }
    }
}

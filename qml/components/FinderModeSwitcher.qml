import QtQuick
import QtQuick.Controls

Control {
    id: control

    property string currentMode: "list"
    property var items: [
        { mode: "grid", symbol: "square.grid.2x2" },
        { mode: "list", symbol: "list.bullet" },
        { mode: "columns", symbol: "rectangle.split.3x1" },
        { mode: "gallery", symbol: "rectangle.grid.1x2" }
    ]
    property color backgroundColor: Qt.rgba(0.937, 0.942, 0.956, 0.88)
    property color borderColor: "#DDE0E8"
    property color selectionColor: "#FFFFFF"
    property color selectionBorderColor: "#E4E7EE"
    property color iconColor: "#777A82"
    property color activeIconColor: "#2D2F35"
    property color separatorColor: Qt.rgba(0.82, 0.84, 0.88, 0.8)

    signal modeChosen(string mode)

    implicitWidth: 134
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
        radius: 9
        color: control.backgroundColor
        border.color: control.borderColor
    }

    contentItem: Item {
        clip: true

        Rectangle {
            id: selectionPill
            x: 2 + control.currentIndex * control.segmentWidth
            y: 2
            width: control.segmentWidth - 4
            height: parent.height - 4
            radius: 7
            color: control.selectionColor
            border.color: control.selectionBorderColor

            Behavior on x {
                NumberAnimation {
                    duration: 150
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

                x: index * control.segmentWidth
                width: control.segmentWidth
                height: parent.height

                property bool selected: control.currentMode === modelData.mode
                property bool hovered: hitArea.containsMouse

                Rectangle {
                    visible: !selected && hovered
                    x: 3
                    y: 3
                    width: parent.width - 6
                    height: parent.height - 6
                    radius: 7
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.34)
                }

                Rectangle {
                    visible: index > 0 && !selected && control.currentIndex !== index - 1
                    width: 1
                    height: 12
                    radius: 1
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    color: control.separatorColor
                }

                MacSymbolIcon {
                    anchors.centerIn: parent
                    width: 13
                    height: 13
                    pointSize: 13
                    weight: selected ? "semibold" : "medium"
                    symbolName: modelData.symbol
                    tintColor: selected ? control.activeIconColor : control.iconColor
                }

                MouseArea {
                    id: hitArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (control.currentMode !== segment.modelData.mode)
                            control.modeChosen(segment.modelData.mode)
                    }
                }
            }
        }
    }
}


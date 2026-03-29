import QtQuick
import QtQuick.Controls

Switch {
    id: control

    property color accentColor: "#0A84FF"
    property color trackColor: "#E6E9F0"
    property color trackBorderColor: "#D2D7E1"
    property color knobColor: "#FFFFFF"

    implicitWidth: 38
    implicitHeight: 22
    padding: 0
    spacing: 0
    hoverEnabled: true

    indicator: Rectangle {
        width: 38
        height: 22
        radius: 11
        color: control.checked
               ? control.accentColor
               : (control.hovered ? "#DDE2EB" : control.trackColor)
        border.width: control.checked ? 0 : 1
        border.color: control.checked ? "transparent" : control.trackBorderColor

        Rectangle {
            x: control.checked ? parent.width - width - 2 : 2
            y: 2
            width: 18
            height: 18
            radius: 9
            color: control.knobColor

            Behavior on x {
                NumberAnimation {
                    duration: 120
                    easing.type: Easing.OutCubic
                }
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: 120
            }
        }
    }

    contentItem: Item {
        implicitWidth: 0
        implicitHeight: 0
    }
}

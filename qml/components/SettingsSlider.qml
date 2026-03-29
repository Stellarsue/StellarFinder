import QtQuick
import QtQuick.Controls

Slider {
    id: control

    property color accentColor: "#0A84FF"
    property color trackColor: "#E5E9F1"
    property color borderColor: "#D5DAE4"
    property color knobColor: "#FFFFFF"

    implicitHeight: 24
    leftPadding: 6
    rightPadding: 6
    topPadding: 0
    bottomPadding: 0
    hoverEnabled: true

    background: Item {
        x: control.leftPadding
        y: Math.round((control.availableHeight - 8) / 2)
        width: control.availableWidth
        height: 8

        Rectangle {
            anchors.fill: parent
            radius: 4
            color: control.trackColor
            border.width: 1
            border.color: control.borderColor
        }

        Rectangle {
            width: Math.max(8, control.visualPosition * parent.width)
            height: parent.height
            radius: 4
            color: control.enabled ? control.accentColor : "#BFD8FB"
        }
    }

    handle: Rectangle {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: Math.round((control.availableHeight - height) / 2)
        width: control.pressed ? 18 : 16
        height: control.pressed ? 18 : 16
        radius: width / 2
        color: control.knobColor
        border.width: 1
        border.color: control.pressed ? Qt.darker(control.accentColor, 1.08) : "#CFD5DF"

        Behavior on x {
            NumberAnimation {
                duration: control.pressed ? 0 : 100
                easing.type: Easing.OutCubic
            }
        }

        Behavior on width {
            NumberAnimation { duration: 90 }
        }

        Behavior on height {
            NumberAnimation { duration: 90 }
        }
    }
}

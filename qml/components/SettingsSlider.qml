import QtQuick
import QtQuick.Controls

Slider {
    id: control

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    readonly property bool darkAppearance: Application.styleHints.colorScheme === Qt.Dark

    property color accentColor: palette.highlight
    property color trackColor: darkAppearance
                               ? withAlpha(palette.light, 0.2)
                               : withAlpha(palette.dark, 0.16)
    property color borderColor: withAlpha(palette.dark, 0.16)
    property color knobColor: palette.light

    implicitHeight: 24
    leftPadding: 7
    rightPadding: 7
    topPadding: 0
    bottomPadding: 0
    hoverEnabled: true
    opacity: enabled ? 1 : 0.45

    background: Item {
        x: control.leftPadding
        y: Math.round((control.availableHeight - height) / 2)
        width: control.availableWidth
        height: 4

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: control.trackColor
            border.width: 1
            border.color: control.borderColor
        }

        Rectangle {
            width: control.visualPosition * parent.width
            height: parent.height
            radius: height / 2
            color: control.accentColor
        }
    }

    handle: Item {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: Math.round((control.availableHeight - height) / 2)
        width: 16
        height: 16

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: control.withAlpha(control.accentColor, 0.46)
            visible: control.visualFocus
        }

        Rectangle {
            anchors.centerIn: parent
            width: control.pressed ? 16 : (control.hovered ? 15 : 14)
            height: width
            radius: width / 2
            color: control.knobColor
            border.width: 1
            border.color: control.pressed
                          ? control.withAlpha(control.accentColor, 0.72)
                          : control.withAlpha(control.palette.dark, 0.26)

            Behavior on width { NumberAnimation { duration: 80 } }
        }
    }
}

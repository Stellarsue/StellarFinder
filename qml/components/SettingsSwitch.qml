import QtQuick
import QtQuick.Controls

Switch {
    id: control

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    readonly property bool darkAppearance: Application.styleHints.colorScheme === Qt.Dark

    property color accentColor: palette.highlight
    property color trackColor: darkAppearance
                               ? withAlpha(palette.light, 0.22)
                               : withAlpha(palette.dark, 0.16)
    property color trackBorderColor: withAlpha(palette.dark, darkAppearance ? 0.34 : 0.22)
    property color knobColor: palette.light

    implicitWidth: 38
    implicitHeight: 22
    padding: 0
    spacing: 0
    hoverEnabled: true

    indicator: Item {
        implicitWidth: 38
        implicitHeight: 22
        opacity: control.enabled ? 1 : 0.42

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: height / 2
            color: "transparent"
            border.width: 2
            border.color: control.withAlpha(control.accentColor, 0.48)
            visible: control.visualFocus
        }

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: {
                if (control.checked)
                    return control.down ? Qt.darker(control.accentColor, 1.12) : control.accentColor
                if (control.hovered)
                    return control.darkAppearance
                           ? Qt.lighter(control.trackColor, 1.22)
                           : Qt.darker(control.trackColor, 1.08)
                return control.trackColor
            }
            border.width: control.checked ? 0 : 1
            border.color: control.trackBorderColor

            Rectangle {
                x: control.checked ? parent.width - width - 2 : 2
                y: 2
                width: 18
                height: 18
                radius: width / 2
                color: control.knobColor
                border.width: 1
                border.color: control.withAlpha(control.palette.dark, 0.16)

                Behavior on x {
                    NumberAnimation {
                        duration: 130
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Behavior on color {
                ColorAnimation { duration: 110 }
            }
        }
    }

    contentItem: Item {
        implicitWidth: 0
        implicitHeight: 0
    }
}

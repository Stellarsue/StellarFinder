import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic

Basic.Button {
    id: control

    function withAlpha(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha)
    }

    readonly property bool darkAppearance: Application.styleHints.colorScheme === Qt.Dark
    readonly property color destructiveColor: darkAppearance ? "#FF6961" : "#D70015"

    property bool prominent: false
    property bool destructive: false
    property color accentColor: palette.highlight
    property color textColor: prominent
                              ? palette.highlightedText
                              : (destructive ? destructiveColor : palette.buttonText)
    property color borderColor: prominent
                                ? withAlpha(accentColor, 0.72)
                                : withAlpha(palette.mid, darkAppearance ? 0.72 : 0.58)
    property color fillColor: prominent ? accentColor : palette.button
    property color hoverFillColor: prominent
                                   ? (darkAppearance ? Qt.lighter(accentColor, 1.08)
                                                     : Qt.darker(accentColor, 1.05))
                                   : (darkAppearance ? Qt.lighter(fillColor, 1.13)
                                                     : Qt.darker(fillColor, 1.035))
    property color pressedFillColor: prominent
                                     ? Qt.darker(accentColor, 1.14)
                                     : (darkAppearance ? Qt.lighter(fillColor, 1.2)
                                                       : Qt.darker(fillColor, 1.09))

    implicitHeight: 28
    implicitWidth: Math.max(68, contentItem.implicitWidth + leftPadding + rightPadding)
    leftPadding: 12
    rightPadding: 12
    topPadding: 4
    bottomPadding: 4
    hoverEnabled: true

    contentItem: Label {
        text: control.text
        font.pixelSize: 12
        font.weight: Font.Medium
        color: control.textColor
        opacity: control.enabled ? 1 : 0.45
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Item {
        implicitWidth: 68
        implicitHeight: 28

        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: 9
            color: "transparent"
            border.width: 2
            border.color: control.withAlpha(control.accentColor, 0.48)
            visible: control.visualFocus
        }

        Rectangle {
            anchors.fill: parent
            radius: 6
            color: {
                if (control.down)
                    return control.pressedFillColor
                if (control.hovered)
                    return control.hoverFillColor
                return control.fillColor
            }
            border.width: 1
            border.color: control.borderColor
            opacity: control.enabled ? 1 : 0.48
        }
    }
}

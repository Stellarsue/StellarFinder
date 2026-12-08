import QtQuick
import QtQuick.Controls.Basic as Basic

Basic.ToolButton {
    id: control

    property string symbolName: "chevron.left"
    property string fallbackSymbolName: "questionmark.circle"
    property int iconSize: 15
    property string iconWeight: "regular"
    property bool showLabel: false
    property color activeColor: control.palette.buttonText
    property color normalColor: Qt.rgba(control.palette.buttonText.r,
                                        control.palette.buttonText.g,
                                        control.palette.buttonText.b,
                                        0.74)
    property color disabledColor: Qt.rgba(control.palette.buttonText.r,
                                          control.palette.buttonText.g,
                                          control.palette.buttonText.b,
                                          0.24)

    implicitWidth: showLabel ? Math.max(30, glyphRow.implicitWidth + 18) : 30
    implicitHeight: 30
    padding: 0
    hoverEnabled: true
    focusPolicy: Qt.TabFocus

    background: Rectangle {
        radius: 7
        color: {
            if (!control.enabled)
                return "transparent"
            if (control.down)
                return Qt.rgba(control.palette.buttonText.r,
                               control.palette.buttonText.g,
                               control.palette.buttonText.b,
                               0.15)
            if (control.checked)
                return Qt.rgba(control.palette.buttonText.r,
                               control.palette.buttonText.g,
                               control.palette.buttonText.b,
                               0.065)
            if (control.hovered)
                return Qt.rgba(control.palette.buttonText.r,
                               control.palette.buttonText.g,
                               control.palette.buttonText.b,
                               0.065)
            return "transparent"
        }
        border.width: control.visualFocus ? 1 : 0
        border.color: control.visualFocus
                      ? Qt.rgba(control.palette.highlight.r,
                                control.palette.highlight.g,
                                control.palette.highlight.b,
                                0.72)
                      : "transparent"
    }

    contentItem: Item {
        Row {
            id: glyphRow

            anchors.centerIn: parent
            spacing: 4

            MacSymbolIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: control.iconSize
                height: control.iconSize
                pointSize: control.iconSize
                weight: control.iconWeight
                symbolName: control.symbolName
                fallbackSymbolName: control.fallbackSymbolName
                tintColor: control.enabled
                           ? (control.checked || control.down ? control.activeColor : control.normalColor)
                           : control.disabledColor
            }

            Basic.Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: control.showLabel
                text: control.text
                font.pixelSize: 13
                font.weight: Font.Medium
                color: control.enabled ? control.normalColor : control.disabledColor
                Accessible.ignored: true
            }
        }
    }
}

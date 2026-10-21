import QtQuick
import QtQuick.Controls

ToolButton {
    id: control

    property string symbolName: "chevron.left"
    property int iconSize: 14
    property string iconWeight: "medium"
    property color activeColor: control.palette.buttonText
    property color normalColor: Qt.rgba(control.palette.buttonText.r,
                                        control.palette.buttonText.g,
                                        control.palette.buttonText.b,
                                        0.76)
    property color disabledColor: Qt.rgba(control.palette.buttonText.r,
                                          control.palette.buttonText.g,
                                          control.palette.buttonText.b,
                                          0.28)

    implicitWidth: 28
    implicitHeight: 28
    padding: 0
    hoverEnabled: true

    background: Rectangle {
        radius: 6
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
                               0.10)
            if (control.hovered)
                return Qt.rgba(control.palette.buttonText.r,
                               control.palette.buttonText.g,
                               control.palette.buttonText.b,
                               0.075)
            return "transparent"
        }
        border.color: control.visualFocus
                      ? Qt.rgba(control.palette.highlight.r,
                                control.palette.highlight.g,
                                control.palette.highlight.b,
                                0.72)
                      : "transparent"
    }

    contentItem: MacSymbolIcon {
        anchors.centerIn: parent
        width: control.iconSize
        height: control.iconSize
        pointSize: control.iconSize
        weight: control.iconWeight
        symbolName: control.symbolName
        tintColor: control.enabled
                   ? (control.checked || control.down ? control.activeColor : control.normalColor)
                   : control.disabledColor
    }
}

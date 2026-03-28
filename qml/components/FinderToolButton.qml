import QtQuick
import QtQuick.Controls

ToolButton {
    id: control

    property string symbolName: "chevron.left"
    property color activeColor: "#2B2B31"
    property color normalColor: "#70727A"
    property color disabledColor: "#B9BCC4"

    implicitWidth: 30
    implicitHeight: 30
    padding: 0
    hoverEnabled: true

    background: Rectangle {
        radius: 8
        color: {
            if (!control.enabled)
                return "transparent"
            if (control.down)
                return "#E7E8ED"
            if (control.checked)
                return "#FFFFFF"
            if (control.hovered)
                return "#F1F2F6"
            return "transparent"
        }
        border.color: control.checked ? "#E0E1E7" : "transparent"
    }

    contentItem: MacSymbolIcon {
        anchors.centerIn: parent
        width: 14
        height: 14
        pointSize: 14
        weight: "medium"
        symbolName: control.symbolName
        tintColor: control.enabled
                   ? (control.checked || control.down ? control.activeColor : control.normalColor)
                   : control.disabledColor
    }
}

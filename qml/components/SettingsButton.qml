import QtQuick
import QtQuick.Controls

Button {
    id: control

    property bool prominent: false
    property bool destructive: false
    property color accentColor: "#0A84FF"
    property color textColor: prominent ? "#FFFFFF" : (destructive ? "#C23A2B" : "#27272B")
    property color borderColor: prominent
                                ? Qt.darker(accentColor, 1.08)
                                : (destructive ? "#E7C7C4" : "#D7DCE6")
    property color fillColor: prominent
                              ? accentColor
                              : (destructive ? "#FFF6F5" : "#F7F8FB")
    property color hoverFillColor: prominent
                                   ? Qt.darker(accentColor, 1.05)
                                   : (destructive ? "#FFF0EE" : "#F1F4FA")
    property color pressedFillColor: prominent
                                     ? Qt.darker(accentColor, 1.12)
                                     : (destructive ? "#FFE7E4" : "#EBEFF6")

    implicitHeight: 30
    implicitWidth: Math.max(74, contentItem.implicitWidth + leftPadding + rightPadding)
    leftPadding: 14
    rightPadding: 14
    topPadding: 6
    bottomPadding: 6
    hoverEnabled: true

    contentItem: Label {
        text: control.text
        font.pixelSize: 12
        font.weight: Font.Medium
        color: control.enabled ? control.textColor : Qt.rgba(0.153, 0.153, 0.169, 0.42)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: 9
        color: {
            if (!control.enabled)
                return "#F7F8FA"
            if (control.down)
                return control.pressedFillColor
            if (control.hovered)
                return control.hoverFillColor
            return control.fillColor
        }
        border.width: 1
        border.color: {
            if (!control.enabled)
                return "#E6E8EE"
            return control.borderColor
        }
    }
}

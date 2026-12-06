import QtQuick
import QtQuick.Controls

Control {
    id: control

    property bool canGoBack: false
    property bool canGoForward: false
    property int iconSize: 16
    property string iconWeight: "regular"
    property color iconColor: Qt.rgba(control.palette.buttonText.r,
                                      control.palette.buttonText.g,
                                      control.palette.buttonText.b,
                                      0.64)
    property color activeIconColor: control.palette.buttonText

    signal backRequested()
    signal forwardRequested()

    implicitWidth: 64
    implicitHeight: 34
    padding: 0

    background: Rectangle {
        color: "transparent"
        border.color: "transparent"
    }

    contentItem: Row {
        spacing: 0

        FinderToolButton {
            width: control.width / 2
            height: control.height
            enabled: control.canGoBack
            symbolName: "chevron.backward"
            fallbackSymbolName: "chevron.left"
            iconSize: control.iconSize
            iconWeight: control.iconWeight
            normalColor: control.iconColor
            activeColor: control.activeIconColor
            Accessible.name: "后退"
            onClicked: control.backRequested()

            ToolTip.visible: hovered
            ToolTip.text: "后退"
            ToolTip.delay: 500
        }

        FinderToolButton {
            width: control.width / 2
            height: control.height
            enabled: control.canGoForward
            symbolName: "chevron.forward"
            fallbackSymbolName: "chevron.right"
            iconSize: control.iconSize
            iconWeight: control.iconWeight
            normalColor: control.iconColor
            activeColor: control.activeIconColor
            Accessible.name: "前进"
            onClicked: control.forwardRequested()

            ToolTip.visible: hovered
            ToolTip.text: "前进"
            ToolTip.delay: 500
        }
    }
}

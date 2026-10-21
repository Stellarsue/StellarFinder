import QtQuick
import QtQuick.Controls

Control {
    id: control

    property bool canGoBack: false
    property bool canGoForward: false

    signal backRequested()
    signal forwardRequested()

    implicitWidth: 60
    implicitHeight: 28
    padding: 0

    background: Rectangle {
        color: "transparent"
        border.color: "transparent"
    }

    contentItem: Row {
        spacing: 0

        Item {
            width: control.width / 2
            height: control.height

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 12
                color: Qt.rgba(control.palette.buttonText.r,
                               control.palette.buttonText.g,
                               control.palette.buttonText.b,
                               0.14)
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 6
                color: backArea.pressed
                       ? Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                 control.palette.buttonText.b, 0.15)
                       : (backArea.containsMouse
                          ? Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                    control.palette.buttonText.b, 0.075)
                          : "transparent")
                visible: control.canGoBack
            }

            MacSymbolIcon {
                anchors.centerIn: parent
                width: 12
                height: 12
                pointSize: 12
                weight: "semibold"
                symbolName: "chevron.left"
                tintColor: control.canGoBack
                           ? control.palette.buttonText
                           : Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                     control.palette.buttonText.b, 0.26)
            }

            MouseArea {
                id: backArea
                anchors.fill: parent
                enabled: control.canGoBack
                hoverEnabled: true
                onClicked: control.backRequested()
            }
        }

        Item {
            width: control.width / 2
            height: control.height

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 6
                color: forwardArea.pressed
                       ? Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                 control.palette.buttonText.b, 0.15)
                       : (forwardArea.containsMouse
                          ? Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                    control.palette.buttonText.b, 0.075)
                          : "transparent")
                visible: control.canGoForward
            }

            MacSymbolIcon {
                anchors.centerIn: parent
                width: 12
                height: 12
                pointSize: 12
                weight: "semibold"
                symbolName: "chevron.right"
                tintColor: control.canGoForward
                           ? control.palette.buttonText
                           : Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                     control.palette.buttonText.b, 0.26)
            }

            MouseArea {
                id: forwardArea
                anchors.fill: parent
                enabled: control.canGoForward
                hoverEnabled: true
                onClicked: control.forwardRequested()
            }
        }
    }
}

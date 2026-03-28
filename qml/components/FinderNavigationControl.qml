import QtQuick
import QtQuick.Controls

Control {
    id: control

    property bool canGoBack: false
    property bool canGoForward: false

    signal backRequested()
    signal forwardRequested()

    implicitWidth: 74
    implicitHeight: 30
    padding: 0

    background: Rectangle {
        radius: 9
        color: Qt.rgba(0.937, 0.942, 0.956, 0.9)
        border.color: "#D9DDE6"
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
                color: "#D4D8E1"
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 7
                color: backArea.pressed ? "#E3E6ED" : (backArea.containsMouse ? Qt.rgba(1, 1, 1, 0.38) : "transparent")
                visible: control.canGoBack
            }

            MacSymbolIcon {
                anchors.centerIn: parent
                width: 13
                height: 13
                pointSize: 13
                weight: "semibold"
                symbolName: "chevron.left"
                tintColor: control.canGoBack ? "#4C4F57" : "#B9BEC8"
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
                anchors.margins: 2
                radius: 7
                color: forwardArea.pressed ? "#E3E6ED" : (forwardArea.containsMouse ? Qt.rgba(1, 1, 1, 0.38) : "transparent")
                visible: control.canGoForward
            }

            MacSymbolIcon {
                anchors.centerIn: parent
                width: 13
                height: 13
                pointSize: 13
                weight: "semibold"
                symbolName: "chevron.right"
                tintColor: control.canGoForward ? "#4C4F57" : "#B9BEC8"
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


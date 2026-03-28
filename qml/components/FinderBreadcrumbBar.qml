import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Control {
    id: control

    property string currentPath: "/"
    property bool canGoUp: currentPath !== "/"
    property string contextMenuPath: currentPath

    signal pathChosen(string path)
    signal upRequested()
    signal copyPathRequested(string path)
    signal openTerminalRequested(string path)

    implicitWidth: 380
    implicitHeight: 34
    padding: 0

    readonly property var segments: buildSegments(currentPath)

    function buildSegments(path) {
        const normalized = path && path.length > 0 ? path : "/"
        const pieces = normalized.split("/").filter(function(entry) { return entry.length > 0 })
        const result = [{ title: "Macintosh HD", path: "/" }]
        let partial = ""
        for (let index = 0; index < pieces.length; ++index) {
            partial += "/" + pieces[index]
            result.push({ title: pieces[index], path: partial })
        }
        return result
    }

    function scrollToEnd() {
        breadcrumbFlick.contentX = Math.max(0, breadcrumbFlick.contentWidth - breadcrumbFlick.width)
    }

    function isContextMenuTrigger(mouse) {
        return mouse.button === Qt.RightButton
               || (mouse.button === Qt.LeftButton && (mouse.modifiers & Qt.ControlModifier))
    }

    function openContextMenu(path) {
        contextMenuPath = path
        copyPathMenu.popup()
    }

    background: Rectangle {
        radius: 10
        color: Qt.rgba(1.0, 1.0, 1.0, 0.76)
        border.color: "#E0E3EA"
    }

    contentItem: RowLayout {
        spacing: 0

        Item {
            Layout.preferredWidth: 30
            Layout.fillHeight: true

            MacSymbolIcon {
                anchors.centerIn: parent
                width: 14
                height: 14
                pointSize: 14
                weight: "medium"
                symbolName: control.currentPath === "/" ? "internaldrive" : "folder"
                tintColor: "#7F828B"
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                hoverEnabled: true
                onPressed: mouse => {
                    if (control.isContextMenuTrigger(mouse))
                        control.openContextMenu(control.currentPath)
                }
            }
        }

        Flickable {
            id: breadcrumbFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: breadcrumbRow.width
            contentHeight: height
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentWidth > width

            Component.onCompleted: Qt.callLater(control.scrollToEnd)
            onWidthChanged: Qt.callLater(control.scrollToEnd)
            onContentWidthChanged: Qt.callLater(control.scrollToEnd)

            Connections {
                target: control

                function onCurrentPathChanged() {
                    Qt.callLater(control.scrollToEnd)
                }
            }

            Row {
                id: breadcrumbRow
                height: breadcrumbFlick.height
                spacing: 0

                Repeater {
                    model: control.segments

                    delegate: Row {
                        id: crumbRow

                        required property var modelData
                        required property int index

                        height: breadcrumbFlick.height
                        spacing: 4

                        Item {
                            visible: index > 0
                            width: visible ? 12 : 0
                            height: parent.height

                            MacSymbolIcon {
                                anchors.centerIn: parent
                                width: 8
                                height: 8
                                pointSize: 8
                                weight: "semibold"
                                symbolName: "chevron.right"
                                tintColor: "#A7AAB3"
                            }
                        }

                        Rectangle {
                            height: 24
                            width: crumbLabel.implicitWidth + 14
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter
                            color: crumbArea.containsMouse
                                   ? Qt.rgba(0.955, 0.961, 0.976, 0.95)
                                   : "transparent"
                            border.color: "transparent"

                            Label {
                                id: crumbLabel
                                anchors.centerIn: parent
                                text: crumbRow.modelData.title
                                font.pixelSize: 12
                                font.weight: index === control.segments.length - 1 ? Font.DemiBold : Font.Medium
                                color: index === control.segments.length - 1 ? "#2B2C31" : "#666A73"
                            }

                            MouseArea {
                                id: crumbArea
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                hoverEnabled: true
                                onClicked: mouse => {
                                    if (control.isContextMenuTrigger(mouse))
                                        return
                                    control.pathChosen(crumbRow.modelData.path)
                                }
                                onPressed: mouse => {
                                    if (control.isContextMenuTrigger(mouse))
                                        control.openContextMenu(crumbRow.modelData.path)
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            color: "#E4E7ED"
        }

        Item {
            Layout.preferredWidth: 30
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 7
                color: upArea.pressed ? "#E7EAF0" : (upArea.containsMouse ? Qt.rgba(0.955, 0.961, 0.976, 0.95) : "transparent")
                visible: control.canGoUp
            }

            MacSymbolIcon {
                anchors.centerIn: parent
                width: 12
                height: 12
                pointSize: 12
                weight: "semibold"
                symbolName: "chevron.up"
                tintColor: control.canGoUp ? "#53565E" : "#B9BEC8"
            }

            MouseArea {
                id: upArea
                anchors.fill: parent
                enabled: control.canGoUp
                hoverEnabled: true
                onClicked: control.upRequested()
            }
        }
    }

    Menu {
        id: copyPathMenu
        popupType: Qt.platform.os === "osx" ? Popup.Native : (Qt.platform.pluginName !== "wayland" ? Popup.Window : Popup.Item)

        MenuItem {
            text: "复制完整路径"
            onTriggered: control.copyPathRequested(control.contextMenuPath)
        }

        MenuSeparator {
        }

        MenuItem {
            text: "在 Terminal 中打开"
            onTriggered: control.openTerminalRequested(control.contextMenuPath)
        }
    }
}

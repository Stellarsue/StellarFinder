pragma ComponentBehavior: Bound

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

    implicitWidth: 280
    implicitHeight: 28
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
        radius: 7
        color: Qt.rgba(control.palette.buttonText.r,
                       control.palette.buttonText.g,
                       control.palette.buttonText.b,
                       0.055)
        border.color: Qt.rgba(control.palette.buttonText.r,
                              control.palette.buttonText.g,
                              control.palette.buttonText.b,
                              0.09)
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
                tintColor: Qt.rgba(control.palette.buttonText.r,
                                   control.palette.buttonText.g,
                                   control.palette.buttonText.b,
                                   0.64)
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
                            visible: crumbRow.index > 0
                            width: visible ? 12 : 0
                            height: parent.height

                            MacSymbolIcon {
                                anchors.centerIn: parent
                                width: 8
                                height: 8
                                pointSize: 8
                                weight: "semibold"
                                symbolName: "chevron.right"
                                tintColor: Qt.rgba(control.palette.buttonText.r,
                                                   control.palette.buttonText.g,
                                                   control.palette.buttonText.b,
                                                   0.38)
                            }
                        }

                        Rectangle {
                            height: 22
                            width: crumbLabel.implicitWidth + 12
                            radius: 5
                            anchors.verticalCenter: parent.verticalCenter
                            color: crumbArea.containsMouse
                                   ? Qt.rgba(control.palette.buttonText.r,
                                             control.palette.buttonText.g,
                                             control.palette.buttonText.b,
                                             0.075)
                                   : "transparent"
                            border.color: "transparent"

                            Label {
                                id: crumbLabel
                                anchors.centerIn: parent
                                text: crumbRow.modelData.title
                                font.pixelSize: 11
                                font.weight: crumbRow.index === control.segments.length - 1 ? Font.DemiBold : Font.Medium
                                color: crumbRow.index === control.segments.length - 1
                                       ? control.palette.buttonText
                                       : Qt.rgba(control.palette.buttonText.r,
                                                 control.palette.buttonText.g,
                                                 control.palette.buttonText.b,
                                                 0.68)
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
            color: Qt.rgba(control.palette.buttonText.r,
                           control.palette.buttonText.g,
                           control.palette.buttonText.b,
                           0.12)
        }

        Item {
            Layout.preferredWidth: 30
            Layout.fillHeight: true

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 5
                color: upArea.pressed
                       ? Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                 control.palette.buttonText.b, 0.15)
                       : (upArea.containsMouse
                          ? Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                    control.palette.buttonText.b, 0.075)
                          : "transparent")
                visible: control.canGoUp
            }

            MacSymbolIcon {
                anchors.centerIn: parent
                width: 12
                height: 12
                pointSize: 12
                weight: "medium"
                symbolName: "arrow.up"
                tintColor: control.canGoUp
                           ? control.palette.buttonText
                           : Qt.rgba(control.palette.buttonText.r, control.palette.buttonText.g,
                                     control.palette.buttonText.b, 0.26)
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Control {
    id: control

    property string currentPath: "/"
    property bool canGoUp: currentPath !== "/"
    property string contextMenuPath: currentPath
    property bool embedded: false
    property bool editing: false

    signal pathChosen(string path)
    signal pathSubmitted(string path)
    signal upRequested()
    signal copyPathRequested(string path)
    signal openTerminalRequested(string path)

    implicitWidth: 300
    implicitHeight: 30
    padding: 0

    readonly property var segments: buildSegments(currentPath)
    readonly property bool compact: width < 300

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
               || (Qt.platform.os === "osx" && mouse.button === Qt.LeftButton
                   && (mouse.modifiers & Qt.MetaModifier) !== 0)
    }

    function openContextMenu(path) {
        contextMenuPath = path
        copyPathMenu.popup()
    }

    function beginEditing() {
        pathEditor.text = currentPath
        editing = true
        Qt.callLater(function() {
            if (!control.editing)
                return
            pathEditor.forceActiveFocus()
            pathEditor.selectAll()
        })
    }

    function cancelEditing() {
        editing = false
        pathEditor.text = currentPath
    }

    function commitEditing() {
        const path = pathEditor.text.trim()
        if (path.length === 0) {
            cancelEditing()
            return
        }
        editing = false
        pathSubmitted(path)
    }

    onCurrentPathChanged: {
        if (editing)
            cancelEditing()
    }

    background: Rectangle {
        radius: control.editing ? 6 : (control.embedded ? 0 : 8)
        color: control.editing
               ? control.palette.base
               : (control.embedded
               ? "transparent"
               : Qt.rgba(control.palette.buttonText.r,
                         control.palette.buttonText.g,
                         control.palette.buttonText.b,
                         0.045))
        border.width: control.editing ? 1 : (control.embedded ? 0 : 1)
        border.color: control.editing
                      ? control.palette.highlight
                      : (control.embedded
                      ? "transparent"
                      : Qt.rgba(control.palette.buttonText.r,
                                control.palette.buttonText.g,
                                control.palette.buttonText.b,
                                0.085))
    }

    contentItem: Item {
        RowLayout {
            anchors.fill: parent
            visible: !control.editing
            spacing: 0

        Item {
            visible: control.width >= 152
            Layout.preferredWidth: 30
            Layout.fillHeight: true

            MacSymbolIcon {
                anchors.centerIn: parent
                width: 16
                height: 16
                pointSize: 16
                weight: "regular"
                symbolName: "internaldrive"
                tintColor: Qt.rgba(control.palette.buttonText.r,
                                   control.palette.buttonText.g,
                                   control.palette.buttonText.b,
                                   0.64)
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                hoverEnabled: true
                ToolTip.visible: containsMouse
                ToolTip.text: Qt.platform.os === "osx" ? "编辑路径  ⌘L" : "编辑路径  Ctrl+L"
                ToolTip.delay: 500
                onClicked: mouse => {
                    if (!control.isContextMenuTrigger(mouse))
                        control.beginEditing()
                }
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
            contentWidth: Math.max(width, breadcrumbRow.width)
            contentHeight: height
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentWidth > width

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                preventStealing: false
                onClicked: control.beginEditing()
            }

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

                        visible: !(control.compact && control.segments.length > 1 && crumbRow.index === 0)
                        height: breadcrumbFlick.height
                        spacing: 4

                        Item {
                            visible: crumbRow.index > (control.compact ? 1 : 0)
                            width: visible ? 14 : 0
                            height: parent.height

                            MacSymbolIcon {
                                anchors.centerIn: parent
                                width: 9
                                height: 9
                                pointSize: 9
                                weight: "regular"
                                symbolName: "chevron.right"
                                tintColor: Qt.rgba(control.palette.buttonText.r,
                                                   control.palette.buttonText.g,
                                                   control.palette.buttonText.b,
                                                   0.38)
                            }
                        }

                        Rectangle {
                            height: 24
                            width: Math.min(crumbLabel.implicitWidth + 14, breadcrumbFlick.width)
                            radius: 6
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
                                width: Math.max(0, parent.width - 12)
                                text: crumbRow.modelData.title
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideMiddle
                                font.pixelSize: crumbRow.index === control.segments.length - 1 ? 15 : 12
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
                                ToolTip.visible: containsMouse && crumbLabel.truncated
                                ToolTip.text: crumbRow.modelData.title
                                ToolTip.delay: 500
                                onClicked: mouse => {
                                    if (control.isContextMenuTrigger(mouse))
                                        return
                                    if (crumbRow.index === control.segments.length - 1)
                                        control.beginEditing()
                                    else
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
            Layout.preferredHeight: 16
            Layout.alignment: Qt.AlignVCenter
            color: Qt.rgba(control.palette.buttonText.r,
                           control.palette.buttonText.g,
                           control.palette.buttonText.b,
                           0.10)
        }

        Item {
            Layout.preferredWidth: 32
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
                width: 13
                height: 13
                pointSize: 13
                weight: "semibold"
                symbolName: "chevron.up"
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

                ToolTip.visible: containsMouse
                ToolTip.text: "前往上层文件夹"
                ToolTip.delay: 500
            }
        }
        }

        TextField {
            id: pathEditor
            anchors.fill: parent
            anchors.margins: 1
            visible: control.editing
            selectByMouse: true
            persistentSelection: true
            leftPadding: 9
            rightPadding: 9
            verticalAlignment: TextInput.AlignVCenter
            font.pixelSize: 12
            color: control.palette.text
            selectionColor: control.palette.highlight
            selectedTextColor: control.palette.highlightedText
            placeholderText: "输入文件夹路径"
            inputMethodHints: Qt.ImhNoPredictiveText

            background: Item {
            }

            onAccepted: control.commitEditing()
            onActiveFocusChanged: {
                if (!activeFocus && control.editing) {
                    Qt.callLater(function() {
                        if (!pathEditor.activeFocus && control.editing)
                            control.cancelEditing()
                    })
                }
            }

            Keys.onEscapePressed: event => {
                control.cancelEditing()
                event.accepted = true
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

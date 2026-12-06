pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusScope {
    id: root

    property var browserModel: null
    property var selectedPaths: []
    property int currentIndex: -1
    property color backgroundColor: "#FFFFFF"
    property color chromeColor: "#F2F2F2"
    property color primaryTextColor: "#1F1F1F"
    property color secondaryTextColor: "#707070"
    property color tertiaryTextColor: "#989898"
    property color separatorColor: "#D1D1D1"
    property color accentColor: "#0A84FF"
    property color selectionColor: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.15)
    property color hoverColor: Qt.rgba(primaryTextColor.r, primaryTextColor.g, primaryTextColor.b, 0.06)
    property var dropValidator: null
    property var dropHandler: null

    signal entryClicked(int index, string path, var modifiers)
    signal entryDoubleClicked(int index)
    signal entryContextRequested(int index, string path, string name, bool isDir)
    signal entryDragRequested(int index, string path)
    signal entriesDropped(var urls, string targetPath)
    signal backgroundContextRequested()
    signal moveRequested(int delta, bool extendSelection)

    implicitWidth: 760
    implicitHeight: 520
    clip: true
    focus: true

    readonly property bool hasEntries: filmstrip.count > 0
    readonly property bool hasCurrentEntry: currentIndex >= 0 && currentIndex < filmstrip.count

    function pathIsSelected(path) {
        const selection = root.selectedPaths
        if (!selection)
            return false

        if (typeof selection.has === "function")
            return selection.has(path)
        if (typeof selection.contains === "function")
            return selection.contains(path)
        if (typeof selection.indexOf === "function")
            return selection.indexOf(path) >= 0

        return typeof selection === "object" && selection[path] === true
    }

    function isContextMenuTrigger(mouse) {
        return mouse.button === Qt.RightButton
               || (Qt.platform.os === "osx" && mouse.button === Qt.LeftButton
                   && (mouse.modifiers & Qt.MetaModifier) !== 0)
    }

    function canAcceptDrop(urls, targetPath) {
        return !root.dropValidator || root.dropValidator(urls, targetPath)
    }

    function handleDrop(urls, targetPath) {
        if (root.dropHandler)
            return root.dropHandler(urls, targetPath)
        root.entriesDropped(urls, targetPath)
        return true
    }

    function handleClick(index, path, name, isDir, mouse) {
        root.forceActiveFocus()
        if (root.isContextMenuTrigger(mouse)) {
            root.entryContextRequested(index, path, name, isDir)
            return
        }

        root.entryClicked(index, path, mouse.modifiers)
    }

    function revealCurrent() {
        if (!root.hasCurrentEntry)
            return

        previewPager.positionViewAtIndex(root.currentIndex, ListView.Center)
        filmstrip.positionViewAtIndex(root.currentIndex, ListView.Contain)
    }

    onCurrentIndexChanged: Qt.callLater(revealCurrent)
    onBrowserModelChanged: Qt.callLater(revealCurrent)
    Component.onCompleted: Qt.callLater(revealCurrent)

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right
                || (event.modifiers & ~Qt.ShiftModifier) !== 0)
            return

        const delta = event.key === Qt.Key_Left ? -1 : 1
        const extendSelection = (event.modifiers & Qt.ShiftModifier) !== 0
        root.moveRequested(delta, extendSelection)
        event.accepted = true
    }

    Rectangle {
        anchors.fill: parent
        color: root.backgroundColor
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            id: previewStage

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 250

            ListView {
                id: previewPager

                anchors.fill: parent
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                anchors.topMargin: 18
                anchors.bottomMargin: 18
                visible: root.hasCurrentEntry
                clip: true
                interactive: false
                orientation: ListView.Horizontal
                boundsBehavior: Flickable.StopAtBounds
                model: root.browserModel
                currentIndex: root.hasCurrentEntry ? root.currentIndex : -1
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: 0
                preferredHighlightEnd: width

                delegate: Item {
                    id: previewDelegate

                    required property int index
                    required property string name
                    required property string path
                    required property string modified
                    required property string sizeText
                    required property string kind
                    required property string iconSource
                    required property bool isDir

                    width: previewPager.width
                    height: previewPager.height

                    readonly property real previewExtent: Math.max(
                                                              112,
                                                              Math.min(224,
                                                                       Math.min(width - 80,
                                                                                height * 0.52)))

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: Math.min(parent.width - 44, 680)
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: previewDelegate.previewExtent
                            Layout.preferredHeight: previewDelegate.previewExtent
                            Layout.alignment: Qt.AlignHCenter
                            radius: 0
                            color: previewDelegate.isDir && previewDropArea.containsDrag
                                   ? root.selectionColor : "transparent"
                            border.width: previewDelegate.isDir && previewDropArea.containsDrag ? 2 : 0
                            border.color: previewDelegate.isDir && previewDropArea.containsDrag
                                          ? root.accentColor : "transparent"

                            Image {
                                anchors.centerIn: parent
                                width: parent.width * 0.78
                                height: parent.height * 0.78
                                source: previewDelegate.iconSource
                                sourceSize.width: Math.round(width)
                                sourceSize.height: Math.round(height)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }
                        }

                        Label {
                            Layout.fillWidth: true
                            Layout.maximumWidth: 620
                            Layout.alignment: Qt.AlignHCenter
                            text: previewDelegate.name
                            color: root.primaryTextColor
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.maximumWidth: parent.width
                            spacing: 22

                            ColumnLayout {
                                spacing: 2

                                Label {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "种类"
                                    color: root.tertiaryTextColor
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                Label {
                                    Layout.maximumWidth: 190
                                    text: previewDelegate.kind.length > 0 ? previewDelegate.kind : "-"
                                    color: root.secondaryTextColor
                                    font.pixelSize: 12
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 28
                                color: root.separatorColor
                            }

                            ColumnLayout {
                                spacing: 2

                                Label {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "大小"
                                    color: root.tertiaryTextColor
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                Label {
                                    text: previewDelegate.sizeText.length > 0 ? previewDelegate.sizeText : "-"
                                    color: root.secondaryTextColor
                                    font.pixelSize: 12
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 28
                                color: root.separatorColor
                            }

                            ColumnLayout {
                                spacing: 2

                                Label {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "修改时间"
                                    color: root.tertiaryTextColor
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                Label {
                                    text: previewDelegate.modified.length > 0 ? previewDelegate.modified : "-"
                                    color: root.secondaryTextColor
                                    font.pixelSize: 12
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => root.handleClick(previewDelegate.index,
                                                            previewDelegate.path,
                                                            previewDelegate.name,
                                                            previewDelegate.isDir,
                                                            mouse)
                        onDoubleClicked: mouse => {
                            if (mouse.button === Qt.LeftButton
                                    && !root.isContextMenuTrigger(mouse))
                                root.entryDoubleClicked(previewDelegate.index)
                        }
                    }

                    DragHandler {
                        target: null
                        acceptedButtons: Qt.LeftButton
                        onActiveChanged: {
                            if (active)
                                root.entryDragRequested(previewDelegate.index, previewDelegate.path)
                        }
                    }

                    DropArea {
                        id: previewDropArea
                        anchors.fill: parent
                        enabled: previewDelegate.isDir

                        onEntered: drag => {
                            if ((drag.supportedActions & Qt.CopyAction)
                                    && drag.hasUrls
                                    && root.canAcceptDrop(drag.urls, previewDelegate.path))
                                drag.accept(Qt.CopyAction)
                            else
                                drag.accepted = false
                        }
                        onDropped: drop => {
                            if (!(drop.supportedActions & Qt.CopyAction) || !drop.hasUrls) {
                                drop.accepted = false
                                return
                            }
                            if (!root.handleDrop(drop.urls, previewDelegate.path)) {
                                drop.accepted = false
                                return
                            }
                            drop.accept(Qt.CopyAction)
                        }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                visible: !root.hasCurrentEntry
                acceptedButtons: Qt.RightButton
                onClicked: root.backgroundContextRequested()
            }

            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - 48, 440)
                spacing: 12
                visible: root.hasEntries && !root.hasCurrentEntry

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 76
                    height: 76
                    radius: 22
                    color: root.hoverColor
                    border.color: "transparent"

                    MacSymbolIcon {
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        pointSize: 30
                        symbolName: "eye.slash"
                        tintColor: root.tertiaryTextColor
                    }
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "选择一个项目以预览"
                    color: root.primaryTextColor
                    font.pixelSize: 16
                    font.weight: Font.Medium
                }

                Label {
                    width: parent.width
                    text: "使用下方胶片条，或按左右方向键浏览。"
                    color: root.secondaryTextColor
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                }

            }
        }

        Rectangle {
            id: filmstripShell

            Layout.fillWidth: true
            Layout.preferredHeight: 112
            visible: root.hasEntries
            color: root.chromeColor

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 1
                color: root.separatorColor
            }

            ListView {
                id: filmstrip

                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                orientation: ListView.Horizontal
                spacing: 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.browserModel
                currentIndex: root.hasCurrentEntry ? root.currentIndex : -1

                onCountChanged: Qt.callLater(root.revealCurrent)

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: root.backgroundContextRequested()
                }

                delegate: Item {
                    id: thumbnailDelegate

                    required property int index
                    required property string name
                    required property string path
                    required property string iconSource
                    required property bool isDir

                    width: 94
                    height: filmstrip.height
                    z: 1

                    readonly property bool selected: root.pathIsSelected(path)
                    readonly property bool current: root.currentIndex === index
                    readonly property bool dropHovered: isDir && thumbnailDropArea.containsDrag

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 7
                        color: thumbnailDelegate.dropHovered || thumbnailDelegate.selected
                               ? root.selectionColor
                               : (thumbnailMouse.containsMouse ? root.hoverColor : "transparent")
                        border.width: thumbnailDelegate.dropHovered || thumbnailDelegate.current
                                      ? 2 : (thumbnailDelegate.selected ? 1 : 0)
                        border.color: thumbnailDelegate.dropHovered || thumbnailDelegate.current
                                      ? root.accentColor : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 6

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 64
                            height: 64
                            radius: 12
                            color: "transparent"
                            border.color: "transparent"

                            Image {
                                anchors.centerIn: parent
                                width: 48
                                height: 48
                                source: thumbnailDelegate.iconSource
                                sourceSize.width: 48
                                sourceSize.height: 48
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }
                        }

                        Label {
                            width: parent.width
                            text: thumbnailDelegate.name
                            color: root.primaryTextColor
                            font.pixelSize: 11
                            font.weight: thumbnailDelegate.current ? Font.DemiBold : Font.Medium
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideMiddle
                        }
                    }

                    MouseArea {
                        id: thumbnailMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => root.handleClick(thumbnailDelegate.index,
                                                            thumbnailDelegate.path,
                                                            thumbnailDelegate.name,
                                                            thumbnailDelegate.isDir,
                                                            mouse)
                        onDoubleClicked: mouse => {
                            if (mouse.button === Qt.LeftButton
                                    && !root.isContextMenuTrigger(mouse))
                                root.entryDoubleClicked(thumbnailDelegate.index)
                        }
                    }

                    DragHandler {
                        target: null
                        acceptedButtons: Qt.LeftButton
                        onActiveChanged: {
                            if (active)
                                root.entryDragRequested(thumbnailDelegate.index, thumbnailDelegate.path)
                        }
                    }

                    DropArea {
                        id: thumbnailDropArea
                        anchors.fill: parent
                        enabled: thumbnailDelegate.isDir

                        onEntered: drag => {
                            if ((drag.supportedActions & Qt.CopyAction)
                                    && drag.hasUrls
                                    && root.canAcceptDrop(drag.urls, thumbnailDelegate.path))
                                drag.accept(Qt.CopyAction)
                            else
                                drag.accepted = false
                        }
                        onDropped: drop => {
                            if (!(drop.supportedActions & Qt.CopyAction) || !drop.hasUrls) {
                                drop.accepted = false
                                return
                            }
                            if (!root.handleDrop(drop.urls, thumbnailDelegate.path)) {
                                drop.accepted = false
                                return
                            }
                            drop.accept(Qt.CopyAction)
                        }
                    }
                }

                ScrollBar.horizontal: ScrollBar {
                    policy: ScrollBar.AsNeeded
                }
            }
        }
    }
}

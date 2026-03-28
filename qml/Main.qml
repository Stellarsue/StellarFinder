import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import StellarFinder

ApplicationWindow {
    id: window

    width: 1160
    height: 720
    minimumWidth: 920
    minimumHeight: 580
    visible: true
    title: fileBrowser.currentFolderName
    color: "#F0F1F4"
    font.family: ".AppleSystemUIFont"

    property int selectedIndex: -1
    property string viewMode: "list"
    property real sidebarWidth: 220
    property int titlebarInset: Qt.platform.os === "osx" ? 82 : 18
    property color accentColor: "#0A84FF"
    property color accentFill: "#E8F2FF"
    property color accentBorder: "#D1E4FF"
    property color separatorColor: "#DEE0E6"
    property color hoverColor: Qt.rgba(0.953, 0.957, 0.972, 0.92)
    property color textPrimary: "#27272B"
    property color textSecondary: "#6E7078"
    property color textTertiary: "#9EA1A9"
    property color chromeFill: active ? "#F7F8FB" : "#FAFAFC"
    property color sidebarFill: active ? "#F4F5F8" : "#F7F8FA"
    property color sidebarSelectedFill: active ? "#E6F0FF" : "#EDF4FF"
    property color contentFill: "#FCFCFE"
    property string contextEntryPath: ""
    property string contextEntryName: ""
    property bool contextEntryIsDir: false
    property string contextMenuParentPath: ""

    function isContextMenuTrigger(mouse) {
        return mouse.button === Qt.RightButton
               || (mouse.button === Qt.LeftButton && (mouse.modifiers & Qt.ControlModifier))
    }

    function popupMenuAt(menu) {
        menu.popup()
    }

    function showOperationError(message) {
        if (!message || message.length === 0)
            return

        operationErrorDialog.messageText = message
        operationErrorDialog.open()
    }

    function runFileAction(success) {
        if (!success) {
            showOperationError(fileBrowser.lastErrorMessage || "操作失败。")
            return false
        }

        return true
    }

    function openEntryContextMenu(path, name, isDir, parentPath) {
        contextEntryPath = path
        contextEntryName = name
        contextEntryIsDir = isDir
        contextMenuParentPath = parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath
        popupMenuAt(entryContextMenu)
    }

    function openBackgroundContextMenu(parentPath) {
        contextEntryPath = ""
        contextEntryName = ""
        contextEntryIsDir = false
        contextMenuParentPath = parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath
        popupMenuAt(backgroundContextMenu)
    }

    function requestRename(path, name) {
        renameDialog.targetPath = path
        renameDialog.originalName = name
        renameField.text = name
        renameDialog.open()
    }

    function requestNewFolder(parentPath) {
        newFolderDialog.parentPath = parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath
        newFolderField.text = fileBrowser.suggestedFolderName(newFolderDialog.parentPath)
        newFolderDialog.open()
    }

    Component.onCompleted: {
        const availableWidth = Screen.desktopAvailableWidth || Screen.width
        const availableHeight = Screen.desktopAvailableHeight || Screen.height
        x = Math.max(0, Math.round((availableWidth - width) / 2))
        y = Math.max(24, Math.round((availableHeight - height) / 2))
    }

    header: Rectangle {
        height: 78
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop {
                position: 0.0
                color: window.active ? Qt.rgba(0.985, 0.986, 0.991, 0.78)
                                     : Qt.rgba(0.99, 0.99, 0.994, 0.9)
            }
            GradientStop {
                position: 1.0
                color: window.chromeFill
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: "#E1E3E8"
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: titlebarInset
            anchors.rightMargin: 18
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 12

            FinderNavigationControl {
                Layout.preferredWidth: 74
                Layout.preferredHeight: 30
                canGoBack: fileBrowser.canGoBack
                canGoForward: fileBrowser.canGoForward
                onBackRequested: fileBrowser.goBack()
                onForwardRequested: fileBrowser.goForward()
            }

            FinderBreadcrumbBar {
                Layout.fillWidth: true
                Layout.preferredWidth: 420
                Layout.maximumWidth: 560
                Layout.preferredHeight: 34
                currentPath: fileBrowser.currentPath
                canGoUp: fileBrowser.currentPath !== "/"
                onPathChosen: path => fileBrowser.setCurrentPath(path)
                onUpRequested: fileBrowser.goUp()
                onCopyPathRequested: path => window.runFileAction(fileBrowser.copyPathToClipboard(path))
                onOpenTerminalRequested: path => window.runFileAction(fileBrowser.openTerminalAtPath(path))
            }

            Item {
                Layout.fillWidth: true
            }

            FinderModeSwitcher {
                Layout.preferredWidth: 134
                Layout.preferredHeight: 30
                currentMode: window.viewMode
                onModeChosen: mode => window.viewMode = mode
            }

            Rectangle {
                Layout.preferredWidth: 214
                Layout.preferredHeight: 34
                radius: 10
                color: Qt.rgba(1.0, 1.0, 1.0, 0.74)
                border.color: "#E0E2E8"

                MacSymbolIcon {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    pointSize: 14
                    symbolName: "magnifyingglass"
                    tintColor: "#9699A1"
                }

                TextField {
                    id: searchField
                    anchors.fill: parent
                    leftPadding: 34
                    rightPadding: 12
                    placeholderText: "搜索"
                    color: textPrimary
                    font.pixelSize: 13
                    background: Rectangle {
                        color: "transparent"
                        border.color: "transparent"
                    }
                    onTextEdited: fileBrowser.filterText = text
                }
            }
        }
    }

    Connections {
        target: fileBrowser

        function onCurrentPathChanged() {
            window.selectedIndex = -1
        }

        function onFilterTextChanged() {
            if (!searchField.activeFocus && searchField.text !== fileBrowser.filterText)
                searchField.text = fileBrowser.filterText
        }

        function onItemCountChanged() {
            if (window.selectedIndex >= fileBrowser.itemCount)
                window.selectedIndex = -1
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            id: sidebarPane
            Layout.preferredWidth: window.sidebarWidth
            Layout.minimumWidth: window.sidebarWidth
            Layout.maximumWidth: window.sidebarWidth
            Layout.fillHeight: true
            clip: true

            Rectangle {
                anchors.fill: parent
                color: window.sidebarFill
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.35) }
                    GradientStop { position: 1.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.08) }
                }
            }

            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: "#D9DCE3"
            }

            ListView {
                id: sidebarView
                anchors.fill: parent
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                clip: true
                model: sidebarModel
                property string selectedSidebarPath: sidebarModel.selectedPathFor(fileBrowser.currentPath)
                spacing: 2
                section.property: "section"
                section.criteria: ViewSection.FullString
                currentIndex: -1

                section.delegate: Item {
                    width: sidebarView.width
                    height: 24

                    Label {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: section
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: "#9599A2"
                    }
                }

                delegate: Item {
                    id: sidebarDelegate
                    width: sidebarView.width
                    height: 33

                    required property string title
                    required property string path
                    required property string section
                    required property string symbolName

                    property bool active: sidebarView.selectedSidebarPath === path
                    property bool hovered: rowMouse.containsMouse

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        height: 29
                        radius: 8
                        color: active ? sidebarSelectedFill : (hovered ? hoverColor : "transparent")
                        border.color: active ? accentBorder : "transparent"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 8

                        MacSymbolIcon {
                            symbolName: sidebarDelegate.symbolName
                            pointSize: 15
                            width: 18
                            height: 16
                            Layout.minimumWidth: 18
                            Layout.preferredWidth: 18
                            Layout.alignment: Qt.AlignVCenter
                            weight: "medium"
                            tintColor: active
                                       ? accentColor
                                       : (sidebarDelegate.section === "位置" ? "#848892" : "#2B8BFF")
                        }

                        Label {
                            text: title
                            color: active ? "#1758B0" : "#373A40"
                            font.pixelSize: 13
                            font.weight: active ? Font.DemiBold : Font.Medium
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: fileBrowser.setCurrentPath(path)
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }
        }

        Rectangle {
            id: contentPane
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: window.contentFill

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? 34 : 0
                    visible: window.viewMode === "list"
                    color: Qt.rgba(0.981, 0.983, 0.988, 0.88)
                    border.color: "#E9EBF0"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        spacing: 14

                        Label {
                            text: "名称"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: textSecondary
                            Layout.fillWidth: true
                        }

                        Label {
                            text: "修改日期"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: textSecondary
                            Layout.preferredWidth: 174
                        }

                        Label {
                            text: "大小"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: textSecondary
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 92
                        }

                        Label {
                            text: "种类"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: textSecondary
                            Layout.preferredWidth: 146
                        }
                    }
                }

                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: window.viewMode === "columns"
                                     ? columnViewComponent
                                     : ((window.viewMode === "grid" || window.viewMode === "gallery")
                                        ? gridViewComponent
                                        : listViewComponent)
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    color: Qt.rgba(0.981, 0.983, 0.988, 0.88)
                    border.color: "#E9EBF0"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22

                        Label {
                            text: fileBrowser.itemCount + " 个项目"
                            font.pixelSize: 11
                            color: textSecondary
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Label {
                            text: fileBrowser.currentPath
                            font.pixelSize: 11
                            color: textTertiary
                            elide: Text.ElideMiddle
                            Layout.maximumWidth: 420
                        }
                    }
                }
            }
        }
    }

    Menu {
        id: entryContextMenu
        popupType: Qt.platform.os === "osx" ? Popup.Native : (Qt.platform.pluginName !== "wayland" ? Popup.Window : Popup.Item)

        MenuItem {
            text: "打开"
            onTriggered: window.runFileAction(fileBrowser.openPath(window.contextEntryPath))
        }

        MenuSeparator {
        }

        MenuItem {
            text: "复制完整路径"
            onTriggered: window.runFileAction(fileBrowser.copyPathToClipboard(window.contextEntryPath))
        }

        MenuItem {
            text: "重命名…"
            onTriggered: window.requestRename(window.contextEntryPath, window.contextEntryName)
        }

        MenuItem {
            text: "移到废纸篓"
            onTriggered: {
                if (window.runFileAction(fileBrowser.moveEntryToTrash(window.contextEntryPath)))
                    window.selectedIndex = -1
            }
        }

        MenuSeparator {
        }

        MenuItem {
            text: "在 Terminal 中打开"
            onTriggered: window.runFileAction(fileBrowser.openTerminalAtPath(window.contextMenuParentPath))
        }

        MenuItem {
            text: "新建文件夹…"
            onTriggered: window.requestNewFolder(window.contextMenuParentPath)
        }

        MenuSeparator {
        }

        MenuItem {
            text: "刷新"
            onTriggered: fileBrowser.refresh()
        }
    }

    Menu {
        id: backgroundContextMenu
        popupType: Qt.platform.os === "osx" ? Popup.Native : (Qt.platform.pluginName !== "wayland" ? Popup.Window : Popup.Item)

        MenuItem {
            text: "在 Terminal 中打开"
            onTriggered: window.runFileAction(fileBrowser.openTerminalAtPath(window.contextMenuParentPath))
        }

        MenuItem {
            text: "新建文件夹…"
            onTriggered: window.requestNewFolder(window.contextMenuParentPath)
        }

        MenuItem {
            text: "复制当前目录路径"
            onTriggered: window.runFileAction(fileBrowser.copyPathToClipboard(window.contextMenuParentPath))
        }

        MenuSeparator {
        }

        MenuItem {
            text: "刷新"
            onTriggered: fileBrowser.refresh()
        }
    }

    Dialog {
        id: renameDialog

        property string targetPath: ""
        property string originalName: ""

        modal: true
        width: 368
        padding: 18
        title: "重命名"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        function submit() {
            if (window.runFileAction(fileBrowser.renameEntry(targetPath, renameField.text))) {
                window.selectedIndex = -1
                close()
            }
        }

        onOpened: {
            renameField.forceActiveFocus()
            renameField.selectAll()
        }

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                Layout.fillWidth: true
                text: renameDialog.originalName.length > 0
                      ? "输入“" + renameDialog.originalName + "”的新名称。"
                      : "输入新的名称。"
                wrapMode: Text.Wrap
                color: window.textSecondary
                font.pixelSize: 12
            }

            TextField {
                id: renameField
                Layout.fillWidth: true
                font.pixelSize: 13
                selectByMouse: true
                onAccepted: renameDialog.submit()
            }
        }

        footer: DialogButtonBox {
            standardButtons: DialogButtonBox.Ok | DialogButtonBox.Cancel

            onAccepted: renameDialog.submit()
            onRejected: renameDialog.close()
        }
    }

    Dialog {
        id: newFolderDialog

        property string parentPath: ""

        modal: true
        width: 384
        padding: 18
        title: "新建文件夹"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        function submit() {
            if (window.runFileAction(fileBrowser.createFolder(parentPath, newFolderField.text))) {
                window.selectedIndex = -1
                close()
            }
        }

        onOpened: {
            newFolderField.forceActiveFocus()
            newFolderField.selectAll()
        }

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                Layout.fillWidth: true
                text: "在当前目录中创建一个新的文件夹。"
                wrapMode: Text.Wrap
                color: window.textSecondary
                font.pixelSize: 12
            }

            TextField {
                id: newFolderField
                Layout.fillWidth: true
                font.pixelSize: 13
                selectByMouse: true
                onAccepted: newFolderDialog.submit()
            }
        }

        footer: DialogButtonBox {
            standardButtons: DialogButtonBox.Ok | DialogButtonBox.Cancel

            onAccepted: newFolderDialog.submit()
            onRejected: newFolderDialog.close()
        }
    }

    Dialog {
        id: operationErrorDialog

        property string messageText: ""

        modal: true
        width: 380
        padding: 18
        title: "操作失败"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        contentItem: Label {
            width: parent ? parent.width : undefined
            text: operationErrorDialog.messageText
            wrapMode: Text.Wrap
            color: window.textPrimary
            font.pixelSize: 13
        }

        footer: DialogButtonBox {
            standardButtons: DialogButtonBox.Ok
            onAccepted: operationErrorDialog.close()
        }
    }

    Component {
        id: listViewComponent

        Item {
            ListView {
                id: fileList
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 8
                anchors.bottomMargin: 12
                clip: true
                spacing: 1
                model: fileBrowser

                delegate: Item {
                    width: fileList.width
                    height: 40

                    required property int index
                    required property string name
                    required property string path
                    required property string modified
                    required property string sizeText
                    required property string kind
                    required property string iconSource
                    required property bool isDir

                    property bool selected: window.selectedIndex === index
                    property bool contextSelected: entryContextMenu.opened && window.contextEntryPath === path
                    property bool hovered: listMouse.containsMouse

                    Rectangle {
                        anchors.fill: parent
                        radius: 9
                        color: (selected || contextSelected) ? accentFill : (hovered ? "#F7F8FB" : "transparent")
                        border.color: (selected || contextSelected) ? accentBorder : "transparent"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 14
                        spacing: 10

                        RowLayout {
                            spacing: 10
                            Layout.fillWidth: true

                            Image {
                                source: iconSource
                                sourceSize.width: 20
                                sourceSize.height: 20
                                width: 20
                                height: 20
                                fillMode: Image.PreserveAspectFit
                            }

                            Label {
                                text: name
                                font.pixelSize: 13
                                font.weight: isDir ? Font.DemiBold : Font.Medium
                                color: textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Label {
                            text: modified
                            font.pixelSize: 12
                            color: textSecondary
                            Layout.preferredWidth: 174
                            elide: Text.ElideRight
                        }

                        Label {
                            text: sizeText
                            font.pixelSize: 12
                            color: textSecondary
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: 92
                        }

                        Label {
                            text: kind
                            font.pixelSize: 12
                            color: textSecondary
                            Layout.preferredWidth: 146
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        visible: !selected && !contextSelected && index < fileBrowser.itemCount - 1
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 42
                        anchors.bottom: parent.bottom
                        height: 1
                        color: "#F0F0F3"
                    }

                    MouseArea {
                        id: listMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            window.selectedIndex = index
                            if (window.isContextMenuTrigger(mouse)) {
                                window.openEntryContextMenu(path,
                                                            name,
                                                            isDir,
                                                            fileBrowser.currentPath)
                            }
                        }
                        onDoubleClicked: {
                            window.selectedIndex = index
                            fileBrowser.openEntry(index)
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: eventPoint => {
                        const position = eventPoint.position
                        if (fileList.indexAt(position.x, position.y) < 0)
                            window.openBackgroundContextMenu(fileBrowser.currentPath)
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: fileBrowser.itemCount === 0

                Rectangle {
                    width: 64
                    height: 64
                    radius: 20
                    color: "#F4F5F8"
                    anchors.horizontalCenter: parent.horizontalCenter

                    MacSymbolIcon {
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        pointSize: 24
                        symbolName: fileBrowser.filterText.length > 0 ? "magnifyingglass" : "folder"
                        tintColor: "#A5A8B0"
                    }
                }

                Label {
                    text: fileBrowser.filterText.length > 0 ? "没有匹配的文件" : "此文件夹为空"
                    font.pixelSize: 16
                    color: "#4C4D55"
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                Label {
                    text: fileBrowser.filterText.length > 0 ? "试试更短的关键词，或切换目录后再搜索。" : "当前目录下暂时没有可显示的项目。"
                    font.pixelSize: 12
                    color: "#8E9098"
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }

    Component {
        id: columnViewComponent

        Item {
            RowLayout {
                anchors.fill: parent
                spacing: 0

                Flickable {
                    id: columnFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: columnRow.width
                    contentHeight: height

                    Connections {
                        target: columnBrowser

                        function onColumnsChanged() {
                            Qt.callLater(function() {
                                columnFlick.contentX = Math.max(0,
                                                                columnFlick.contentWidth - columnFlick.width)
                            })
                        }
                    }

                    Row {
                        id: columnRow
                        height: columnFlick.height
                        spacing: 0

                        Repeater {
                            model: columnBrowser.columns

                            delegate: Rectangle {
                                id: columnShell

                                required property var modelData

                                width: 220
                                height: columnFlick.height
                                color: index % 2 === 0
                                       ? Qt.rgba(0.991, 0.992, 0.996, 0.82)
                                       : Qt.rgba(0.982, 0.984, 0.99, 0.78)

                                Rectangle {
                                    anchors.right: parent.right
                                    width: 1
                                    height: parent.height
                                    color: "#E8EAF0"
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 32
                                        color: Qt.rgba(1.0, 1.0, 1.0, 0.34)
                                        border.color: "#ECEEF3"

                                        Label {
                                            anchors.fill: parent
                                            anchors.leftMargin: 14
                                            anchors.rightMargin: 14
                                            verticalAlignment: Text.AlignVCenter
                                            text: columnShell.modelData.title
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            color: textSecondary
                                            elide: Text.ElideRight
                                        }
                                    }

                                    ListView {
                                        id: columnList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.leftMargin: 6
                                        Layout.rightMargin: 6
                                        Layout.topMargin: 6
                                        Layout.bottomMargin: 8
                                        clip: true
                                        spacing: 2
                                        model: columnShell.modelData.items

                                        delegate: Item {
                                            id: itemDelegate

                                            required property var modelData

                                            width: columnList.width
                                            height: 30

                                            property bool selected: columnShell.modelData.selectedPath === modelData.path
                                            property bool contextSelected: entryContextMenu.opened
                                                                           && window.contextEntryPath === itemDelegate.modelData.path
                                            property bool effectiveSelected: selected || contextSelected
                                            property bool hovered: columnMouse.containsMouse

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 8
                                                color: effectiveSelected ? accentFill : (hovered ? "#F2F4F9" : "transparent")
                                                border.color: effectiveSelected ? accentBorder : "transparent"
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 8
                                                spacing: 8

                                                Image {
                                                    source: itemDelegate.modelData.iconSource
                                                    sourceSize.width: 16
                                                    sourceSize.height: 16
                                                    width: 16
                                                    height: 16
                                                    fillMode: Image.PreserveAspectFit
                                                }

                                                Label {
                                                    text: itemDelegate.modelData.name
                                                    font.pixelSize: 12
                                                    font.weight: effectiveSelected ? Font.DemiBold : Font.Medium
                                                    color: effectiveSelected ? "#1758B0" : textPrimary
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                MacSymbolIcon {
                                                    visible: itemDelegate.modelData.isDir
                                                    width: 10
                                                    height: 10
                                                    pointSize: 10
                                                    weight: "semibold"
                                                    symbolName: "chevron.right"
                                                    tintColor: effectiveSelected ? accentColor : "#9A9DA5"
                                                }
                                            }

                                            MouseArea {
                                                id: columnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                onClicked: mouse => {
                                                    if (window.isContextMenuTrigger(mouse)) {
                                                        window.openEntryContextMenu(itemDelegate.modelData.path,
                                                                                    itemDelegate.modelData.name,
                                                                                    itemDelegate.modelData.isDir,
                                                                                    columnShell.modelData.directoryPath)
                                                        return
                                                    }

                                                    columnBrowser.activateEntry(itemDelegate.modelData.path,
                                                                                itemDelegate.modelData.isDir)
                                                }
                                                onDoubleClicked: columnBrowser.openEntry(itemDelegate.modelData.path,
                                                                                        itemDelegate.modelData.isDir)
                                            }
                                        }

                                        TapHandler {
                                            acceptedButtons: Qt.RightButton
                                            onTapped: eventPoint => {
                                                const position = eventPoint.position
                                                if (columnList.indexAt(position.x, position.y) < 0)
                                                    window.openBackgroundContextMenu(columnShell.modelData.directoryPath)
                                            }
                                        }

                                        ScrollBar.vertical: ScrollBar {
                                        }
                                    }
                                }
                            }
                        }
                    }

                    ScrollBar.horizontal: ScrollBar {
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 232
                    Layout.minimumWidth: 200
                    Layout.fillHeight: true
                    color: Qt.rgba(0.985, 0.987, 0.992, 0.9)

                    Rectangle {
                        anchors.left: parent.left
                        width: 1
                        height: parent.height
                        color: "#E4E7ED"
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Rectangle {
                            width: 96
                            height: 96
                            radius: 24
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#ECEEF3"
                            anchors.horizontalCenter: parent.horizontalCenter

                            Image {
                                anchors.centerIn: parent
                                width: 52
                                height: 52
                                source: columnBrowser.previewItem.iconSource || ""
                                sourceSize.width: 52
                                sourceSize.height: 52
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        Label {
                            width: parent.width
                            text: columnBrowser.previewItem.name || fileBrowser.currentFolderName
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                            color: textPrimary
                        }

                        Label {
                            width: parent.width
                            text: columnBrowser.previewItem.caption || ""
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 12
                            color: textSecondary
                            visible: text.length > 0
                        }

                        Rectangle {
                            width: parent.width
                            height: 1
                            color: "#EAECF1"
                        }

                        Column {
                            width: parent.width
                            spacing: 10

                            Label {
                                width: parent.width
                                text: "种类"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: textTertiary
                            }

                            Label {
                                width: parent.width
                                text: columnBrowser.previewItem.kind || "-"
                                font.pixelSize: 12
                                color: textPrimary
                                wrapMode: Text.Wrap
                            }

                            Label {
                                width: parent.width
                                text: "修改时间"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: textTertiary
                            }

                            Label {
                                width: parent.width
                                text: columnBrowser.previewItem.modified || "-"
                                font.pixelSize: 12
                                color: textPrimary
                                wrapMode: Text.Wrap
                            }

                            Label {
                                width: parent.width
                                text: "位置"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: textTertiary
                            }

                            Label {
                                width: parent.width
                                text: columnBrowser.previewItem.path || fileBrowser.currentPath
                                font.pixelSize: 12
                                color: textPrimary
                                wrapMode: Text.WrapAnywhere
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: gridViewComponent

        Item {
            GridView {
                id: gridView
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 14
                anchors.bottomMargin: 18
                model: fileBrowser
                cellWidth: 122
                cellHeight: 106
                clip: true

                delegate: Item {
                    width: gridView.cellWidth
                    height: gridView.cellHeight

                    required property int index
                    required property string name
                    required property string path
                    required property string iconSource
                    required property bool isDir

                    property bool selected: window.selectedIndex === index
                    property bool contextSelected: entryContextMenu.opened && window.contextEntryPath === path
                    property bool hovered: gridMouse.containsMouse

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 6
                        radius: 16
                        color: (selected || contextSelected) ? accentFill : (hovered ? "#F7F8FB" : "transparent")
                        border.color: (selected || contextSelected) ? accentBorder : "transparent"
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 22
                        spacing: 10

                        Rectangle {
                            width: 68
                            height: 68
                            radius: 18
                            color: isDir ? "#F4F5F8" : "#F7F8FB"
                            anchors.horizontalCenter: parent.horizontalCenter

                            Image {
                                anchors.centerIn: parent
                                source: iconSource
                                sourceSize.width: 40
                                sourceSize.height: 40
                                width: 40
                                height: 40
                                fillMode: Image.PreserveAspectFit
                            }
                        }

                        Label {
                            width: parent.width
                            text: name
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            color: textPrimary
                            font.pixelSize: 12
                            font.weight: isDir ? Font.DemiBold : Font.Medium
                        }
                    }

                    MouseArea {
                        id: gridMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            window.selectedIndex = index
                            if (window.isContextMenuTrigger(mouse)) {
                                window.openEntryContextMenu(path,
                                                            name,
                                                            isDir,
                                                            fileBrowser.currentPath)
                            }
                        }
                        onDoubleClicked: {
                            window.selectedIndex = index
                            fileBrowser.openEntry(index)
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: eventPoint => {
                        const position = eventPoint.position
                        if (gridView.indexAt(position.x, position.y) < 0)
                            window.openBackgroundContextMenu(fileBrowser.currentPath)
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: fileBrowser.itemCount === 0

                Rectangle {
                    width: 64
                    height: 64
                    radius: 20
                    color: "#F4F5F8"
                    anchors.horizontalCenter: parent.horizontalCenter

                    MacSymbolIcon {
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        pointSize: 24
                        symbolName: fileBrowser.filterText.length > 0 ? "magnifyingglass" : "square.grid.2x2"
                        tintColor: "#A5A8B0"
                    }
                }

                Label {
                    text: fileBrowser.filterText.length > 0 ? "没有匹配的项目" : "此视图中没有项目"
                    font.pixelSize: 16
                    color: "#4C4D55"
                    horizontalAlignment: Text.AlignHCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }
}

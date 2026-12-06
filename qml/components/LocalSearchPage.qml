pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts

FocusScope {
    id: root

    required property var indexManager
    required property var quickSearchManager
    required property var browser
    required property color accentColor
    required property color selectionColor
    required property color primaryTextColor
    required property color secondaryTextColor
    required property color separatorColor
    required property color hoverColor
    required property color errorColor
    property bool semantic: false
    property string initialQuery: ""
    property string initialSort: "relevance"

    signal queryEdited(string query)
    signal sortEdited(string sortKey)
    signal directoryOpened()
    signal relationRequested(string path)
    signal operationError(string message)

    readonly property string query: searchField.text.trim().replace(/\s+/g, " ")
    readonly property string submittedQuery: semantic ? indexManager.semanticQuery : quickSearchManager.everythingQuery
    readonly property bool queryIsValid: semantic ? query.length > 0 : Array.from(query).length >= 2
    readonly property bool currentQuery: queryIsValid && query === submittedQuery
    readonly property bool busy: semantic ? currentQuery && indexManager.semanticSearching
                                         : debounce.running || quickSearchManager.everythingSearching
    readonly property string searchError: !currentQuery || busy ? "" : (semantic ? indexManager.semanticSearchError
                                                                                 : quickSearchManager.everythingErrorMessage)
    readonly property bool scanBusy: indexManager.scanning || indexManager.indexing
    readonly property string folderToScan: browser.currentPath === indexManager.fullScanRoot
                                           ? indexManager.homeDirectory : browser.currentPath
    readonly property string scanActionText: (semantic ? "分析" : "扫描")
                                              + (browser.currentPath === folderToScan ? "当前文件夹" : "主目录")
    readonly property bool needsIndex: semantic ? indexManager.indexedFileCount === 0
                                                : (currentQuery && !busy
                                                   ? quickSearchManager.indexedFilesEmpty
                                                   : !indexManager.hasScanResults)
    readonly property var rows: currentQuery && !busy && searchError.length === 0
                                ? (semantic ? indexManager.semanticResults : quickSearchManager.everythingResults)
                                : []
    readonly property var selectedItem: rows[results.currentIndex] || null
    readonly property bool hasNextPage: !semantic && !busy && currentQuery && searchError.length === 0
                                        && quickSearchManager.indexedFilesHaveNextPage
    readonly property var sortOptions: [
        { label: "相关度", value: "relevance" },
        { label: "名称", value: "name" },
        { label: "修改时间", value: "modified" },
        { label: "文件大小", value: "size" }
    ]
    property int page: 0
    property string sortKey: "relevance"
    property var contextItem: null

    Component.onCompleted: {
        searchField.text = initialQuery
        sortKey = initialSort
        if (!semantic && queryIsValid)
            submit()
        searchField.forceActiveFocus()
    }

    function updateQuery(text) {
        queryEdited(text)
        if (query.length === 0) {
            debounce.stop()
            submit()
        } else if (!semantic) {
            debounce.stop()
            quickSearchManager.cancelEverythingSearch()
            page = 0
            if (queryIsValid)
                debounce.restart()
        }
    }

    function submit() {
        debounce.stop()
        page = 0
        results.currentIndex = -1
        results.positionViewAtBeginning()
        if (semantic) {
            indexManager.searchSemanticInBackground(query)
        } else if (queryIsValid) {
            requestPage(0)
        } else {
            quickSearchManager.clearEverythingSearch()
        }
    }

    function requestPage(requestedPage) {
        page = requestedPage
        results.currentIndex = -1
        results.positionViewAtBeginning()
        quickSearchManager.searchIndexedFiles(query, "file", sortKey, page, 100)
    }

    function focusResults() {
        if (results.count === 0)
            return
        if (results.currentIndex < 0)
            results.currentIndex = 0
        results.forceActiveFocus()
    }

    function scanFolder() {
        if (semantic)
            indexManager.startScan(folderToScan)
        else
            indexManager.scanFileNames(folderToScan)
        if (!indexManager.scanning && !indexManager.indexing && indexManager.lastErrorMessage.length > 0)
            operationError(indexManager.lastErrorMessage)
    }

    function runAction(success) {
        if (!success)
            operationError(browser.lastErrorMessage || "无法完成此操作。")
        return success
    }

    function openItem(item) {
        if (item)
            runAction(browser.openPath(item.path))
    }

    function revealItem(item) {
        if (item)
            runAction(browser.revealInFinder(item.path))
    }

    function displayPath(path) {
        const home = indexManager.homeDirectory
        return path === home || path.startsWith(home + "/") ? "~" + path.slice(home.length) : path
    }

    function emptyTitle() {
        if (busy)
            return "正在搜索…"
        if (searchError.length > 0)
            return "搜索遇到问题"
        if (needsIndex)
            return scanBusy ? "正在建立索引…" : (semantic ? "建立智能索引" : "建立文件清单")
        if (query.length === 0)
            return semantic ? "输入你记得的线索" : "输入文件名"
        if (!queryIsValid)
            return "至少输入两个字符"
        if (!currentQuery)
            return "按回车开始搜索"
        return "没有匹配的文件"
    }

    function emptyDetail() {
        if (busy)
            return ""
        if (searchError.length > 0)
            return searchError
        if (needsIndex) {
            if (scanBusy)
                return indexManager.statusText
            if (indexManager.lastErrorMessage.length > 0)
                return indexManager.lastErrorMessage
            return semantic ? "分析文件夹后，可以按名称、路径、修改时间和已提取的正文搜索。"
                            : "扫描文件夹后，可以按文件名或扩展名快速查找。"
        }
        if (query.length === 0)
            return semantic ? "例如「上周修改的报价单」或「会议纪要」。" : "例如「合同 .pdf」。多个关键词需同时出现在文件名中。"
        if (currentQuery && queryIsValid)
            return semantic ? "试试更短的关键词，或放宽时间范围。" : "检查拼写，或减少关键词。"
        return ""
    }

    Timer {
        id: debounce
        interval: 220
        onTriggered: root.submit()
    }

    Connections {
        target: root.indexManager
        enabled: !root.semantic
        function onScanningChanged() {
            if (!root.indexManager.scanning && root.queryIsValid)
                Qt.callLater(root.submit)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: 20
            spacing: 10

            RowLayout {
                Layout.fillWidth: true

                Label {
                    Layout.fillWidth: true
                    text: root.semantic ? "智能搜索" : "文件快搜"
                    font.pixelSize: 24
                    font.weight: Font.DemiBold
                    color: root.primaryTextColor
                }

                SettingsButton {
                    visible: !root.needsIndex
                    enabled: !root.scanBusy
                    text: root.scanBusy ? "正在更新…" : root.scanActionText
                    onClicked: root.scanFolder()
                }
            }

            Label {
                Layout.fillWidth: true
                text: root.semantic ? "按名称、路径、修改时间和已提取的正文搜索"
                                    : "在本地文件清单中按名称和扩展名查找"
                font.pixelSize: 13
                color: root.secondaryTextColor
                wrapMode: Text.Wrap
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 8

                FinderSearchField {
                    id: searchField
                    objectName: root.semantic ? "semanticQueryField" : "localFileQueryField"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    font.pixelSize: 14
                    placeholderText: root.semantic ? "例如：上周修改的报价单" : "搜索文件名或扩展名"
                    onTextEdited: root.updateQuery(text)
                    onAccepted: root.submit()
                    onClearButtonPressed: root.updateQuery("")
                    onSearchButtonPressed: root.submit()
                    Keys.onDownPressed: event => {
                        if (!inputMethodComposing && root.rows.length > 0)
                            root.focusResults()
                        else
                            event.accepted = false
                    }
                    Keys.onEscapePressed: event => {
                        if (!inputMethodComposing && text.length > 0)
                            clearSearchText()
                        else
                            event.accepted = false
                    }
                }

                SettingsButton {
                    visible: root.semantic
                    enabled: root.queryIsValid && !root.busy
                    Layout.preferredHeight: 36
                    text: "搜索"
                    prominent: true
                    accentColor: root.accentColor
                    textColor: Application.styleHints.colorScheme === Qt.Dark ? "#101216" : "#FFFFFF"
                    onClicked: root.submit()
                }

                SettingsComboBox {
                    objectName: "localFileSearchSort"
                    visible: !root.semantic
                    Layout.preferredWidth: 110
                    Layout.preferredHeight: 36
                    textRole: "label"
                    valueRole: "value"
                    currentIndex: root.sortOptions.findIndex(option => option.value === root.sortKey)
                    model: root.sortOptions
                    Accessible.name: "结果排序"
                    onActivated: index => {
                        root.sortKey = root.sortOptions[index].value
                        root.sortEdited(root.sortKey)
                        root.submit()
                    }
                }
            }

            Flow {
                visible: root.semantic && root.indexManager.indexedFileCount > 0
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: ["最近 7 天修改的文件", "上月的报价", "会议纪要"]
                    delegate: Basic.Button {
                        id: suggestion
                        required property string modelData
                        text: modelData
                        implicitHeight: 28
                        horizontalPadding: 10
                        onClicked: {
                            searchField.text = modelData
                            root.queryEdited(modelData)
                            root.submit()
                        }
                        background: Rectangle {
                            radius: 8
                            color: suggestion.hovered || suggestion.visualFocus ? root.selectionColor : root.hoverColor
                        }
                        contentItem: Label {
                            text: suggestion.text
                            font.pixelSize: 12
                            color: root.accentColor
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.separatorColor
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: results
                objectName: root.semantic ? "semanticSearchResults" : "localFileSearchResults"
                anchors.fill: parent
                anchors.margins: 10
                model: root.rows
                visible: count > 0
                clip: true
                currentIndex: -1
                reuseItems: true
                activeFocusOnTab: visible
                keyNavigationEnabled: true
                boundsBehavior: Flickable.StopAtBounds
                Accessible.role: Accessible.List
                Accessible.name: "搜索结果"

                onModelChanged: currentIndex = -1

                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)
                        return
                    if (event.modifiers & Qt.ControlModifier)
                        root.revealItem(root.selectedItem)
                    else
                        root.openItem(root.selectedItem)
                    event.accepted = true
                }
                Keys.onEscapePressed: searchField.forceActiveFocus()

                delegate: Item {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property bool selected: results.currentIndex === index
                    width: ListView.view.width
                    height: entryLayout.implicitHeight + 20
                    Accessible.role: Accessible.ListItem
                    Accessible.name: modelData.name + "，" + modelData.directoryPath
                    Accessible.selected: selected
                    Accessible.onPressAction: select()

                    function select() {
                        results.currentIndex = index
                        results.forceActiveFocus()
                    }

                    HoverHandler { id: hover }
                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: 10
                        color: entry.selected ? root.selectionColor : (hover.hovered ? root.hoverColor : "transparent")
                    }

                    Rectangle {
                        visible: !entry.selected && !hover.hovered && entry.index < results.count - 1
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 50
                        anchors.rightMargin: 10
                        height: 1
                        color: root.separatorColor
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            entry.select()
                            if (mouse.button === Qt.RightButton
                                    || (Qt.platform.os === "osx" && (mouse.modifiers & Qt.MetaModifier))) {
                                root.contextItem = entry.modelData
                                resultMenu.popup()
                            }
                        }
                        onDoubleClicked: mouse => {
                            if (mouse.button === Qt.LeftButton
                                    && !(Qt.platform.os === "osx" && (mouse.modifiers & Qt.MetaModifier)))
                                root.openItem(entry.modelData)
                        }
                    }

                    RowLayout {
                        id: entryLayout
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            sourceSize.width: 56
                            sourceSize.height: 56
                            fillMode: Image.PreserveAspectFit
                            source: "image://fileicons/" + encodeURIComponent(entry.modelData.path)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Label {
                                Layout.fillWidth: true
                                text: entry.modelData.name
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: entry.selected ? root.accentColor : root.primaryTextColor
                            }

                            Label {
                                Layout.fillWidth: true
                                text: root.displayPath(entry.modelData.directoryPath)
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                font.pixelSize: 11
                                color: root.secondaryTextColor
                            }

                            Label {
                                visible: root.semantic && text.length > 0
                                Layout.fillWidth: true
                                text: root.semantic ? entry.modelData.preview : ""
                                textFormat: Text.PlainText
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.pixelSize: 12
                                color: root.secondaryTextColor
                            }

                            Label {
                                visible: root.semantic && root.width < 590 && text.length > 0
                                Layout.fillWidth: true
                                text: root.semantic ? entry.modelData.matchReason : ""
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.pixelSize: 11
                                color: root.accentColor
                            }
                        }

                        Label {
                            visible: root.width >= 590 && text.length > 0
                            Layout.maximumWidth: 170
                            text: root.semantic ? entry.modelData.matchReason
                                                : [entry.modelData.modifiedAt, entry.modelData.sizeText].filter(Boolean).join(" · ")
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: 11
                            color: root.semantic ? root.accentColor : root.secondaryTextColor
                        }

                        FinderToolButton {
                            opacity: entry.selected || hover.hovered || visualFocus ? 1 : 0
                            Accessible.name: "文件操作"
                            symbolName: "ellipsis"
                            onClicked: {
                                entry.select()
                                root.contextItem = entry.modelData
                                resultMenu.popup()
                            }
                        }
                    }
                }

                ScrollBar.vertical: ScrollBar {}
            }

            ColumnLayout {
                visible: results.count === 0
                anchors.centerIn: parent
                width: Math.min(360, parent.width - 32)
                spacing: 10

                Basic.BusyIndicator {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    running: root.busy
                    visible: running
                }

                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: root.emptyTitle()
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    color: root.primaryTextColor
                }

                Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    horizontalAlignment: Text.AlignHCenter
                    text: root.emptyDetail()
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.pixelSize: 12
                    color: root.searchError.length > 0 ? root.errorColor : root.secondaryTextColor
                }

                SettingsButton {
                    visible: root.needsIndex && !root.scanBusy && !root.busy && root.searchError.length === 0
                    Layout.alignment: Qt.AlignHCenter
                    text: root.scanActionText
                    onClicked: root.scanFolder()
                }
            }
        }

        RowLayout {
            visible: root.rows.length > 0 || (!root.semantic && root.page > 0)
            Layout.fillWidth: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.bottomMargin: 6
            spacing: 8

            Label {
                Layout.fillWidth: true
                text: root.semantic ? (root.indexManager.semanticResultsTruncated ? "已显示前 " + root.rows.length + " 条"
                                                                                  : root.rows.length + " 条结果")
                                    : "第 " + (root.page + 1) + " 页 · " + root.rows.length + " 项"
                font.pixelSize: 12
                color: root.secondaryTextColor
            }
            FinderToolButton {
                visible: !root.semantic
                enabled: !root.busy && root.page > 0
                Accessible.name: "上一页"
                symbolName: "chevron.left"
                onClicked: root.requestPage(root.page - 1)
            }
            FinderToolButton {
                visible: !root.semantic
                enabled: root.hasNextPage
                Accessible.name: "下一页"
                symbolName: "chevron.right"
                onClicked: root.requestPage(root.page + 1)
            }
        }
    }

    Menu {
        id: resultMenu
        MenuItem { text: "打开"; onTriggered: root.openItem(root.contextItem) }
        MenuItem {
            text: "打开所在文件夹"
            onTriggered: {
                if (root.contextItem && root.runAction(root.browser.openPath(root.contextItem.directoryPath)))
                    root.directoryOpened()
            }
        }
        MenuItem { text: "在 Finder 中显示"; onTriggered: root.revealItem(root.contextItem) }
        MenuItem {
            text: "复制路径"
            onTriggered: {
                if (root.contextItem)
                    root.runAction(root.browser.copyPathToClipboard(root.contextItem.path))
            }
        }
        MenuItem {
            visible: root.semantic
            height: visible ? implicitHeight : 0
            text: "查看文件关系"
            onTriggered: {
                if (root.contextItem)
                    root.relationRequested(root.contextItem.directoryPath)
            }
        }
    }
}

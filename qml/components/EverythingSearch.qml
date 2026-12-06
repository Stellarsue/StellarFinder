pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts

Item {
    id: root
    objectName: "everythingSearchPage"

    property var searchManager: null
    property var indexManager: null
    property var browser: null
    property color accentColor: "#0A84FF"
    property color successColor: "#248A3D"
    property color warningColor: "#9A6700"
    property color dangerColor: "#D70015"
    property color primaryTextColor: "#202124"
    property color secondaryTextColor: "#6E7078"
    property color tertiaryTextColor: "#9EA1A9"
    property color surfaceColor: "#FFFFFF"
    property color subtleColor: "#F4F5F7"
    property color borderColor: "#DEE0E6"
    property bool darkAppearance: false
    property string activeCategory: "all"
    property string sortKey: "relevance"
    property string searchSource: "index"
    property int page: 0
    property string transferredQuery: ""
    property int focusRequest: 0
    property var contextItem: null

    signal directoryOpened()
    signal operationError(string message)
    signal airDropRequested(string path)
    signal transferredQueryConsumed()

    readonly property bool catalogMode: searchSource === "index"
    readonly property bool spotlightAvailable: !!searchManager && searchManager.everythingAvailable
    readonly property bool available: !!searchManager && (catalogMode || spotlightAvailable)
    readonly property bool indexedResults: !!searchManager && searchManager.showingIndexedFiles
    readonly property bool indexEmpty: indexedResults && searchManager.indexedFilesEmpty
    readonly property bool nextPageAvailable: indexedResults && searchManager.indexedFilesHaveNextPage
    readonly property bool searching: searchManager !== null && searchManager.everythingSearching
    readonly property bool busy: searching || searchDebounce.running
    readonly property string query: searchField.text.trim()
    readonly property bool hasQuery: query.length > 0
    readonly property string searchError: searchManager ? searchManager.everythingErrorMessage : ""
    readonly property bool truncated: searchManager !== null && searchManager.everythingTruncated
    readonly property var displayResults: sortedResults()
    readonly property int loadedResultCount: displayResults.length
    readonly property bool compactFilters: width < 650
    readonly property bool compactResults: width < 700
    readonly property int rowMargin: compactResults ? 12 : 20
    readonly property real tableWidth: Math.max(0, width - 2 * rowMargin)
    readonly property real modifiedColumnWidth: compactResults ? 0 : 126
    readonly property real sizeColumnWidth: compactResults ? 68 : 76
    readonly property real actionColumnWidth: 32
    readonly property real nameColumnWidth: compactResults
                                            ? Math.max(0, tableWidth - sizeColumnWidth - actionColumnWidth)
                                            : Math.round(tableWidth * 0.37)
    readonly property real pathColumnWidth: compactResults ? 0 : Math.max(0, tableWidth - nameColumnWidth
                                                                                 - modifiedColumnWidth
                                                                                 - sizeColumnWidth
                                                                                 - actionColumnWidth)
    readonly property var currentItem: displayResults[resultsView.currentIndex] || null
    readonly property var categories: [
        { key: "all", label: "全部" },
        { key: "file", label: "文件" },
        { key: "folder", label: "文件夹" },
        { key: "image", label: "图片" },
        { key: "document", label: "文档" },
        { key: "archive", label: "压缩包" },
        { key: "video", label: "视频" },
        { key: "audio", label: "音频" }
    ]
    readonly property var sortOptions: [
        { key: "relevance", label: "相关度" },
        { key: "modified", label: "修改时间" },
        { key: "size", label: "文件大小" },
        { key: "name", label: "名称" }
    ]
    readonly property var sourceOptions: [
        { key: "index", label: "本地索引" },
        { key: "spotlight", label: "Spotlight" }
    ]

    implicitHeight: 520
    Component.onCompleted: {
        searchField.text = root.searchManager ? root.searchManager.everythingQuery : ""
        if (root.transferredQuery.trim().length === 0)
            root.submitSearch()
        focusSearch()
    }
    onFocusRequestChanged: focusSearch()

    function withAlpha(value, alpha) {
        return Qt.rgba(value.r, value.g, value.b, alpha)
    }

    function focusSearch() {
        Qt.callLater(function() {
            if (!root.visible)
                return
            const incoming = root.transferredQuery.trim()
            if (incoming.length > 0) {
                root.transferredQueryConsumed()
                root.activeCategory = "all"
                searchField.text = incoming
                root.submitSearch()
            }
            if (!root.available)
                return
            searchField.forceActiveFocus(Qt.ShortcutFocusReason)
            searchField.selectAll()
        })
    }

    function submitSearch() {
        root.page = 0
        root.requestPage()
    }

    function requestPage() {
        searchDebounce.stop()
        if (!root.available)
            return
        resultsView.currentIndex = -1
        resultsView.positionViewAtBeginning()
        if (root.catalogMode)
            root.searchManager.searchIndexedFiles(root.query, root.activeCategory, root.sortKey, root.page, 200)
        else if (root.hasQuery)
            root.searchManager.searchEverything(root.query, root.activeCategory, 200)
        else
            root.searchManager.clearEverythingSearch()
    }

    function stopSearch() {
        searchDebounce.stop()
        root.searchManager.cancelEverythingSearch()
        searchField.forceActiveFocus(Qt.OtherFocusReason)
    }

    function selectCategory(key) {
        if (root.activeCategory === key)
            return
        root.activeCategory = key
        root.submitSearch()
    }

    function selectSource(key) {
        if (root.searchSource === key)
            return
        root.searchSource = key
        root.submitSearch()
    }

    function selectSort(key) {
        if (root.sortKey === key)
            return
        const selectedPath = root.currentItem ? root.currentItem.path : ""
        root.sortKey = key
        if (root.indexedResults) {
            root.submitSearch()
            return
        }
        if (selectedPath.length > 0) {
            const selectedIndex = root.displayResults.findIndex(item => item.path === selectedPath)
            if (selectedIndex >= 0) {
                resultsView.currentIndex = selectedIndex
                resultsView.positionViewAtIndex(selectedIndex, ListView.Contain)
            }
        }
    }

    function focusResults() {
        if (root.busy || resultsView.count === 0)
            return
        if (resultsView.currentIndex < 0)
            resultsView.currentIndex = 0
        resultsView.forceActiveFocus(Qt.TabFocusReason)
        resultsView.positionViewAtIndex(resultsView.currentIndex, ListView.Contain)
    }

    function openItem(item) {
        if (root.busy || !root.browser || !item)
            return
        if (!root.browser.openPath(item.path))
            root.operationError(root.browser.lastErrorMessage || "无法打开该项目。")
        else if (item.isDirectory && root.browser.currentPath === item.path)
            root.directoryOpened()
    }

    function revealItem(item) {
        if (!root.busy && root.browser && item && !root.browser.revealInFinder(item.path))
            root.operationError(root.browser.lastErrorMessage || "无法在 Finder 中显示该项目。")
    }

    function sortedResults() {
        if (!root.available || (!root.catalogMode && !root.hasQuery))
            return []
        const items = root.searchManager.everythingResults.slice(0)
        if (root.indexedResults)
            return items
        if (root.sortKey === "modified") {
            items.sort((left, right) => String(right.modifiedAt || "")
                       .localeCompare(String(left.modifiedAt || "")))
        } else if (root.sortKey === "size") {
            items.sort((left, right) => Number(right.sizeBytes || 0) - Number(left.sizeBytes || 0))
        } else if (root.sortKey === "name") {
            items.sort((left, right) => String(left.name || "").localeCompare(String(right.name || "")))
        }
        return items
    }

    component SearchButton: Basic.Button {
        id: control

        property bool prominent: false
        property bool filter: false
        property bool selected: false
        readonly property color activeFill: root.darkAppearance
                                            ? root.accentColor : Qt.darker(root.accentColor, 1.1)

        implicitHeight: control.filter ? 30 : 36
        implicitWidth: Math.max(40, contentItem.implicitWidth + 20)
        leftPadding: 10
        rightPadding: 10
        topPadding: 0
        bottomPadding: 0
        hoverEnabled: true

        contentItem: Label {
            text: control.text
            font.pixelSize: 12
            font.weight: control.selected || control.prominent ? Font.DemiBold : Font.Normal
            color: control.enabled && control.prominent ? control.palette.highlightedText
                   : (control.selected ? root.primaryTextColor : root.secondaryTextColor)
            opacity: control.enabled ? 1 : 0.65
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
        background: Rectangle {
            radius: 7
            color: {
                if (!control.enabled)
                    return root.subtleColor
                if (control.prominent)
                    return control.down ? Qt.darker(control.activeFill, 1.12) : control.activeFill
                if (control.selected)
                    return root.withAlpha(root.accentColor, root.darkAppearance ? 0.28 : 0.14)
                return control.down || control.hovered ? root.subtleColor : "transparent"
            }
            border.color: control.visualFocus ? root.accentColor
                          : (control.filter || (control.enabled && control.prominent)
                             ? "transparent" : root.borderColor)
        }
    }

    component OptionBox: Basic.ComboBox {
        id: control

        property string selectedKey: ""
        signal keyChosen(string key)

        textRole: "label"
        valueRole: "key"
        currentIndex: model ? model.findIndex(option => option.key === selectedKey) : -1
        implicitHeight: 30
        font.pixelSize: 12
        leftPadding: 10
        rightPadding: 24
        topPadding: 0
        bottomPadding: 0
        hoverEnabled: true
        onActivated: index => keyChosen(valueAt(index))

        contentItem: Label {
            text: control.displayText
            font: control.font
            color: control.enabled ? root.primaryTextColor : root.secondaryTextColor
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        indicator: MacSymbolIcon {
            x: control.width - width - 9
            y: (control.height - height) / 2
            width: 9
            height: 9
            pointSize: 9
            symbolName: "chevron.down"
            tintColor: root.secondaryTextColor
        }
        background: Rectangle {
            radius: 7
            color: control.hovered || control.down ? root.subtleColor : "transparent"
            border.color: control.visualFocus ? root.accentColor : root.borderColor
        }
        delegate: Basic.ItemDelegate {
            required property var modelData
            required property int index

            width: control.width
            height: 30
            text: modelData.label
            font.pixelSize: 12
            highlighted: control.highlightedIndex === index
        }
    }

    component HeaderLabel: Label {
        height: parent.height
        font.pixelSize: 11
        font.weight: Font.DemiBold
        color: root.secondaryTextColor
        verticalAlignment: Text.AlignVCenter
    }

    Timer {
        id: searchDebounce
        interval: 120
        onTriggered: root.submitSearch()
    }

    Connections {
        target: root.indexManager

        function onScanningChanged() {
            if (root.catalogMode && !root.indexManager.scanning)
                root.submitSearch()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            color: root.surfaceColor

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.rowMargin
                anchors.rightMargin: root.rowMargin
                spacing: 8

                FinderSearchField {
                    id: searchField

                    objectName: "everythingQueryField"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    accentColor: root.accentColor
                    placeholderText: "搜索文件名或扩展名"
                    shortcutHint: Qt.platform.os === "osx" ? "⌥⌘F" : "Ctrl+Alt+F"
                    font.pixelSize: 14
                    enabled: root.available
                    Accessible.name: "全盘搜索关键词"

                    onTextEdited: {
                        if (root.hasQuery) {
                            searchDebounce.restart()
                            if (root.searching)
                                root.searchManager.cancelEverythingSearch()
                        } else {
                            root.submitSearch()
                        }
                    }
                    onAccepted: root.submitSearch()
                    onSearchButtonPressed: {
                        if (root.hasQuery || root.catalogMode)
                            root.submitSearch()
                    }
                    onClearButtonPressed: root.submitSearch()
                    Keys.onEscapePressed: event => {
                        if (inputMethodComposing) {
                            event.accepted = false
                        } else if (root.searching) {
                            root.stopSearch()
                        } else if (text.length > 0) {
                            clearSearchText()
                        }
                    }
                    Keys.onDownPressed: event => {
                        if (!inputMethodComposing && resultsView.count > 0)
                            root.focusResults()
                        else
                            event.accepted = false
                    }
                }

                SearchButton {
                    Layout.preferredWidth: 66
                    prominent: !root.searching
                    text: root.searching ? "停止" : "搜索"
                    enabled: root.available && (root.hasQuery || root.searching || root.catalogMode)
                    onClicked: {
                        if (root.searching)
                            root.stopSearch()
                        else
                            root.submitSearch()
                    }
                }
                FinderToolButton {
                    objectName: "everythingMoreButton"
                    symbolName: "ellipsis"
                    Accessible.name: "更多搜索选项"
                    ToolTip.visible: hovered
                    ToolTip.text: Accessible.name
                    ToolTip.delay: 650
                    onClicked: moreMenu.popup()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            color: root.surfaceColor

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.rowMargin
                anchors.rightMargin: root.rowMargin
                anchors.bottomMargin: 6
                spacing: 6

                RowLayout {
                    visible: !root.compactFilters
                    spacing: 3

                    Repeater {
                        model: root.categories

                        delegate: SearchButton {
                            required property var modelData
                            objectName: "everythingCategory_" + modelData.key
                            text: modelData.label
                            enabled: root.available
                            filter: true
                            selected: root.activeCategory === modelData.key
                            Accessible.name: "筛选 " + modelData.label
                            Accessible.checkable: true
                            Accessible.checked: selected
                            onClicked: root.selectCategory(modelData.key)
                        }
                    }
                }
                Label {
                    visible: root.compactFilters
                    text: "类型"
                    font.pixelSize: 11
                    color: root.secondaryTextColor
                }
                OptionBox {
                    visible: root.compactFilters
                    Layout.preferredWidth: 98
                    enabled: root.available
                    model: root.categories
                    selectedKey: root.activeCategory
                    Accessible.name: "文件类型"
                    onKeyChosen: key => root.selectCategory(key)
                }
                Item { Layout.fillWidth: true }
                OptionBox {
                    objectName: "everythingSourceCombo"
                    Layout.preferredWidth: 96
                    enabled: root.spotlightAvailable
                    model: root.sourceOptions
                    selectedKey: root.searchSource
                    Accessible.name: "搜索来源"
                    onKeyChosen: key => root.selectSource(key)
                }
                Label {
                    text: "排序"
                    font.pixelSize: 11
                    color: root.secondaryTextColor
                }
                OptionBox {
                    objectName: "everythingSortCombo"
                    Layout.preferredWidth: 100
                    enabled: root.loadedResultCount > 0
                    model: root.sortOptions
                    selectedKey: root.sortKey
                    Accessible.name: "结果排序"
                    onKeyChosen: key => root.selectSort(key)
                }
            }

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: root.borderColor
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            visible: root.loadedResultCount > 0
            color: root.subtleColor

            Row {
                anchors.left: parent.left
                anchors.leftMargin: root.rowMargin
                height: parent.height

                HeaderLabel {
                    width: root.nameColumnWidth
                    text: "名称"
                    leftPadding: 8
                }
                HeaderLabel {
                    visible: !root.compactResults
                    width: root.pathColumnWidth
                    text: "所在位置"
                }
                HeaderLabel {
                    visible: !root.compactResults
                    width: root.modifiedColumnWidth
                    text: "修改时间"
                }
                HeaderLabel {
                    width: root.sizeColumnWidth
                    text: "大小"
                    rightPadding: 10
                    horizontalAlignment: Text.AlignRight
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: root.borderColor
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: root.surfaceColor

            ListView {
                id: resultsView

                objectName: "everythingResultsView"
                anchors.fill: parent
                clip: true
                visible: root.loadedResultCount > 0
                model: root.displayResults
                enabled: !root.busy
                currentIndex: -1
                activeFocusOnTab: visible
                boundsBehavior: Flickable.StopAtBounds
                reuseItems: true
                keyNavigationEnabled: true
                keyNavigationWraps: false
                highlightMoveDuration: 0
                Accessible.role: Accessible.List
                Accessible.name: "全盘搜索结果"

                onModelChanged: currentIndex = -1
                onActiveFocusChanged: {
                    if (activeFocus && currentIndex < 0 && count > 0)
                        currentIndex = 0
                }
                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter)
                        return
                    if (event.modifiers & Qt.ControlModifier)
                        root.revealItem(root.currentItem)
                    else
                        root.openItem(root.currentItem)
                    event.accepted = true
                }
                Keys.onEscapePressed: searchField.forceActiveFocus(Qt.BacktabFocusReason)

                delegate: Item {
                    id: resultDelegate

                    required property var modelData
                    required property int index
                    readonly property bool selected: resultsView.currentIndex === index
                    width: resultsView.width
                    height: root.compactResults ? 48 : 38
                    Accessible.role: Accessible.ListItem
                    Accessible.name: modelData.name + "，" + modelData.directoryPath
                    Accessible.selected: selected
                    Accessible.onPressAction: {
                        resultsView.currentIndex = index
                        resultsView.forceActiveFocus()
                    }

                    function selectResult() {
                        resultsView.currentIndex = index
                        resultsView.forceActiveFocus(Qt.MouseFocusReason)
                    }

                    HoverHandler {
                        id: rowHover
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: root.rowMargin
                        anchors.rightMargin: root.rowMargin
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: 6
                        color: {
                            if (resultDelegate.selected)
                                return root.withAlpha(root.accentColor, root.darkAppearance ? 0.27 : 0.14)
                            if (rowHover.hovered)
                                return root.subtleColor
                            return "transparent"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            resultDelegate.selectResult()
                            const controlClick = Qt.platform.os === "osx" && mouse.button === Qt.LeftButton
                                                 && (mouse.modifiers & Qt.MetaModifier)
                            if (mouse.button === Qt.RightButton || controlClick) {
                                root.contextItem = resultDelegate.modelData
                                resultContextMenu.popup()
                            }
                        }
                        onDoubleClicked: mouse => {
                            if (mouse.button === Qt.LeftButton
                                    && !(Qt.platform.os === "osx" && (mouse.modifiers & Qt.MetaModifier))) {
                                root.openItem(resultDelegate.modelData)
                            }
                        }
                    }

                    DragHandler {
                        target: null
                        acceptedButtons: Qt.LeftButton
                        onActiveChanged: {
                            if (!active || !root.browser)
                                return
                            resultDelegate.selectResult()
                            if (!root.browser.startCopyDrag([resultDelegate.modelData.path])) {
                                root.operationError(root.browser.lastErrorMessage || "无法开始拖拽。")
                            }
                        }
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: root.rowMargin
                        height: parent.height

                        Item {
                            width: root.nameColumnWidth
                            height: parent.height

                            Image {
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 21
                                height: 21
                                sourceSize.width: Math.round(width * Screen.devicePixelRatio)
                                sourceSize.height: Math.round(height * Screen.devicePixelRatio)
                                source: "image://fileicons/" + encodeURIComponent(resultDelegate.modelData.path)
                                fillMode: Image.PreserveAspectFit
                            }

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 39
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Label {
                                    width: parent.width
                                    text: resultDelegate.modelData.name
                                    textFormat: Text.PlainText
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 13
                                    font.weight: resultDelegate.selected ? Font.DemiBold : Font.Normal
                                    color: root.primaryTextColor
                                }
                                Label {
                                    visible: root.compactResults
                                    width: parent.width
                                    text: resultDelegate.modelData.directoryPath
                                    textFormat: Text.PlainText
                                    elide: Text.ElideMiddle
                                    font.pixelSize: 11
                                    color: root.secondaryTextColor
                                }
                            }
                        }
                        Label {
                            visible: !root.compactResults
                            width: root.pathColumnWidth
                            height: parent.height
                            rightPadding: 16
                            text: resultDelegate.modelData.directoryPath
                            textFormat: Text.PlainText
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideMiddle
                            font.pixelSize: 11
                            color: root.secondaryTextColor
                        }
                        Label {
                            visible: !root.compactResults
                            width: root.modifiedColumnWidth
                            height: parent.height
                            rightPadding: 8
                            text: resultDelegate.modelData.modifiedAt || "—"
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            font.pixelSize: 11
                            color: root.secondaryTextColor
                        }
                        Label {
                            width: root.sizeColumnWidth
                            height: parent.height
                            rightPadding: 10
                            text: resultDelegate.modelData.isDirectory ? "—" : resultDelegate.modelData.sizeText
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignRight
                            font.pixelSize: 11
                            color: root.secondaryTextColor
                        }
                        Item {
                            width: root.actionColumnWidth
                            height: parent.height

                            FinderToolButton {
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                visible: resultDelegate.selected || rowHover.hovered
                                symbolName: "arrow.up.forward.square"
                                Accessible.name: "在 Finder 中显示"
                                ToolTip.visible: hovered
                                ToolTip.text: Accessible.name
                                ToolTip.delay: 650
                                onClicked: root.revealItem(resultDelegate.modelData)
                            }
                        }
                    }
                }

                ScrollBar.vertical: ScrollBar {}
            }

            Column {
                anchors.centerIn: parent
                width: Math.max(0, Math.min(parent.width - 48, 440))
                spacing: 10
                visible: root.loadedResultCount === 0

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 48
                    height: 48
                    radius: 14
                    color: root.withAlpha(root.searchError.length > 0 ? root.warningColor : root.accentColor,
                                          root.darkAppearance ? 0.19 : 0.085)

                    Basic.BusyIndicator {
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        running: root.busy
                        visible: running
                    }
                    MacSymbolIcon {
                        anchors.centerIn: parent
                        width: 22
                        height: 22
                        pointSize: 22
                        visible: !root.busy
                        symbolName: root.searchError.length > 0 || !root.available
                                    ? "exclamationmark.magnifyingglass"
                                    : (root.hasQuery ? "doc.text.magnifyingglass" : "magnifyingglass")
                        tintColor: root.searchError.length > 0 ? root.warningColor : root.accentColor
                    }
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: {
                        if (!root.available)
                            return "Spotlight 搜索不可用"
                        if (root.busy)
                            return "正在搜索…"
                        if (root.searchError.length > 0)
                            return "搜索遇到问题"
                        if (root.indexEmpty && root.indexManager && root.indexManager.scanning)
                            return "正在建立离线清单…"
                        if (root.indexedResults)
                            return root.searchManager.everythingStatusText
                        if (!root.hasQuery)
                            return "搜索这台 Mac 上的文件"
                        return root.searchManager.everythingStatusText
                    }
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                    color: root.primaryTextColor
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: text.length > 0
                    text: {
                        if (!root.available)
                            return "请检查系统设置中的 Spotlight。"
                        if (root.busy)
                            return ""
                        if (root.searchError.length > 0)
                            return root.searchError
                        if (root.indexEmpty && root.indexManager && root.indexManager.scanning)
                            return root.indexManager.statusText
                        if (root.indexEmpty)
                            return root.spotlightAvailable ? "建立离线清单后可直接浏览。也可以输入关键词用 Spotlight 搜索。"
                                                           : "建立离线清单后可直接浏览和搜索。"
                        if (!root.hasQuery)
                            return "可输入名称片段、扩展名或多个关键词，例如「合同 .pdf」。"
                        if (!root.truncated)
                            return "可以调整关键词或文件类型后继续搜索。"
                        return ""
                    }
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    font.pixelSize: 12
                    color: root.secondaryTextColor
                }
                SearchButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.indexEmpty && !!root.indexManager && !root.indexManager.scanning
                    text: "建立离线清单…"
                    onClicked: fullIndexConfirmation.open()
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            visible: root.loadedResultCount > 0 || (root.catalogMode && root.page > 0)
            color: root.subtleColor

            Rectangle {
                width: parent.width
                height: 1
                color: root.borderColor
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.rowMargin
                anchors.rightMargin: root.rowMargin
                spacing: 12

                Label {
                    text: root.busy ? "正在更新结果…"
                          : root.indexedResults ? "本地索引 · 第 " + (root.page + 1) + " 页 · " + root.loadedResultCount + " 项"
                          : (root.truncated ? "Spotlight · 已显示 " + root.loadedResultCount + " 项"
                                            : "Spotlight · " + root.loadedResultCount + " 项")
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: root.truncated ? root.warningColor : root.secondaryTextColor
                }
                Label {
                    Layout.fillWidth: true
                    text: root.currentItem ? root.currentItem.path : "↓ 查看结果"
                    textFormat: Text.PlainText
                    font.pixelSize: 11
                    elide: Text.ElideMiddle
                    color: root.secondaryTextColor
                }
                Label {
                    visible: root.width >= 790 && !root.indexedResults
                    text: Qt.platform.os === "osx" ? "↵ 打开    ⌘↵ 在 Finder 中显示"
                                                   : "Enter 打开    Ctrl+Enter 在文件管理器中显示"
                    font.pixelSize: 10
                    color: root.secondaryTextColor
                }
                FinderToolButton {
                    visible: root.catalogMode && (root.page > 0 || root.nextPageAvailable)
                    enabled: !root.busy && root.page > 0
                    symbolName: "chevron.left"
                    Accessible.name: "上一页"
                    onClicked: {
                        --root.page
                        root.requestPage()
                    }
                }
                FinderToolButton {
                    visible: root.catalogMode && (root.page > 0 || root.nextPageAvailable)
                    enabled: !root.busy && root.nextPageAvailable
                    symbolName: "chevron.right"
                    Accessible.name: "下一页"
                    onClicked: {
                        ++root.page
                        root.requestPage()
                    }
                }
            }
        }
    }

    Menu {
        id: resultContextMenu
        objectName: "everythingResultContextMenu"
        MenuItem {
            text: "打开"
            onTriggered: root.openItem(root.contextItem)
        }
        MenuItem {
            text: "在 Finder 中显示"
            onTriggered: root.revealItem(root.contextItem)
        }
        MenuItem {
            text: "隔空投送…"
            visible: Qt.platform.os === "osx"
            enabled: !!root.contextItem
            onTriggered: root.airDropRequested(root.contextItem.path)
        }
        MenuSeparator {}
        MenuItem {
            text: "复制完整路径"
            onTriggered: {
                if (root.browser && root.contextItem)
                    root.browser.copyPathToClipboard(root.contextItem.path)
            }
        }
    }

    Menu {
        id: moreMenu
        MenuItem {
            text: "搜索帮助"
            onTriggered: searchHelp.open()
        }
        MenuSeparator {}
        MenuItem {
            text: root.indexManager && root.indexManager.scanning
                  ? "停止建立离线清单" : "建立 / 刷新离线清单…"
            enabled: !!root.indexManager
            onTriggered: {
                if (root.indexManager.scanning)
                    root.indexManager.stopScan()
                else
                    fullIndexConfirmation.open()
            }
        }
    }

    Basic.Dialog {
        id: searchHelp
        objectName: "everythingSearchHelp"
        parent: Overlay.overlay
        modal: true
        width: Math.min(460, root.width - 32)
        padding: 16
        anchors.centerIn: parent
        title: "搜索帮助"
        standardButtons: Dialog.Close

        contentItem: ColumnLayout {
            spacing: 14
            Label {
                Layout.fillWidth: true
                text: "搜索支持名称片段、扩展名、多个关键词和 * 通配符。"
                wrapMode: Text.Wrap
                font.pixelSize: 12
                color: root.secondaryTextColor
            }
            Label {
                Layout.fillWidth: true
                text: "在搜索框按 ↓ 进入结果列表，按 ↑ 或 ↓ 选择，按回车打开，按 Esc 返回搜索框。"
                      + (Qt.platform.os === "osx" ? "按 ⌘ + 回车" : "按 Ctrl + 回车")
                      + "在 Finder 中显示。可从右键菜单复制完整路径。"
                wrapMode: Text.Wrap
                font.pixelSize: 12
                color: root.secondaryTextColor
            }
            Label {
                Layout.fillWidth: true
                text: "本地索引会列出上次扫描保存的文件和文件夹，输入时在整份清单中筛选。"
                      + "搜索清单以外的位置可切换到 Spotlight。"
                wrapMode: Text.Wrap
                font.pixelSize: 12
                color: root.secondaryTextColor
            }
        }
    }

    Basic.Dialog {
        id: fullIndexConfirmation
        parent: Overlay.overlay
        modal: true
        width: Math.min(440, root.width - 32)
        padding: 16
        anchors.centerIn: parent
        title: "建立离线全盘清单？"
        standardButtons: Dialog.Ok | Dialog.Cancel
        closePolicy: Popup.CloseOnEscape

        contentItem: ColumnLayout {
            Label {
                Layout.fillWidth: true
                text: "遍历可访问磁盘，保存文件和文件夹的名称、路径与元数据，供下次打开时直接浏览和搜索。"
                      + "扫描可能持续较长时间。"
                wrapMode: Text.Wrap
                font.pixelSize: 12
                color: root.secondaryTextColor
            }
        }
        onAccepted: {
            if (root.indexManager)
                root.indexManager.startFullScan()
        }
    }
}

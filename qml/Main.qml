import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import QtCore
import StellarFinder

ApplicationWindow {
    id: window

    flags: Qt.Window | Qt.ExpandedClientAreaHint | Qt.NoTitleBarBackgroundHint
    width: 1160
    height: 720
    minimumWidth: 920
    minimumHeight: 580
    visible: true
    title: window.settingsPageActive
           ? "设置"
           : (window.smartModeActive ? window.smartSelectionTitle() : fileBrowser.currentFolderName)
    color: palette.window
    // ApplicationWindow headers are stacked above the content item. Reserve the
    // custom title toolbar and any in-window menu bar so content stays below both.
    topPadding: titleToolbar.y + titleToolbar.height
    leftPadding: 0
    rightPadding: 0
    bottomPadding: 0

    function withAlpha(sourceColor, alpha) {
        return Qt.rgba(sourceColor.r, sourceColor.g, sourceColor.b, alpha)
    }

    function selectedSymbolName(symbolName) {
        const filledSymbols = {
            "house": "house.fill",
            "doc.text": "doc.text.fill",
            "arrow.down.circle": "arrow.down.circle.fill",
            "photo": "photo.fill",
            "film": "film.fill",
            "square.grid.2x2": "square.grid.2x2.fill",
            "icloud": "icloud.fill",
            "cloud": "cloud.fill",
            "internaldrive": "internaldrive.fill",
            "externaldrive": "externaldrive.fill",
            "tray.and.arrow.down": "tray.and.arrow.down.fill",
            "checkmark.seal": "checkmark.seal.fill",
            "key.horizontal": "key.horizontal.fill",
            "list.clipboard": "list.clipboard.fill",
            "trash": "trash.fill",
            "info.circle": "info.circle.fill",
            "gearshape": "gearshape.fill"
        }
        return filledSymbols[symbolName] || symbolName
    }

    readonly property bool darkAppearance: Application.styleHints.colorScheme === Qt.Dark

    property int selectedIndex: -1
    property var selectedPaths: []
    property string selectionAnchorPath: ""
    property string selectionLeadPath: ""
    property string viewMode: "list"
    property string sidebarMode: "regular"
    property string smartSidebarSelection: "overviewDashboard"
    property int everythingSearchFocusRequest: 0
    property string everythingSearchQuery: ""
    property string everythingSearchCategory: "all"
    property string everythingSearchSortKey: "relevance"
    property string everythingSearchSource: "index"
    property string semanticSearchDraft: ""
    property string localFileSearchDraft: ""
    property string localFileSearchSort: "relevance"
    property bool settingsPageActive: false
    property string settingsSelection: "general"
    property real sidebarWidth: 220
    property bool sidebarVisible: true
    readonly property real nativeTitlebarHeight: Qt.platform.os === "osx"
                                                  ? Math.max(28, SafeArea.margins.top)
                                                  : SafeArea.margins.top
    readonly property real titlebarInset: Qt.platform.os === "osx"
                                           ? (visibility === Window.FullScreen
                                              ? Math.max(12, SafeArea.margins.left + 12)
                                              : Math.max(76, SafeArea.margins.left + 12))
                                           : Math.max(12, SafeArea.margins.left + 12)
    property color accentColor: palette.highlight
    readonly property color navigationTint: darkAppearance ? "#69B6FF" : "#0068CD"
    property color successColor: darkAppearance ? "#30D158" : "#248A3D"
    property color dangerColor: darkAppearance ? "#FF453A" : "#D70015"
    property color accentFill: withAlpha(accentColor, darkAppearance ? 0.30 : 0.15)
    property color accentBorder: "transparent"
    property color separatorColor: withAlpha(palette.windowText, darkAppearance ? 0.16 : 0.10)
    property color hoverColor: withAlpha(palette.windowText, darkAppearance ? 0.12 : 0.055)
    property color textPrimary: palette.windowText
    property color textSecondary: withAlpha(palette.windowText, 0.66)
    property color textTertiary: withAlpha(palette.windowText, 0.45)
    property color chromeFill: darkAppearance ? "#1C1C1E" : "#FAFAFC"
    property color sidebarFill: darkAppearance ? "#242426" : "#F2F2F7"
    readonly property color navigationSelectionFill: withAlpha(navigationTint, darkAppearance ? 0.22 : 0.12)
    property color contentFill: palette.base
    property color surfaceFill: darkAppearance ? Qt.lighter(palette.window, 1.08) : palette.base
    property color surfaceBorder: withAlpha(palette.windowText, darkAppearance ? 0.20 : 0.13)
    property color subtleFill: withAlpha(palette.windowText, darkAppearance ? 0.10 : 0.035)
    property color warningColor: darkAppearance ? "#FFD60A" : "#9A6700"
    property color fileSelectionFill: active ? navigationSelectionFill : withAlpha(textPrimary, 0.10)
    property color fileSelectionText: active ? navigationTint : textPrimary
    property string contextEntryPath: ""
    property string contextEntryName: ""
    property bool contextEntryIsDir: false
    property string contextMenuParentPath: ""
    readonly property bool smartModeActive: sidebarMode === "smart"
    readonly property bool everythingSearchActive: smartModeActive && smartSidebarSelection === "everythingSearch"
    readonly property bool localSearchActive: smartModeActive
                                              && (smartSidebarSelection === "semanticSearch"
                                                  || smartSidebarSelection === "fileSearch")
    readonly property bool storageCleanupActive: smartModeActive && smartSidebarSelection === "storageCleanup"
    readonly property var activeStorageCleanupPage: storageCleanupActive && !settingsPageActive && workspaceLoader.item
                                                    ? workspaceLoader.item.storageCleanupPage || null : null
    readonly property bool storageCleanupCommandsEnabled: !!activeStorageCleanupPage
                                                          && activeStorageCleanupPage.listCommandsEnabled
                                                          && !operationErrorDialog.opened && !startupAuthorizationDialog.opened
    readonly property string localDebugDeveloperMacAddress: "AC:DE:48:00:11:22"
    property bool localMacDeveloperMode: false
    readonly property bool developerMode: (typeof developerModeEnabled !== "undefined"
                                          && developerModeEnabled)
                                         || localMacDeveloperMode
    readonly property string licenseApiBaseUrl: "http://43.143.209.246:6004"
    property bool licenseValidateBusy: false
    property string licenseValidateStatus: ""
    property bool licenseValidateSuccess: false
    property bool licenseApplyBusy: false
    property string licenseApplyStatus: ""
    property bool licenseApplySuccess: false
    property string latestCreatedLicenseKey: ""
    property bool licenseListBusy: false
    property string licenseListStatus: ""
    property bool licenseListSuccess: false
    property bool licenseDeleteBusy: false
    property string licenseDeleteStatus: ""
    property bool licenseDeleteSuccess: false
    readonly property int selectedCount: selectedPaths.length
    readonly property string selectedSizeText: fileBrowser.selectionSizeText(selectedPaths)
    readonly property bool compactBrowser: contentPane.width < 640
    readonly property int modifiedColumnWidth: compactBrowser ? 132 : 154
    readonly property int sizeColumnWidth: compactBrowser ? 64 : 82
    readonly property int kindColumnWidth: compactBrowser ? 100 : 130
    readonly property bool browserCommandsEnabled: !smartModeActive && !settingsPageActive
                                                    && !renameDialog.opened && !newFolderDialog.opened
                                                    && !goToFolderDialog.opened
                                                    && !operationErrorDialog.opened && !startupAuthorizationDialog.opened
    readonly property bool browserTextInputActive: searchField.activeFocus
                                                   || (!smartModeActive && breadcrumbBar.editing)

    Settings {
        id: appPreferences
        category: "Preferences"
        property string startupSidebarMode: "regular"
        property string defaultViewMode: "list"
        property real preferredSidebarWidth: 220
        property bool autoStartSmartScan: false
        property bool rememberLastMode: true
        property bool showStatusPath: true
        property string sortField: "name"
        property bool sortAscending: true
        property bool showHiddenFiles: false
        property bool sidebarVisible: true
        property string licenseKey: ""
        property string licenseMacAddress: ""
        property string licenseApplicant: ""
        property string licenseSource: "StellarFinder"
        property int licenseValidityDays: 365
        property int licenseListPage: 1
        property int licenseListPageSize: 20
        property string licenseListStatus: "all"
        property string licenseListKeyword: ""
        property string licenseDeleteKey: ""
    }

    onSidebarModeChanged: {
        if (appPreferences.rememberLastMode)
            appPreferences.startupSidebarMode = sidebarMode

        if (smartModeActive)
            breadcrumbBar.cancelEditing()

        if (smartModeActive && smartSidebarSelection !== "storageCleanup"
                && smartSidebarSelection !== "everythingSearch" && appPreferences.autoStartSmartScan
                && !smartIndexManager.scanning && !smartIndexManager.indexing
                && !smartIndexManager.hasScanResults)
            smartIndexManager.startScan(fileBrowser.currentPath)
    }

    onViewModeChanged: {
        if (viewMode === "list" || viewMode === "grid" || viewMode === "columns" || viewMode === "gallery")
            appPreferences.defaultViewMode = viewMode
    }

    onSidebarWidthChanged: appPreferences.preferredSidebarWidth = sidebarWidth
    onSidebarVisibleChanged: appPreferences.sidebarVisible = sidebarVisible
    onSelectionLeadPathChanged: columnBrowser.setCurrentEntryPreview(selectionLeadPath)

    onSmartSidebarSelectionChanged: {
        if (smartSidebarSelection === "relationGraph")
            smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
    }

    onSettingsPageActiveChanged: {
        if (settingsPageActive) {
            breadcrumbBar.cancelEditing()
            ensureSettingsSelectionVisible()
        }
    }

    onDeveloperModeChanged: ensureSettingsSelectionVisible()

    Connections {
        target: fileBrowser

        function onCurrentPathChanged() {
            if (window.smartModeActive && window.smartSidebarSelection === "relationGraph")
                smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
        }
    }

    Binding {
        target: columnBrowser
        property: "active"
        value: !window.smartModeActive && !window.settingsPageActive && window.viewMode === "columns"
    }

    Connections {
        target: licenseManager

        function onStoredLicenseChanged() {
            if (licenseManager.storedLicenseKey.length > 0)
                appPreferences.licenseKey = licenseManager.storedLicenseKey
            if (licenseManager.storedMacAddress.length > 0)
                appPreferences.licenseMacAddress = licenseManager.storedMacAddress
        }

        function onValidationFinished(success, message) {
            window.licenseValidateBusy = false
            window.licenseValidateSuccess = success
            window.licenseValidateStatus = message
            if (success)
                startupAuthorizationDialog.close()
        }

        function onStartupCheckFinished(success, message) {
            window.licenseValidateSuccess = success
            window.licenseValidateStatus = message
            if (success)
                return

            window.settingsPageActive = true
            window.settingsSelection = "licenseActivate"
            startupAuthorizationDialog.messageText = message
            startupAuthorizationDialog.open()
        }
    }

    function isContextMenuTrigger(mouse) {
        return mouse.button === Qt.RightButton
               || (Qt.platform.os === "osx" && mouse.button === Qt.LeftButton
                   && (mouse.modifiers & Qt.MetaModifier) !== 0)
    }

    function popupMenuAt(menu) {
        menu.popup()
    }

    function beginWindowDrag() {
        try {
            window.startSystemMove()
        } catch (error) {
        }
    }

    function joinedSummary(items, key, limit) {
        if (!items || items.length === 0)
            return "等待建立索引"

        const maxItems = Math.min(limit || 3, items.length)
        const labels = []
        for (let index = 0; index < maxItems; ++index) {
            labels.push(items[index][key])
        }
        return labels.join("、")
    }

    function runStatusLabel(status) {
        if (status === "completed")
            return "已完成"
        if (status === "cancelled")
            return "已停止"
        if (status === "running")
            return "进行中"
        return "待处理"
    }

    function smartSelectionTitle() {
        switch (smartSidebarSelection) {
        case "overviewFiles":
            return "整理建议"
        case "storageCleanup":
            return "空间优化"
        case "everythingSearch":
            return "全盘快搜"
        case "fileSearch":
            return "文件快搜"
        case "semanticSearch":
            return "智能搜索"
        case "relationGraph":
            return "文件地图"
        default:
            return "智能中心"
        }
    }

    function smartSelectionSubtitle() {
        switch (smartSidebarSelection) {
        case "overviewFiles":
            return "把重复文件、大文件和混乱命名变成可执行的整理清单。"
        case "everythingSearch":
            return "打开即可浏览已有索引，也可切换到 Spotlight 搜索整台电脑。"
        case "fileSearch":
            return "在本地文件清单中按名称快速定位，不读取或上传文件内容。"
        case "semanticSearch":
            return "用时间、名称、路径和正文线索描述你记得的内容。"
        case "relationGraph":
            return "从当前目录探索本机文件知识图谱：文件夹、文件、类型与相同内容的关系。"
        default:
            return "找得到、看得懂、可整理；所有分析都只在本机完成。"
        }
    }

    function settingsSelectionTitle() {
        switch (settingsSelection) {
        case "licenseActivate":
            return "授权"
        case "licenseApply":
            return "申请授权"
        case "licenseManage":
            return "管理授权"
        case "licenseDelete":
            return "删除授权"
        case "browse":
            return "浏览"
        case "smart":
            return "智能分析"
        case "about":
            return "关于"
        default:
            return "常规"
        }
    }

    function settingsSelectionSubtitle() {
        switch (settingsSelection) {
        case "licenseActivate":
            return "输入授权码并绑定当前设备，激活应用授权。"
        case "licenseApply":
            return "开发模式下为申请人创建新的授权码。"
        case "licenseManage":
            return "按状态和关键字查询授权列表，查看授权详情。"
        case "licenseDelete":
            return "开发模式下按授权码删除无效授权。"
        case "browse":
            return "调整默认视图、侧边栏宽度和常规浏览体验。"
        case "smart":
            return "配置本地分析行为、范围和索引数据位置。"
        case "about":
            return "查看当前应用版本、技术栈和本地数据位置。"
        default:
            return "配置启动模式、界面偏好和常用默认行为。"
        }
    }

    function settingsPageComponent() {
        switch (settingsSelection) {
        case "browse":
            return settingsBrowsePage
        case "smart":
            return settingsSmartPage
        case "licenseActivate":
            return settingsLicenseActivatePage
        case "licenseApply":
            return settingsLicenseApplyPage
        case "licenseManage":
            return settingsLicenseManagePage
        case "licenseDelete":
            return settingsLicenseDeletePage
        case "about":
            return settingsAboutPage
        default:
            return settingsGeneralPage
        }
    }

    function isDeveloperSettingsKey(settingsKey) {
        return settingsKey === "licenseApply" || settingsKey === "licenseManage"
               || settingsKey === "licenseDelete"
    }

    function isSettingsSelectionVisible(settingsKey) {
        return !isDeveloperSettingsKey(settingsKey) || developerMode
    }

    function ensureSettingsSelectionVisible() {
        if (!isSettingsSelectionVisible(settingsSelection))
            settingsSelection = "licenseActivate"
    }

    function ensureLicenseMacAddress() {
        const detected = fileBrowser.machineMacAddress()
        localMacDeveloperMode = detected === localDebugDeveloperMacAddress
        if (appPreferences.licenseMacAddress.length === 0 && detected && detected.length > 0)
            appPreferences.licenseMacAddress = detected
    }

    function extractLicenseItems(payload) {
        if (!payload)
            return []
        if (Array.isArray(payload))
            return payload
        if (Array.isArray(payload.items))
            return payload.items
        if (Array.isArray(payload.results))
            return payload.results
        if (payload.data) {
            if (Array.isArray(payload.data))
                return payload.data
            if (Array.isArray(payload.data.items))
                return payload.data.items
            if (Array.isArray(payload.data.results))
                return payload.data.results
        }
        return []
    }

    function toBooleanLike(value) {
        return value === true || value === "true" || value === 1 || value === "1"
    }

    function responseMessage(payload, fallbackText) {
        if (!payload)
            return fallbackText
        if (payload.message && payload.message.length > 0)
            return payload.message
        if (payload.error && payload.error.length > 0)
            return payload.error
        if (payload.detail && payload.detail.length > 0)
            return payload.detail
        if (payload.status && payload.status.length > 0)
            return payload.status
        return fallbackText
    }

    function licenseRequest(method, path, payload, apiKey, callback) {
        const xhr = new XMLHttpRequest()
        const normalizedPath = path.startsWith("/") ? path : ("/" + path)
        xhr.open(method, licenseApiBaseUrl + normalizedPath)
        if (method !== "GET")
            xhr.setRequestHeader("Content-Type", "application/json")
        if (apiKey && apiKey.trim().length > 0)
            xhr.setRequestHeader("X-API-Key", apiKey.trim())

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return

            let payloadObject = null
            if (xhr.responseText && xhr.responseText.length > 0) {
                try {
                    payloadObject = JSON.parse(xhr.responseText)
                } catch (error) {
                    payloadObject = { message: xhr.responseText }
                }
            }

            callback(xhr.status, payloadObject)
        }

        if (payload !== undefined && payload !== null)
            xhr.send(JSON.stringify(payload))
        else
            xhr.send()
    }

    function requestLicenseValidation() {
        const licenseKey = appPreferences.licenseKey.trim()
        const macAddress = appPreferences.licenseMacAddress.trim()
        if (licenseKey.length === 0) {
            licenseValidateSuccess = false
            licenseValidateStatus = "请先输入授权码。"
            return
        }

        if (macAddress.length === 0) {
            licenseValidateSuccess = false
            licenseValidateStatus = "请先输入设备 MAC 地址。"
            return
        }

        licenseValidateBusy = true
        licenseValidateStatus = "正在验证授权..."
        licenseManager.validateAndStore(licenseKey, macAddress)
    }

    function requestLicenseCreation() {
        if (!developerMode) {
            licenseApplySuccess = false
            licenseApplyStatus = "当前不是开发模式，无法创建授权。"
            return
        }

        const applicant = appPreferences.licenseApplicant.trim()
        const source = appPreferences.licenseSource.trim()
        const validityDays = Math.max(1, parseInt(appPreferences.licenseValidityDays) || 365)
        appPreferences.licenseValidityDays = validityDays

        if (applicant.length === 0) {
            licenseApplySuccess = false
            licenseApplyStatus = "请先输入申请人名称。"
            return
        }

        if (source.length === 0) {
            licenseApplySuccess = false
            licenseApplyStatus = "请先输入来源。"
            return
        }

        licenseApplyBusy = true
        licenseApplyStatus = "正在创建授权..."
        latestCreatedLicenseKey = ""
        licenseRequest("POST", "/v1/licenses", {
            applicant: applicant,
            source: source,
            validity_days: validityDays
        }, "", function(statusCode, payload) {
            licenseApplyBusy = false
            const ok = statusCode >= 200 && statusCode < 300 && payload && toBooleanLike(payload.ok)
            licenseApplySuccess = ok
            if (ok) {
                latestCreatedLicenseKey = payload.license_key || ""
                if (latestCreatedLicenseKey.length > 0)
                    appPreferences.licenseDeleteKey = latestCreatedLicenseKey
                licenseApplyStatus = "创建成功："
                                   + (latestCreatedLicenseKey.length > 0 ? latestCreatedLicenseKey : "已返回成功状态")
                return
            }

            licenseApplyStatus = "创建失败：" + responseMessage(payload, "服务端返回异常。")
        })
    }

    function requestLicenseList() {
        if (!developerMode) {
            licenseListSuccess = false
            licenseListStatus = "当前不是开发模式，无法查询授权列表。"
            return
        }

        const page = Math.max(1, parseInt(appPreferences.licenseListPage) || 1)
        const pageSize = Math.max(1, Math.min(200, parseInt(appPreferences.licenseListPageSize) || 20))
        const statusValue = appPreferences.licenseListStatus.trim().length > 0
                            ? appPreferences.licenseListStatus.trim() : "all"
        const keywordValue = appPreferences.licenseListKeyword.trim()
        appPreferences.licenseListPage = page
        appPreferences.licenseListPageSize = pageSize
        appPreferences.licenseListStatus = statusValue

        const query = "?page=" + page
                      + "&page_size=" + pageSize
                      + "&status=" + encodeURIComponent(statusValue)
                      + "&keyword=" + encodeURIComponent(keywordValue)

        licenseListBusy = true
        licenseListStatus = "正在加载授权列表..."
        licenseRequest("GET", "/v1/licenses" + query, null, "", function(statusCode, payload) {
            licenseListBusy = false
            const ok = statusCode >= 200 && statusCode < 300
                       && (!payload || payload.ok === undefined || toBooleanLike(payload.ok))
            if (!ok) {
                licenseListSuccess = false
                licenseListStatus = "查询失败：" + responseMessage(payload, "服务端返回异常。")
                return
            }

            const items = extractLicenseItems(payload)
            licenseManageListModel.clear()
            for (let index = 0; index < items.length; ++index) {
                const entry = items[index]
                const key = entry.license_key || entry.licenseKey || ""
                licenseManageListModel.append({
                    licenseKey: key,
                    applicant: entry.applicant || "",
                    source: entry.source || "",
                    status: entry.status || "",
                    macAddress: entry.mac_address || "",
                    validUntil: entry.valid_until || entry.expire_at || entry.expires_at || "",
                    createdAt: entry.created_at || ""
                })
            }

            licenseListSuccess = true
            licenseListStatus = "查询完成，共 " + items.length + " 条。"
        })
    }

    function requestLicenseDelete(licenseKey, silentRefresh) {
        if (!developerMode) {
            licenseDeleteSuccess = false
            licenseDeleteStatus = "当前不是开发模式，无法删除授权。"
            return
        }

        const key = (licenseKey || appPreferences.licenseDeleteKey).trim()
        if (key.length === 0) {
            licenseDeleteSuccess = false
            licenseDeleteStatus = "请先输入要删除的授权码。"
            return
        }

        licenseDeleteBusy = true
        licenseDeleteStatus = "正在删除授权..."
        licenseRequest("DELETE", "/v1/licenses/" + encodeURIComponent(key), null, "", function(statusCode, payload) {
            licenseDeleteBusy = false
            const ok = statusCode >= 200 && statusCode < 300
            licenseDeleteSuccess = ok
            if (ok) {
                licenseDeleteStatus = "删除成功：" + key
                if (appPreferences.licenseDeleteKey === key)
                    appPreferences.licenseDeleteKey = ""
                if (silentRefresh)
                    requestLicenseList()
                return
            }

            licenseDeleteStatus = "删除失败：" + responseMessage(payload, "服务端返回异常。")
        })
    }

    function smartOverviewCards() {
        return [
            {
                title: "扫描范围",
                value: smartIndexManager.currentRootPath.length > 0
                       ? smartIndexManager.currentRootPath
                       : smartIndexManager.fullScanRoot,
                detail: "智能模式默认从系统根目录开始做第一轮骨架扫描"
            },
            {
                title: "已扫描文件夹",
                value: smartIndexManager.scannedDirectoryCount + " 个",
                detail: "待处理目录：" + smartIndexManager.pendingDirectoryCount + " 个"
            },
            {
                title: "已发现文件",
                value: smartIndexManager.scannedFileCount + " 个",
                detail: "这些扫描结果会作为后续检索和分析功能的基础数据"
            },
            {
                title: "当前扫描位置",
                value: smartIndexManager.currentScanPath.length > 0
                       ? smartIndexManager.currentScanPath
                       : "等待开始扫描",
                detail: smartIndexManager.scanning ? "扫描过程会持续推进到新的目录" : "进入智能模式会默认开始全盘扫描"
            },
            {
                title: "目录进度",
                value: smartIndexManager.scanProgressValue + " / " + smartIndexManager.scanProgressMaximum,
                detail: "总目录数会随着新目录被发现而动态增长"
            },
            {
                title: "跳过目录",
                value: smartIndexManager.skippedDirectoryCount + " 个",
                detail: "无权限目录和符号链接目录会先跳过，避免阻塞扫描"
            }
        ]
    }

    function smartFileCards() {
        return [
            {
                title: "扫描范围",
                value: smartIndexManager.currentRootPath.length > 0
                       ? smartIndexManager.currentRootPath
                       : smartIndexManager.fullScanRoot,
                detail: "第一阶段先做全盘骨架扫描，不做内容解析"
            },
            {
                title: "本轮任务进度",
                value: smartIndexManager.scanProgressValue + " / " + smartIndexManager.scanProgressMaximum,
                detail: "已扫描 " + smartIndexManager.scannedDirectoryCount + " 个文件夹"
            },
            {
                title: "已发现文件",
                value: smartIndexManager.scannedFileCount + " 个文件",
                detail: "用于建立后续内容提取、搜索和图谱的数据范围"
            },
            {
                title: "待处理目录",
                value: smartIndexManager.pendingDirectoryCount + " 个",
                detail: "目录队列会随着扫描深入不断变化"
            },
            {
                title: "当前扫描位置",
                value: smartIndexManager.currentScanPath.length > 0
                       ? smartIndexManager.currentScanPath
                       : "等待开始",
                detail: "便于观察当前扫描跑到哪一层目录"
            },
            {
                title: "当前状态",
                value: smartIndexManager.scanning ? "扫描中" : "已停止",
                detail: smartIndexManager.statusText
            }
        ]
    }

    function relationQuestionCards() {
        return [
            { title: "这个文件跟什么有关？", detail: "围绕文件节点向外扩展到客户、人物、主题、合同、报价、会议纪要等关联对象。" },
            { title: "这个项目有哪些材料？", detail: "把需求、报价、合同、设计稿、开发说明、交付包和售后记录聚成一条项目链。" },
            { title: "这个主题在哪些地方出现过？", detail: "跨目录追踪同一主题词在不同项目、会议记录和文档版本中的出现位置。" },
            { title: "这个客户对应过哪些合同和报价？", detail: "建立客户节点和合同、报价、发票、回款、会议记录之间的多对多关系。" },
            { title: "这个人名在哪些文档里出现？", detail: "把人名从正文、标题、批注和邮件元数据中抽出来，形成个人知识轨迹。" }
        ]
    }

    function smartGraphNodes() {
        return [
            { title: fileBrowser.currentFolderName, subtitle: "当前主题", x: 0.48, y: 0.42, size: 96, color: "#DDEEFF", border: "#BCD8FF" },
            { title: "合同", subtitle: "正式文件", x: 0.15, y: 0.18, size: 64, color: "#F8F2DE", border: "#EBD8A4" },
            { title: "报价", subtitle: "商务线索", x: 0.78, y: 0.16, size: 64, color: "#E7F6E8", border: "#B9E0BF" },
            { title: "会议纪要", subtitle: "过程记录", x: 0.12, y: 0.68, size: 72, color: "#FDEDE7", border: "#F5C3B4" },
            { title: "客户", subtitle: "关系主体", x: 0.76, y: 0.66, size: 72, color: "#F1EBFF", border: "#D6C8FF" },
            { title: "人名", subtitle: "关键角色", x: 0.38, y: 0.82, size: 60, color: "#EAF4FF", border: "#C9E0FF" },
            { title: "主题词", subtitle: "语义标签", x: 0.62, y: 0.84, size: 60, color: "#EEF8F1", border: "#CCE4D3" }
        ]
    }

    function smartGraphLinks() {
        return [
            [0, 1], [0, 2], [0, 3], [0, 4], [0, 5], [0, 6], [1, 4], [2, 4], [3, 5]
        ]
    }

    function isPathSelected(path) {
        return path && selectedPaths.indexOf(path) >= 0
    }

    function clearSelection() {
        selectedPaths = []
        selectedIndex = -1
        selectionAnchorPath = ""
        selectionLeadPath = ""
    }

    function setSelectionLead(index, path) {
        selectedIndex = index
        selectionLeadPath = path
    }

    function setSingleSelection(index, path) {
        if (!path || path.length === 0) {
            clearSelection()
            return
        }
        selectedPaths = [path]
        setSelectionLead(index, path)
        selectionAnchorPath = path
    }

    function selectEntry(index, path, modifiers) {
        if (index < 0 || !path || path.length === 0)
            return

        const anchorIndex = (modifiers & Qt.ShiftModifier) !== 0
                            ? fileBrowser.indexForPath(selectionAnchorPath) : -1
        // Qt maps ControlModifier to the Command key on macOS.
        const additive = (modifiers & Qt.ControlModifier) !== 0
        if (anchorIndex >= 0) {
            const start = Math.min(anchorIndex, index)
            const end = Math.max(anchorIndex, index)
            const next = additive ? selectedPaths.slice() : []
            for (let itemIndex = start; itemIndex <= end; ++itemIndex) {
                const itemPath = fileBrowser.pathAt(itemIndex)
                if (itemPath.length > 0 && next.indexOf(itemPath) < 0)
                    next.push(itemPath)
            }
            selectedPaths = next
            setSelectionLead(index, path)
            return
        }

        if (additive) {
            const next = selectedPaths.slice()
            const existingIndex = next.indexOf(path)
            if (existingIndex >= 0)
                next.splice(existingIndex, 1)
            else
                next.push(path)
            selectedPaths = next
            const lead = existingIndex < 0 ? path : (next[next.length - 1] || "")
            setSelectionLead(lead === path ? index : fileBrowser.indexForPath(lead), lead)
            selectionAnchorPath = lead
            return
        }

        setSingleSelection(index, path)
    }

    function ensureContextSelection(index, path) {
        if (!isPathSelected(path))
            setSingleSelection(index, path)
        else
            setSelectionLead(index, path)
    }

    function ensureSelectionValid() {
        const next = []
        for (let index = 0; index < selectedPaths.length; ++index) {
            const path = selectedPaths[index]
            if (fileBrowser.indexForPath(path) >= 0)
                next.push(path)
        }
        if (next.length === 0) {
            clearSelection()
            return
        }
        selectedPaths = next
        const lead = next.includes(selectionLeadPath) ? selectionLeadPath : next[next.length - 1]
        setSelectionLead(fileBrowser.indexForPath(lead), lead)
        if (!next.includes(selectionAnchorPath))
            selectionAnchorPath = lead
    }

    function selectAllEntries() {
        const next = []
        for (let index = 0; index < fileBrowser.itemCount; ++index) {
            const path = fileBrowser.pathAt(index)
            if (path.length > 0)
                next.push(path)
        }
        selectedPaths = next
        const lead = next[next.length - 1] || ""
        setSelectionLead(fileBrowser.indexForPath(lead), lead)
        selectionAnchorPath = lead
    }

    function moveSelection(delta, extendSelection) {
        if (fileBrowser.itemCount <= 0)
            return
        const nextIndex = selectedIndex >= 0
                          ? Math.max(0, Math.min(fileBrowser.itemCount - 1, selectedIndex + delta))
                          : (delta < 0 ? fileBrowser.itemCount - 1 : 0)
        selectEntry(nextIndex,
                    fileBrowser.pathAt(nextIndex),
                    extendSelection ? Qt.ShiftModifier : Qt.NoModifier)
    }

    function selectedName() {
        if (selectedCount !== 1)
            return ""
        const entry = fileBrowser.entryAt(fileBrowser.indexForPath(selectedPaths[0]))
        if (entry && entry.name)
            return entry.name
        const pieces = selectedPaths[0].split("/")
        return pieces.length > 0 ? pieces[pieces.length - 1] : selectedPaths[0]
    }

    function openSelected() {
        if (selectedCount !== 1)
            return
        runFileAction(fileBrowser.openPath(selectedPaths[0]))
    }

    function quickLookSelected() {
        if (selectedCount < 1)
            return
        runFileAction(fileBrowser.quickLook(selectedPaths[0]))
    }

    function copySelected() {
        if (selectedCount > 0)
            runFileAction(fileBrowser.copyEntriesToClipboard(selectedPaths))
    }

    function beginEntryDrag(index, path) {
        if (!path || path.length === 0)
            return

        let dragPaths = [path]
        if (!isPathSelected(path)) {
            if (index >= 0)
                setSingleSelection(index, path)
        } else {
            dragPaths = selectedPaths.slice()
        }

        if (!fileBrowser.startCopyDrag(dragPaths))
            showOperationError(fileBrowser.lastErrorMessage || "无法开始拖拽。")
    }

    function pathsFromDropUrls(urls) {
        const paths = []
        for (let index = 0; urls && index < urls.length; ++index) {
            const path = String(urls[index])
            if (path.length > 0 && paths.indexOf(path) < 0)
                paths.push(path)
        }
        return paths
    }

    function canCopyDroppedUrls(urls, targetDirectory) {
        return fileBrowser.canCopyEntriesToDirectory(pathsFromDropUrls(urls), targetDirectory)
    }

    function copyDroppedUrls(urls, targetDirectory) {
        const paths = pathsFromDropUrls(urls)
        const copied = runFileAction(fileBrowser.copyEntriesToDirectory(paths, targetDirectory))
        return copied
    }

    function copySelectedPaths() {
        if (selectedCount > 0)
            runFileAction(fileBrowser.copyTextToClipboard(selectedPaths.join("\n")))
    }

    function selectOperationResults() {
        const paths = fileBrowser.lastOperationPaths || []
        const visiblePaths = []
        for (let index = 0; index < paths.length; ++index) {
            if (fileBrowser.indexForPath(paths[index]) >= 0)
                visiblePaths.push(paths[index])
        }
        if (visiblePaths.length === 0) {
            clearSelection()
            return
        }
        selectedPaths = visiblePaths
        const lead = visiblePaths[visiblePaths.length - 1]
        setSelectionLead(fileBrowser.indexForPath(lead), lead)
        selectionAnchorPath = lead
    }

    function pasteClipboard(moveItems, targetPath) {
        const destination = targetPath && targetPath.length > 0 ? targetPath : fileBrowser.currentPath
        if (runFileAction(fileBrowser.pasteEntries(destination, moveItems)))
            selectOperationResults()
    }

    function duplicateSelected() {
        if (selectedCount > 0 && runFileAction(fileBrowser.duplicateEntries(selectedPaths)))
            selectOperationResults()
    }

    function revealSelected() {
        if (selectedCount === 1)
            runFileAction(fileBrowser.revealInFinder(selectedPaths[0]))
    }

    function sendViaAirDrop(paths) {
        // Let the native context menu close before opening the sharing sheet.
        Qt.callLater(() => window.runFileAction(fileBrowser.sendViaAirDrop(paths)))
    }

    function renameSelected() {
        if (selectedCount === 1)
            requestRename(selectedPaths[0], selectedName())
    }

    function trashSelected() {
        if (selectedCount < 1)
            return
        const paths = selectedPaths.slice()
        if (runFileAction(fileBrowser.moveEntriesToTrash(paths)))
            clearSelection()
    }

    function clearSearchOrSelection() {
        if (searchField.text.length > 0 || fileBrowser.filterText.length > 0)
            clearFolderSearch()
        else
            clearSelection()
    }

    function applyFolderSearch() {
        searchDebounce.stop()
        fileBrowser.filterText = searchField.text.trim()
    }

    function clearFolderSearch() {
        searchDebounce.stop()
        searchField.clear()
        fileBrowser.filterText = ""
    }

    function openEverythingSearch(query) {
        everythingSearchQuery = query
        settingsPageActive = false
        smartSidebarSelection = "everythingSearch"
        sidebarMode = "smart"
        ++everythingSearchFocusRequest
    }

    function openSemanticSearch(query) {
        semanticSearchDraft = query
        smartSidebarSelection = "semanticSearch"
        smartIndexManager.searchSemanticInBackground(query)
    }

    function focusFileView() {
        if (workspaceLoader.item && !smartModeActive && !settingsPageActive)
            workspaceLoader.item.focusFiles()
    }

    function sortTitle(field) {
        switch (field) {
        case "modified": return "修改日期"
        case "size": return "大小"
        case "kind": return "种类"
        default: return "名称"
        }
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
        ensureContextSelection(fileBrowser.indexForPath(path), path)
        contextEntryPath = path
        contextEntryName = name
        contextEntryIsDir = isDir
        contextMenuParentPath = isDir
                                ? path
                                : (parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath)
        popupMenuAt(entryContextMenu)
    }

    function openBackgroundContextMenu(parentPath) {
        clearSelection()
        contextEntryPath = ""
        contextEntryName = ""
        contextEntryIsDir = false
        contextMenuParentPath = parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath
        popupMenuAt(backgroundContextMenu)
    }

    function requestRename(path, name) {
        renameDialog.targetPath = path
        renameDialog.originalName = name
        const browserIndex = fileBrowser.indexForPath(path)
        const entry = browserIndex >= 0 ? fileBrowser.entryAt(browserIndex) : null
        renameDialog.targetIsDirectory = entry ? entry.isDir : false
        renameField.text = name
        renameDialog.open()
    }

    function requestNewFolder(parentPath) {
        newFolderDialog.parentPath = parentPath && parentPath.length > 0 ? parentPath : fileBrowser.currentPath
        newFolderField.text = fileBrowser.suggestedFolderName(newFolderDialog.parentPath)
        newFolderDialog.open()
    }

    Timer {
        id: searchDebounce
        interval: 160
        repeat: false
        onTriggered: window.applyFolderSearch()
    }

    Action {
        id: newFolderAction
        text: "新建文件夹"
        shortcut: "Ctrl+Shift+N"
        enabled: window.browserCommandsEnabled
        onTriggered: window.requestNewFolder(fileBrowser.currentPath)
    }

    Action {
        id: openAction
        text: "打开"
        shortcut: StandardKey.Open
        enabled: window.browserCommandsEnabled && !window.browserTextInputActive && window.selectedCount === 1
        onTriggered: window.openSelected()
    }

    Action {
        id: quickLookAction
        text: "快速查看"
        shortcut: "Space"
        enabled: window.browserCommandsEnabled && !window.browserTextInputActive && window.selectedCount > 0
        onTriggered: window.quickLookSelected()
    }

    Action {
        id: renameAction
        text: "重命名…"
        shortcut: "Return"
        enabled: window.browserCommandsEnabled && !window.browserTextInputActive && window.selectedCount === 1
        onTriggered: window.renameSelected()
    }

    Action {
        id: copyAction
        text: "复制"
        shortcut: StandardKey.Copy
        enabled: window.browserCommandsEnabled && !window.browserTextInputActive && window.selectedCount > 0
        onTriggered: window.copySelected()
    }

    Action {
        id: pasteAction
        text: "粘贴项目"
        shortcut: StandardKey.Paste
        enabled: window.browserCommandsEnabled && !window.browserTextInputActive && fileBrowser.canPaste
        onTriggered: window.pasteClipboard(false)
    }

    Action {
        id: movePasteAction
        text: "将项目移到这里"
        shortcut: Qt.platform.os === "osx" ? "Ctrl+Alt+V" : "Ctrl+Shift+V"
        enabled: window.browserCommandsEnabled && !window.browserTextInputActive && fileBrowser.canPaste
        onTriggered: window.pasteClipboard(true)
    }

    Action {
        id: duplicateAction
        text: window.selectedCount > 1 ? ("制作 " + window.selectedCount + " 个副本") : "制作副本"
        shortcut: "Ctrl+D"
        enabled: window.browserCommandsEnabled && !window.browserTextInputActive && window.selectedCount > 0
        onTriggered: window.duplicateSelected()
    }

    Action {
        id: selectAllAction
        text: "全选"
        shortcut: StandardKey.SelectAll
        enabled: window.storageCleanupActive
                 ? window.storageCleanupCommandsEnabled && window.activeStorageCleanupPage.canSelectAllVisible
                 : window.browserCommandsEnabled && !window.browserTextInputActive && fileBrowser.itemCount > 0
        onTriggered: {
            if (window.activeStorageCleanupPage)
                window.activeStorageCleanupPage.selectAllVisible()
            else
                window.selectAllEntries()
        }
    }

    Action {
        id: trashAction
        text: {
            const count = window.activeStorageCleanupPage
                        ? window.activeStorageCleanupPage.selectedEntries.length : window.selectedCount
            return count > 1 ? "将 " + count + " 个项目移到废纸篓" : "移到废纸篓"
        }
        shortcut: "Ctrl+Backspace"
        enabled: window.storageCleanupActive
                 ? window.storageCleanupCommandsEnabled && window.activeStorageCleanupPage.selectedEntries.length > 0
                 : window.browserCommandsEnabled && !window.browserTextInputActive && window.selectedCount > 0
        onTriggered: {
            if (window.activeStorageCleanupPage)
                window.activeStorageCleanupPage.reviewSelection()
            else
                window.trashSelected()
        }
    }

    Action {
        id: findAction
        text: "查找"
        shortcut: StandardKey.Find
        enabled: window.browserCommandsEnabled
        onTriggered: {
            searchField.forceActiveFocus()
            searchField.selectAll()
        }
    }

    Action {
        id: everythingSearchAction
        text: "全盘快搜"
        shortcut: "Ctrl+Alt+F"
        onTriggered: window.openEverythingSearch("")
    }

    Action {
        id: storageCleanupAction
        text: "空间优化"
        onTriggered: {
            window.settingsPageActive = false
            window.smartSidebarSelection = "storageCleanup"
            window.sidebarMode = "smart"
        }
    }

    Action {
        id: editPathAction
        text: "编辑路径"
        shortcut: "Ctrl+L"
        enabled: window.browserCommandsEnabled
        onTriggered: breadcrumbBar.beginEditing()
    }

    Action {
        id: goToFolderAction
        text: "前往文件夹…"
        shortcut: "Ctrl+Shift+G"
        enabled: window.browserCommandsEnabled
        onTriggered: {
            goToFolderField.text = fileBrowser.currentPath
            goToFolderDialog.open()
        }
    }

    Action {
        id: goBackAction
        text: "后退"
        shortcut: Qt.platform.os === "osx" ? "Ctrl+[" : "Alt+Left"
        enabled: window.browserCommandsEnabled && fileBrowser.canGoBack
        onTriggered: fileBrowser.goBack()
    }

    Action {
        id: goForwardAction
        text: "前进"
        shortcut: Qt.platform.os === "osx" ? "Ctrl+]" : "Alt+Right"
        enabled: window.browserCommandsEnabled && fileBrowser.canGoForward
        onTriggered: fileBrowser.goForward()
    }

    Action {
        id: goUpAction
        text: "上层文件夹"
        shortcut: Qt.platform.os === "osx" ? "Ctrl+Up" : "Alt+Up"
        enabled: window.browserCommandsEnabled && fileBrowser.currentPath !== "/"
        onTriggered: fileBrowser.goUp()
    }

    Action {
        id: openWithKeyboardAction
        text: "打开所选项目"
        shortcut: Qt.platform.os === "osx" ? "Ctrl+Down" : "Alt+Down"
        enabled: openAction.enabled
        onTriggered: window.openSelected()
    }

    Action {
        id: refreshAction
        text: "重新载入"
        shortcut: StandardKey.Refresh
        enabled: window.browserCommandsEnabled
        onTriggered: fileBrowser.refresh()
    }

    Action {
        id: escapeAction
        text: "取消"
        shortcut: "Escape"
        enabled: window.browserCommandsEnabled && !window.browserTextInputActive
                 && (searchField.text.length > 0 || window.selectedCount > 0)
        onTriggered: window.clearSearchOrSelection()
    }

    Action {
        id: listViewAction
        text: "以列表显示"
        shortcut: "Ctrl+2"
        checkable: true
        checked: window.viewMode === "list"
        enabled: window.browserCommandsEnabled
        onTriggered: window.viewMode = "list"
    }

    Action {
        id: gridViewAction
        text: "以图标显示"
        shortcut: "Ctrl+1"
        checkable: true
        checked: window.viewMode === "grid"
        enabled: window.browserCommandsEnabled
        onTriggered: window.viewMode = "grid"
    }

    Action {
        id: columnViewAction
        text: "以分栏显示"
        shortcut: "Ctrl+3"
        checkable: true
        checked: window.viewMode === "columns"
        enabled: window.browserCommandsEnabled
        onTriggered: window.viewMode = "columns"
    }

    Action {
        id: galleryViewAction
        text: "以画廊显示"
        shortcut: "Ctrl+4"
        checkable: true
        checked: window.viewMode === "gallery"
        enabled: window.browserCommandsEnabled
        onTriggered: window.viewMode = "gallery"
    }

    Action {
        id: hiddenFilesAction
        text: "显示隐藏文件"
        shortcut: "Ctrl+Shift+."
        checkable: true
        checked: fileBrowser.showHiddenFiles
        enabled: window.browserCommandsEnabled
        onTriggered: fileBrowser.showHiddenFiles = !fileBrowser.showHiddenFiles
    }

    Action {
        id: sidebarAction
        text: window.sidebarVisible ? "隐藏边栏" : "显示边栏"
        shortcut: "Ctrl+Alt+S"
        checkable: true
        checked: window.sidebarVisible
        onTriggered: window.sidebarVisible = !window.sidebarVisible
    }

    Action {
        id: settingsAction
        text: "设置…"
        shortcut: StandardKey.Preferences
        onTriggered: {
            window.settingsPageActive = true
            window.settingsSelection = "general"
        }
    }

    Component.onCompleted: {
        ensureLicenseMacAddress()
        if (licenseManager.storedLicenseKey.length > 0)
            appPreferences.licenseKey = licenseManager.storedLicenseKey
        if (licenseManager.storedMacAddress.length > 0)
            appPreferences.licenseMacAddress = licenseManager.storedMacAddress
        ensureSettingsSelectionVisible()
        if (appPreferences.defaultViewMode === "grid" || appPreferences.defaultViewMode === "columns"
                || appPreferences.defaultViewMode === "gallery")
            window.viewMode = appPreferences.defaultViewMode
        window.sidebarWidth = Math.max(180, Math.min(360, appPreferences.preferredSidebarWidth))
        window.sidebarVisible = appPreferences.sidebarVisible
        fileBrowser.sortField = appPreferences.sortField
        fileBrowser.sortAscending = appPreferences.sortAscending
        fileBrowser.showHiddenFiles = appPreferences.showHiddenFiles
        window.sidebarMode = appPreferences.startupSidebarMode === "smart" ? "smart" : "regular"
        if (smartModeActive && appPreferences.autoStartSmartScan
                && !smartIndexManager.scanning && !smartIndexManager.indexing
                && !smartIndexManager.hasScanResults)
            smartIndexManager.startScan(fileBrowser.currentPath)
        const availableWidth = Screen.desktopAvailableWidth || Screen.width
        const availableHeight = Screen.desktopAvailableHeight || Screen.height
        x = Math.max(0, Math.round((availableWidth - width) / 2))
        y = Math.max(24, Math.round((availableHeight - height) / 2))
        if (!developerMode)
            licenseManager.performStartupCheck()
    }

    menuBar: MenuBar {
        Menu {
            title: "文件"

            MenuItem { action: newFolderAction }
            MenuSeparator {}
            MenuItem { action: openAction }
            MenuItem { action: quickLookAction }
            MenuItem { action: renameAction }
            MenuItem { action: duplicateAction }
            MenuSeparator {}
            MenuItem { action: trashAction }
            MenuSeparator {}
            MenuItem { action: settingsAction }
        }

        Menu {
            title: "编辑"

            MenuItem { action: copyAction }
            MenuItem { action: pasteAction }
            MenuItem { action: movePasteAction }
            MenuSeparator {}
            MenuItem { action: selectAllAction }
            MenuSeparator {}
            MenuItem { action: findAction }
            MenuItem { action: everythingSearchAction }
        }

        Menu {
            title: "显示"

            MenuItem { action: gridViewAction }
            MenuItem { action: listViewAction }
            MenuItem { action: columnViewAction }
            MenuItem { action: galleryViewAction }
            MenuSeparator {}

            Menu {
                title: "排序方式"

                MenuItem {
                    text: "名称"
                    checkable: true
                    checked: fileBrowser.sortField === "name"
                    onTriggered: fileBrowser.sortBy("name")
                }
                MenuItem {
                    text: "修改日期"
                    checkable: true
                    checked: fileBrowser.sortField === "modified"
                    onTriggered: fileBrowser.sortBy("modified")
                }
                MenuItem {
                    text: "大小"
                    checkable: true
                    checked: fileBrowser.sortField === "size"
                    onTriggered: fileBrowser.sortBy("size")
                }
                MenuItem {
                    text: "种类"
                    checkable: true
                    checked: fileBrowser.sortField === "kind"
                    onTriggered: fileBrowser.sortBy("kind")
                }
            }

            MenuSeparator {}
            MenuItem { action: hiddenFilesAction }
            MenuItem { action: sidebarAction }
            MenuItem { action: refreshAction }
        }

        Menu {
            title: "前往"

            MenuItem { action: goBackAction }
            MenuItem { action: goForwardAction }
            MenuItem { action: goUpAction }
            MenuSeparator {}
            MenuItem { action: editPathAction }
            MenuItem { action: goToFolderAction }
        }

        Menu {
            title: "工具"

            MenuItem { action: storageCleanupAction }
        }
    }

    header: Rectangle {
        id: titleToolbar

        height: window.smartModeActive && !window.settingsPageActive
                ? Math.max(36, window.nativeTitlebarHeight + 8)
                : Math.max(56, window.nativeTitlebarHeight + 28)
        color: window.chromeFill
        readonly property color groupFill: window.withAlpha(window.palette.windowText,
                                                            window.darkAppearance ? 0.10 : 0.045)
        readonly property int toolbarIconSize: 16
        readonly property string toolbarIconWeight: "regular"
        // Full-height SF Symbols use a lighter weight to match the view glyphs.
        readonly property string toolbarOutlineIconWeight: "light"
        readonly property color toolbarIconColor: window.withAlpha(window.palette.buttonText, 0.64)

        Rectangle {
            visible: window.sidebarVisible
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: window.sidebarWidth
            color: window.sidebarFill
        }

        Rectangle {
            visible: window.sidebarVisible
            readonly property real hairline: Math.max(0.5, 1 / Screen.devicePixelRatio)
            x: Math.round(window.sidebarWidth) - hairline
            width: hairline
            height: parent.height
            color: window.separatorColor
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.max(0.5, 1 / Screen.devicePixelRatio)
            color: window.separatorColor
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.ArrowCursor
            onPressed: mouse => {
                if (mouse.button === Qt.LeftButton)
                    window.beginWindowDrag()
            }
        }

        RowLayout {
            visible: !window.smartModeActive && !window.settingsPageActive
            anchors.fill: parent
            anchors.leftMargin: window.sidebarVisible
                                ? Math.max(titlebarInset, window.sidebarWidth + 10)
                                : titlebarInset
            anchors.rightMargin: 14
            anchors.topMargin: 9
            anchors.bottomMargin: 9
            spacing: 8

            Item {
                Layout.fillWidth: true
                Layout.preferredWidth: 430
                Layout.minimumWidth: 188
                Layout.maximumWidth: 580
                Layout.preferredHeight: 34

                RowLayout {
                    anchors.fill: parent
                    spacing: 4

                    FinderToolButton {
                        Layout.preferredWidth: 34
                        Layout.fillHeight: true
                        symbolName: "sidebar.leading"
                        fallbackSymbolName: "sidebar.left"
                        iconSize: titleToolbar.toolbarIconSize
                        iconWeight: titleToolbar.toolbarOutlineIconWeight
                        checkable: true
                        checked: window.sidebarVisible
                        activeColor: window.navigationTint
                        normalColor: window.navigationTint
                        Accessible.name: window.sidebarVisible ? "隐藏边栏" : "显示边栏"
                        onClicked: window.sidebarVisible = !window.sidebarVisible

                        ToolTip.visible: hovered
                        ToolTip.text: window.sidebarVisible ? "隐藏边栏" : "显示边栏"
                        ToolTip.delay: 500
                    }

                    FinderNavigationControl {
                        Layout.fillHeight: true
                        iconSize: titleToolbar.toolbarIconSize
                        iconWeight: "semibold"
                        iconColor: window.navigationTint
                        activeIconColor: window.navigationTint
                        canGoBack: fileBrowser.canGoBack
                        canGoForward: fileBrowser.canGoForward
                        onBackRequested: fileBrowser.goBack()
                        onForwardRequested: fileBrowser.goForward()
                    }

                    FinderBreadcrumbBar {
                        id: breadcrumbBar
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        embedded: true
                        currentPath: fileBrowser.currentPath
                        canGoUp: fileBrowser.currentPath !== "/"
                        onPathChosen: path => fileBrowser.setCurrentPath(path)
                        onPathSubmitted: path => window.runFileAction(fileBrowser.openPath(path))
                        onUpRequested: fileBrowser.goUp()
                        onCopyPathRequested: path => window.runFileAction(fileBrowser.copyPathToClipboard(path))
                        onOpenTerminalRequested: path => window.runFileAction(fileBrowser.openTerminalAtPath(path))
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            FinderToolButton {
                Layout.preferredHeight: 34
                symbolName: "arrow.up.arrow.down"
                iconSize: titleToolbar.toolbarIconSize
                normalColor: window.navigationTint
                Accessible.name: "排序"
                onClicked: sortMenu.popup()

                ToolTip.visible: hovered
                ToolTip.text: "排序：" + window.sortTitle(fileBrowser.sortField)
                ToolTip.delay: 500
            }

            FinderModeSwitcher {
                Layout.preferredHeight: 34
                iconSize: titleToolbar.toolbarIconSize
                iconWeight: titleToolbar.toolbarIconWeight
                backgroundColor: titleToolbar.groupFill
                borderColor: "transparent"
                selectionColor: window.darkAppearance ? "#48484A" : window.contentFill
                selectionBorderColor: window.separatorColor
                iconColor: titleToolbar.toolbarIconColor
                activeIconColor: window.navigationTint
                currentMode: window.viewMode
                onModeChosen: mode => window.viewMode = mode
            }

            FinderSearchField {
                id: searchField
                Layout.fillWidth: true
                Layout.minimumWidth: 116
                Layout.preferredWidth: 180
                Layout.maximumWidth: 232
                Layout.preferredHeight: 34
                accentColor: window.accentColor
                placeholderText: "搜索此文件夹"
                shortcutHint: Qt.platform.os === "osx" ? "⌘F" : "Ctrl+F"
                Accessible.description: "在“" + fileBrowser.currentFolderName + "”中按名称搜索"

                onTextEdited: searchDebounce.restart()
                onAccepted: window.applyFolderSearch()
                onSearchButtonPressed: window.applyFolderSearch()
                onClearButtonPressed: window.clearFolderSearch()

                Keys.onDownPressed: event => {
                    if (inputMethodComposing || event.modifiers !== Qt.NoModifier) {
                        event.accepted = false
                        return
                    }
                    window.applyFolderSearch()
                    if (fileBrowser.itemCount > 0) {
                        if (window.selectedCount === 0)
                            window.moveSelection(1, false)
                        window.focusFileView()
                    }
                }

                Keys.onEscapePressed: event => {
                    if (inputMethodComposing) {
                        event.accepted = false
                        return
                    }
                    window.clearFolderSearch()
                    window.focusFileView()
                    event.accepted = true
                }
            }

            FinderToolButton {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                action: everythingSearchAction
                symbolName: "magnifyingglass.circle"
                iconSize: 19
                Accessible.name: "全盘快搜"
                ToolTip.visible: hovered
                ToolTip.text: Qt.platform.os === "osx" ? "全盘快搜  ⌥⌘F" : "全盘快搜  Ctrl+Alt+F"
                ToolTip.delay: 500
            }
        }

        RowLayout {
            visible: window.smartModeActive && !window.settingsPageActive
            anchors.fill: parent
            anchors.leftMargin: window.sidebarVisible
                                ? Math.max(titlebarInset, window.sidebarWidth + 14)
                                : titlebarInset
            anchors.rightMargin: 14
            anchors.topMargin: 4
            anchors.bottomMargin: 4
            spacing: 6

            FinderToolButton {
                visible: !window.sidebarVisible
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                symbolName: "sidebar.leading"
                fallbackSymbolName: "sidebar.left"
                iconSize: 16
                Accessible.name: "显示边栏"
                onClicked: window.sidebarVisible = true
                ToolTip.visible: hovered
                ToolTip.text: "显示边栏"
                ToolTip.delay: 500
            }

            MacSymbolIcon {
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
                pointSize: 16
                symbolName: window.storageCleanupActive ? "internaldrive"
                            : (window.everythingSearchActive ? "magnifyingglass" : "sparkles")
                tintColor: window.accentColor
                visible: !window.localSearchActive
            }

            Label {
                Layout.fillWidth: true
                text: window.smartSelectionTitle()
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: window.textPrimary
                opacity: window.localSearchActive ? 0 : 1
                Accessible.ignored: window.localSearchActive
            }

            FinderToolButton {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                symbolName: "folder"
                iconSize: 16
                Accessible.name: "返回文件浏览"
                onClicked: window.sidebarMode = "regular"
                ToolTip.visible: hovered
                ToolTip.text: "返回文件浏览"
                ToolTip.delay: 500
            }

            Rectangle {
                visible: !window.storageCleanupActive
                         && (!window.localSearchActive || smartIndexManager.scanning || smartIndexManager.indexing)
                radius: 6
                color: window.everythingSearchActive ? "transparent"
                       : (smartIndexManager.scanning || smartIndexManager.indexing)
                       ? window.withAlpha(window.successColor, 0.14)
                       : window.hoverColor
                border.color: window.everythingSearchActive ? "transparent"
                              : (smartIndexManager.scanning || smartIndexManager.indexing)
                              ? window.withAlpha(window.successColor, 0.28)
                              : window.surfaceBorder
                Layout.preferredHeight: 20
                Layout.preferredWidth: smartHeaderStatus.implicitWidth + 14

                Label {
                    id: smartHeaderStatus
                    anchors.centerIn: parent
                    text: window.everythingSearchActive
                          ? (globalSearchManager.everythingSearching ? "搜索中…" : "本机搜索")
                          : (smartIndexManager.scanning || smartIndexManager.indexing)
                          ? (smartIndexManager.indexing
                             ? ("已处理 " + smartIndexManager.processedFileCount + " / "
                                + smartIndexManager.queuedFileCount)
                             : ("已发现 " + smartIndexManager.scannedFileCount + " 项"))
                          : (smartIndexManager.indexedFileCount > 0
                             ? ("分析覆盖 " + smartIndexManager.intelligenceScore + "%")
                             : "本地分析")
                    font.pixelSize: 11
                    color: window.everythingSearchActive ? window.textTertiary
                           : (smartIndexManager.scanning || smartIndexManager.indexing)
                           ? window.successColor : window.textSecondary
                }

                ToolTip.visible: smartHeaderStatusMouse.containsMouse
                ToolTip.text: window.everythingSearchActive
                              ? "按名称定位本机文件与文件夹"
                              : (smartIndexManager.scanning || smartIndexManager.indexing)
                              ? smartIndexManager.statusText
                              : (smartIndexManager.indexedFileCount > 0
                                 ? ("已分析 " + smartIndexManager.indexedFileCount
                                    + " 个文件 · 正文可搜 " + smartIndexManager.extractedTextFileCount + " 个")
                                 : "选择一个文件夹开始，本地处理且不上传内容")
                ToolTip.delay: 500

                MouseArea {
                    id: smartHeaderStatusMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                }
            }
        }

        RowLayout {
            visible: window.settingsPageActive
            anchors.fill: parent
            anchors.leftMargin: window.sidebarVisible
                                ? Math.max(titlebarInset, window.sidebarWidth + 14)
                                : titlebarInset
            anchors.rightMargin: 14
            anchors.topMargin: 7
            anchors.bottomMargin: 7
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                radius: 8
                color: window.withAlpha(window.palette.windowText,
                                        window.darkAppearance ? 0.12 : 0.06)
                border.color: "transparent"

                MacSymbolIcon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    pointSize: 16
                    symbolName: "gearshape"
                    tintColor: window.textSecondary
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 34

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 2

                    Label {
                        text: "设置"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: window.settingsSelectionTitle() + " · " + window.settingsSelectionSubtitle()
                        font.pixelSize: 11
                        color: window.textSecondary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }

            Button {
                text: "返回"
                onClicked: window.settingsPageActive = false
            }
        }
    }

    Connections {
        target: fileBrowser

        function onCurrentPathChanged() {
            window.clearSelection()
            searchDebounce.stop()
            if (searchField.text.length > 0)
                searchField.text = ""
            if (fileBrowser.filterText.length > 0)
                fileBrowser.filterText = ""
        }

        function onFilterTextChanged() {
            if (!searchField.activeFocus && searchField.text !== fileBrowser.filterText)
                searchField.text = fileBrowser.filterText
        }

        function onItemCountChanged() {
            window.ensureSelectionValid()
        }

        function onSortChanged() {
            appPreferences.sortField = fileBrowser.sortField
            appPreferences.sortAscending = fileBrowser.sortAscending
            window.ensureSelectionValid()
        }

        function onShowHiddenFilesChanged() {
            appPreferences.showHiddenFiles = fileBrowser.showHiddenFiles
        }
    }

    ListModel {
        id: smartSidebarModel

        ListElement {
            title: "智能中心"
            section: "智能工作台"
            symbolName: "sparkles"
            smartKey: "overviewDashboard"
        }
        ListElement {
            title: "整理建议"
            section: "智能工作台"
            symbolName: "wand.and.stars"
            smartKey: "overviewFiles"
        }
        ListElement {
            title: "空间优化"
            section: "智能工作台"
            symbolName: "internaldrive"
            smartKey: "storageCleanup"
        }
        ListElement {
            title: "全盘快搜"
            section: "搜索"
            symbolName: "magnifyingglass.circle"
            smartKey: "everythingSearch"
        }
        ListElement {
            title: "智能搜索"
            section: "搜索"
            symbolName: "magnifyingglass"
            smartKey: "semanticSearch"
        }
        ListElement {
            title: "文件快搜"
            section: "搜索"
            symbolName: "doc.text.magnifyingglass"
            smartKey: "fileSearch"
        }
        ListElement {
            title: "文件地图"
            section: "探索"
            symbolName: "point.3.connected.trianglepath.dotted"
            smartKey: "relationGraph"
        }
    }

    ListModel {
        id: settingsSidebarModel

        ListElement {
            title: "常规"
            subtitle: "启动与基础行为"
            symbolName: "slider.horizontal.3"
            settingsKey: "general"
            devOnly: false
        }
        ListElement {
            title: "浏览"
            subtitle: "视图与侧边栏"
            symbolName: "sidebar.left"
            settingsKey: "browse"
            devOnly: false
        }
        ListElement {
            title: "智能分析"
            subtitle: "本地索引与隐私"
            symbolName: "tray.and.arrow.down"
            settingsKey: "smart"
            devOnly: false
        }
        ListElement {
            title: "授权"
            subtitle: "授权激活与设备绑定"
            symbolName: "checkmark.seal"
            settingsKey: "licenseActivate"
            devOnly: false
        }
        ListElement {
            title: "申请授权"
            subtitle: "创建授权码"
            symbolName: "key.horizontal"
            settingsKey: "licenseApply"
            devOnly: true
        }
        ListElement {
            title: "管理授权"
            subtitle: "查询授权列表"
            symbolName: "list.clipboard"
            settingsKey: "licenseManage"
            devOnly: true
        }
        ListElement {
            title: "删除授权"
            subtitle: "按授权码删除"
            symbolName: "trash"
            settingsKey: "licenseDelete"
            devOnly: true
        }
        ListElement {
            title: "关于"
            subtitle: "版本与路径"
            symbolName: "info.circle"
            settingsKey: "about"
            devOnly: false
        }
    }

    ListModel {
        id: licenseManageListModel
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            id: sidebarPane
            visible: window.sidebarVisible
            Layout.preferredWidth: visible ? window.sidebarWidth : 0
            Layout.minimumWidth: visible ? window.sidebarWidth : 0
            Layout.maximumWidth: visible ? window.sidebarWidth : 0
            Layout.fillHeight: true
            clip: true

            Rectangle {
                anchors.fill: parent
                color: window.sidebarFill
            }

            Rectangle {
                anchors.right: parent.right
                width: 1
                height: parent.height
                color: window.separatorColor
            }

            Item {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                width: 8
                z: 20

                HoverHandler {
                    cursorShape: Qt.SplitHCursor
                }

                DragHandler {
                    id: sidebarResizeHandler
                    target: null
                    property real initialWidth: window.sidebarWidth
                    onActiveChanged: {
                        if (active)
                            initialWidth = window.sidebarWidth
                    }
                    onTranslationChanged: {
                        if (active)
                            window.sidebarWidth = Math.max(180, Math.min(360, initialWidth + translation.x))
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 8
                anchors.bottomMargin: 0
                spacing: 4

                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: window.smartModeActive ? smartSidebarComponent : regularSidebarComponent
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 70
                    radius: 0
                    color: "transparent"
                    border.color: "transparent"

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 1
                        color: window.separatorColor
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 8
                        anchors.bottomMargin: 8
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Label {
                                text: "目录模式"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: window.textTertiary
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            FinderToolButton {
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                symbolName: window.settingsPageActive ? "gearshape.fill" : "gearshape"
                                iconSize: 14
                                checked: window.settingsPageActive
                                activeColor: window.accentColor
                                Accessible.name: "设置"
                                ToolTip.visible: hovered
                                ToolTip.text: "设置"
                                ToolTip.delay: 500
                                onClicked: {
                                    window.settingsPageActive = true
                                    window.settingsSelection = "general"
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: 7
                            color: window.withAlpha(window.palette.windowText,
                                                    window.darkAppearance ? 0.12 : 0.07)
                            border.color: window.withAlpha(window.palette.windowText,
                                                           window.darkAppearance ? 0.20 : 0.11)

                            Rectangle {
                                width: (parent.width - 4) / 2
                                height: parent.height - 4
                                radius: 5
                                x: window.smartModeActive ? width + 2 : 2
                                y: 2
                                color: window.palette.button
                                border.color: window.withAlpha(window.palette.windowText,
                                                               window.darkAppearance ? 0.22 : 0.15)

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 2
                                spacing: 0

                                AbstractButton {
                                    id: regularModeButton
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    focusPolicy: Qt.TabFocus
                                    Accessible.name: "常规文件浏览"
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.checkable: true
                                    Accessible.checked: !window.smartModeActive

                                    background: Rectangle {
                                        radius: 5
                                        color: "transparent"
                                        border.color: regularModeButton.visualFocus ? window.accentColor : "transparent"
                                    }

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        MacSymbolIcon {
                                            width: 13
                                            height: 13
                                            pointSize: 13
                                            weight: "medium"
                                            symbolName: "folder"
                                            tintColor: window.smartModeActive ? window.textSecondary : window.accentColor
                                        }

                                        Label {
                                            text: "常规"
                                            font.pixelSize: 12
                                            font.weight: window.smartModeActive ? Font.Medium : Font.DemiBold
                                            color: window.smartModeActive ? window.textSecondary : window.textPrimary
                                        }
                                    }

                                    onClicked: {
                                        window.settingsPageActive = false
                                        window.sidebarMode = "regular"
                                    }
                                }

                                AbstractButton {
                                    id: smartModeButton
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    focusPolicy: Qt.TabFocus
                                    Accessible.name: "智能工作台"
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.checkable: true
                                    Accessible.checked: window.smartModeActive

                                    background: Rectangle {
                                        radius: 5
                                        color: "transparent"
                                        border.color: smartModeButton.visualFocus ? window.accentColor : "transparent"
                                    }

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        MacSymbolIcon {
                                            width: 13
                                            height: 13
                                            pointSize: 13
                                            weight: "medium"
                                            symbolName: "sparkles"
                                            tintColor: window.smartModeActive ? window.accentColor : window.textSecondary
                                        }

                                        Label {
                                            text: "智能"
                                            font.pixelSize: 12
                                            font.weight: window.smartModeActive ? Font.DemiBold : Font.Medium
                                            color: window.smartModeActive ? window.textPrimary : window.textSecondary
                                        }
                                    }

                                    onClicked: {
                                        window.settingsPageActive = false
                                        window.sidebarMode = "smart"
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: contentPane
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: window.contentFill

            Loader {
                id: workspaceLoader
                anchors.fill: parent
                sourceComponent: window.settingsPageActive
                                 ? settingsWorkspaceComponent
                                 : (window.smartModeActive ? smartWorkspaceComponent : regularWorkspaceComponent)
            }
        }
    }

    Menu {
        id: sortMenu
        title: "排序方式"
        popupType: Qt.platform.os === "osx" ? Popup.Native : (Qt.platform.pluginName !== "wayland" ? Popup.Window : Popup.Item)

        MenuItem {
            text: "名称"
            checkable: true
            checked: fileBrowser.sortField === "name"
            onTriggered: fileBrowser.sortBy("name")
        }

        MenuItem {
            text: "修改日期"
            checkable: true
            checked: fileBrowser.sortField === "modified"
            onTriggered: fileBrowser.sortBy("modified")
        }

        MenuItem {
            text: "大小"
            checkable: true
            checked: fileBrowser.sortField === "size"
            onTriggered: fileBrowser.sortBy("size")
        }

        MenuItem {
            text: "种类"
            checkable: true
            checked: fileBrowser.sortField === "kind"
            onTriggered: fileBrowser.sortBy("kind")
        }

        MenuSeparator {}

        MenuItem {
            text: fileBrowser.sortAscending ? "降序排列" : "升序排列"
            onTriggered: fileBrowser.sortAscending = !fileBrowser.sortAscending
        }
    }

    Menu {
        id: entryContextMenu
        popupType: Qt.platform.os === "osx" ? Popup.Native : (Qt.platform.pluginName !== "wayland" ? Popup.Window : Popup.Item)

        MenuItem { action: openAction }

        MenuItem { action: quickLookAction }

        MenuSeparator {
        }

        MenuItem {
            text: window.selectedCount > 1 ? ("复制 " + window.selectedCount + " 个项目") : "复制"
            enabled: window.selectedCount > 0
            onTriggered: window.copySelected()
        }

        MenuItem {
            text: window.selectedCount > 1 ? "复制完整路径" : "复制完整路径"
            enabled: window.selectedCount > 0
            onTriggered: window.copySelectedPaths()
        }

        MenuItem {
            text: "在 Finder 中显示"
            enabled: window.selectedCount === 1
            onTriggered: window.revealSelected()
        }

        MenuItem {
            text: "隔空投送…"
            visible: Qt.platform.os === "osx"
            enabled: window.selectedCount > 0
            onTriggered: window.sendViaAirDrop(window.selectedPaths.slice())
        }

        MenuSeparator {
        }

        MenuItem { action: renameAction }

        MenuItem { action: duplicateAction }

        MenuItem { action: trashAction }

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

        MenuItem {
            text: "粘贴到此文件夹"
            visible: window.contextEntryIsDir
            enabled: fileBrowser.canPaste
            onTriggered: window.pasteClipboard(false, window.contextEntryPath)
        }

        MenuSeparator {
        }

        MenuItem {
            text: "刷新"
            onTriggered: refreshAction.trigger()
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
            text: "粘贴项目"
            enabled: fileBrowser.canPaste
            onTriggered: window.pasteClipboard(false, window.contextMenuParentPath)
        }

        MenuItem {
            text: "将项目移到这里"
            enabled: fileBrowser.canPaste
            onTriggered: window.pasteClipboard(true, window.contextMenuParentPath)
        }

        MenuItem {
            text: "复制当前目录路径"
            onTriggered: window.runFileAction(fileBrowser.copyPathToClipboard(window.contextMenuParentPath))
        }

        MenuSeparator {
        }

        MenuItem {
            text: "排序方式…"
            onTriggered: sortMenu.popup()
        }

        MenuItem {
            text: fileBrowser.showHiddenFiles ? "隐藏隐藏文件" : "显示隐藏文件"
            onTriggered: fileBrowser.showHiddenFiles = !fileBrowser.showHiddenFiles
        }

        MenuSeparator {
        }

        MenuItem {
            text: "刷新"
            onTriggered: refreshAction.trigger()
        }
    }

    Dialog {
        id: renameDialog

        property string targetPath: ""
        property string originalName: ""
        property bool targetIsDirectory: false

        modal: true
        width: 368
        padding: 18
        title: "重命名"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        function submit() {
            if (window.runFileAction(fileBrowser.renameEntry(targetPath, renameField.text))) {
                window.selectOperationResults()
                close()
            }
        }

        onOpened: {
            renameField.forceActiveFocus()
            const extensionSeparator = originalName.lastIndexOf(".")
            if (!targetIsDirectory && extensionSeparator > 0)
                renameField.select(0, extensionSeparator)
            else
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
                window.selectOperationResults()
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
        id: goToFolderDialog

        modal: true
        width: 440
        padding: 18
        title: "前往文件夹"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        function submit() {
            const requestedPath = goToFolderField.text.trim()
            if (requestedPath.length === 0)
                return
            if (window.runFileAction(fileBrowser.openPath(requestedPath)))
                close()
        }

        onOpened: {
            goToFolderField.forceActiveFocus()
            goToFolderField.selectAll()
        }

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                Layout.fillWidth: true
                text: "输入完整路径；支持以 ~/ 开头的主目录路径。"
                wrapMode: Text.Wrap
                color: window.textSecondary
                font.pixelSize: 12
            }

            TextField {
                id: goToFolderField
                Layout.fillWidth: true
                font.family: "Menlo"
                font.pixelSize: 13
                selectByMouse: true
                onAccepted: goToFolderDialog.submit()
            }
        }

        footer: DialogButtonBox {
            standardButtons: DialogButtonBox.Open | DialogButtonBox.Cancel
            onAccepted: goToFolderDialog.submit()
            onRejected: goToFolderDialog.close()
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

    Dialog {
        id: startupAuthorizationDialog

        property string messageText: ""

        modal: true
        width: 420
        padding: 18
        title: "鉴权失败"
        x: Math.round((window.width - width) / 2)
        y: Math.round((window.height - height) / 2)
        closePolicy: Popup.CloseOnEscape

        contentItem: ColumnLayout {
            spacing: 12

            Label {
                Layout.fillWidth: true
                text: startupAuthorizationDialog.messageText
                wrapMode: Text.Wrap
                color: window.textPrimary
                font.pixelSize: 13
            }

            Label {
                Layout.fillWidth: true
                text: licenseManager.hasStoredLicense
                      ? ("本地授权码：" + licenseManager.storedLicenseKey)
                      : "当前设备还没有本地授权记录。"
                wrapMode: Text.WrapAnywhere
                color: window.textSecondary
                font.pixelSize: 12
            }
        }

        footer: DialogButtonBox {
            alignment: Qt.AlignRight

            Button {
                text: "重试检查"
                enabled: !licenseManager.busy
                onClicked: {
                    startupAuthorizationDialog.close()
                    licenseManager.performStartupCheck()
                }
            }

            Button {
                text: "前往授权"
                onClicked: {
                    window.settingsPageActive = true
                    window.settingsSelection = "licenseActivate"
                    startupAuthorizationDialog.close()
                }
            }
        }
    }

    Component {
        id: regularSidebarComponent

        ListView {
            id: sidebarView
            anchors.fill: parent
            clip: true
            model: sidebarModel
            property string selectedSidebarPath: sidebarModel.selectedPathFor(fileBrowser.currentPath)
            spacing: 2
            section.property: "section"
            section.criteria: ViewSection.FullString
            currentIndex: -1

            section.delegate: Item {
                width: sidebarView.width
                height: 26

                Label {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: section
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: window.textSecondary
                }
            }

            delegate: Item {
                id: sidebarDelegate
                width: sidebarView.width
                height: 34

                required property string title
                required property string path
                required property string section
                required property string symbolName
                required property bool isVolume

                property bool active: sidebarView.selectedSidebarPath === path
                property bool hovered: rowMouse.containsMouse
                property bool dropHovered: sidebarDropArea.containsDrag

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 32
                    radius: 10
                    color: dropHovered ? window.accentFill
                                       : (active ? window.navigationSelectionFill
                                                 : (hovered ? window.hoverColor : "transparent"))
                    border.color: dropHovered ? window.withAlpha(window.accentColor, 0.52)
                                                    : "transparent"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 16
                    spacing: 10
                    z: 1

                    MacSymbolIcon {
                        symbolName: sidebarDelegate.active
                                    ? window.selectedSymbolName(sidebarDelegate.symbolName)
                                    : sidebarDelegate.symbolName
                        pointSize: 18
                        Layout.minimumWidth: 20
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 19
                        Layout.alignment: Qt.AlignVCenter
                        weight: sidebarDelegate.active ? "semibold" : "medium"
                        tintColor: window.navigationTint
                    }

                    Label {
                        text: title
                        color: sidebarDelegate.active ? window.navigationTint : window.textPrimary
                        font.pixelSize: 13
                        font.weight: active ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    FinderToolButton {
                        visible: sidebarDelegate.isVolume && (sidebarDelegate.hovered || sidebarDelegate.active)
                        Layout.preferredWidth: visible ? 24 : 0
                        Layout.preferredHeight: 24
                        symbolName: "eject"
                        iconSize: 12
                        iconWeight: "regular"
                        onClicked: {
                            if (!sidebarModel.ejectVolume(sidebarDelegate.path))
                                window.showOperationError("无法弹出该磁盘。")
                        }

                        ToolTip.visible: hovered
                        ToolTip.text: "弹出“" + sidebarDelegate.title + "”"
                        ToolTip.delay: 500
                    }
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.ArrowCursor
                    z: 0
                    onClicked: {
                        window.settingsPageActive = false
                        fileBrowser.setCurrentPath(path)
                    }
                }

                DropArea {
                    id: sidebarDropArea
                    anchors.fill: parent
                    z: 2

                    onEntered: drag => {
                        if ((drag.supportedActions & Qt.CopyAction)
                                && drag.hasUrls
                                && window.canCopyDroppedUrls(drag.urls, sidebarDelegate.path))
                            drag.accept(Qt.CopyAction)
                        else
                            drag.accepted = false
                    }
                    onDropped: drop => {
                        if (!(drop.supportedActions & Qt.CopyAction)
                                || !drop.hasUrls
                                || !window.copyDroppedUrls(drop.urls, sidebarDelegate.path)) {
                            drop.accepted = false
                            return
                        }
                        drop.accept(Qt.CopyAction)
                    }
                }
            }

            ScrollBar.vertical: ScrollBar {
            }
        }
    }

    Component {
        id: smartSidebarComponent

        ListView {
            id: smartSidebarView
            anchors.fill: parent
            clip: true
            model: smartSidebarModel
            spacing: 2
            section.property: "section"
            section.criteria: ViewSection.FullString

            section.delegate: Item {
                width: smartSidebarView.width
                height: 26

                Label {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: section
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: window.textSecondary
                }
            }

            delegate: Item {
                id: smartSidebarDelegate
                width: smartSidebarView.width
                height: 34

                required property string title
                required property string section
                required property string symbolName
                required property string smartKey

                property bool active: window.smartSidebarSelection === smartKey
                property bool hovered: smartSidebarMouse.containsMouse

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    height: 32
                    radius: 10
                    color: active ? window.navigationSelectionFill
                                  : (hovered ? window.hoverColor : "transparent")
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 16
                    spacing: 10

                    MacSymbolIcon {
                        symbolName: smartSidebarDelegate.active
                                    ? window.selectedSymbolName(smartSidebarDelegate.symbolName)
                                    : smartSidebarDelegate.symbolName
                        pointSize: 18
                        Layout.minimumWidth: 20
                        Layout.preferredWidth: 20
                        Layout.preferredHeight: 19
                        Layout.alignment: Qt.AlignVCenter
                        weight: smartSidebarDelegate.active ? "semibold" : "medium"
                        tintColor: window.navigationTint
                    }

                    Label {
                        text: title
                        color: smartSidebarDelegate.active ? window.navigationTint : window.textPrimary
                        font.pixelSize: 13
                        font.weight: active ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: smartSidebarMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        window.settingsPageActive = false
                        window.smartSidebarSelection = smartKey
                    }
                }
            }

            ScrollBar.vertical: ScrollBar {
            }
        }
    }

    Component {
        id: regularWorkspaceComponent

        FocusScope {
            id: regularWorkspace
            focus: true

            function focusFiles() {
                if (fileViewLoader.item)
                    fileViewLoader.item.forceActiveFocus()
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    visible: fileBrowser.filterText.length > 0 && fileBrowser.itemCount > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    color: window.withAlpha(window.accentColor, window.darkAppearance ? 0.10 : 0.05)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 10
                        spacing: 10

                        MacSymbolIcon {
                            Layout.preferredWidth: 14
                            Layout.preferredHeight: 14
                            pointSize: 14
                            symbolName: "magnifyingglass"
                            tintColor: window.accentColor
                        }

                        Label {
                            Layout.fillWidth: true
                            text: "在“" + fileBrowser.currentFolderName + "”中搜索“" + fileBrowser.filterText + "”"
                            elide: Text.ElideRight
                            font.pixelSize: 12
                            color: window.textPrimary
                        }

                        SettingsButton {
                            text: "扩大到全盘"
                            onClicked: window.openEverythingSearch(fileBrowser.filterText)
                        }

                        FinderToolButton {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            symbolName: "xmark"
                            iconSize: 11
                            Accessible.name: "清除筛选"
                            ToolTip.visible: hovered
                            ToolTip.text: "清除筛选"
                            ToolTip.delay: 500
                            onClicked: {
                                window.clearFolderSearch()
                                regularWorkspace.focusFiles()
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    visible: window.viewMode === "list" && fileBrowser.itemCount > 0
                    color: window.contentFill

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        height: Math.max(0.5, 1 / Screen.devicePixelRatio)
                        color: window.separatorColor
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 56
                        anchors.rightMargin: 22
                        spacing: 10

                        FinderSortHeader {
                            title: "名称"
                            sortActive: fileBrowser.sortField === "name"
                            ascending: fileBrowser.sortAscending
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            onClicked: fileBrowser.sortBy("name")
                        }

                        FinderSortHeader {
                            title: "修改日期"
                            sortActive: fileBrowser.sortField === "modified"
                            ascending: fileBrowser.sortAscending
                            Layout.fillHeight: true
                            Layout.preferredWidth: window.modifiedColumnWidth
                            onClicked: fileBrowser.sortBy("modified")
                        }

                        FinderSortHeader {
                            title: "大小"
                            sortActive: fileBrowser.sortField === "size"
                            ascending: fileBrowser.sortAscending
                            textAlignment: Text.AlignRight
                            Layout.fillHeight: true
                            Layout.preferredWidth: window.sizeColumnWidth
                            onClicked: fileBrowser.sortBy("size")
                        }

                        FinderSortHeader {
                            title: "种类"
                            sortActive: fileBrowser.sortField === "kind"
                            ascending: fileBrowser.sortAscending
                            Layout.fillHeight: true
                            Layout.preferredWidth: window.kindColumnWidth
                            onClicked: fileBrowser.sortBy("kind")
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Loader {
                        id: fileViewLoader
                        anchors.fill: parent
                        focus: true
                        sourceComponent: window.viewMode === "columns"
                                         ? columnViewComponent
                                         : (window.viewMode === "gallery"
                                            ? galleryViewComponent
                                            : (window.viewMode === "grid" ? gridViewComponent : listViewComponent))
                    }

                    BrowserEmptyState {
                        anchors.centerIn: parent
                        width: Math.min(400, parent.width - 32)
                        visible: window.viewMode !== "columns" && fileBrowser.itemCount === 0
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    color: window.chromeFill
                    border.color: "transparent"

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: 1
                        color: window.separatorColor
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 8
                        spacing: 6

                        Label {
                            text: window.selectedCount > 0
                                  ? ("已选择 " + window.selectedCount + " 个项目"
                                     + (window.selectedSizeText.length > 0 ? "（" + window.selectedSizeText + "）" : "")
                                     + "，共 " + fileBrowser.itemCount + " 个")
                                  : (fileBrowser.itemCount + (fileBrowser.filterText.length > 0
                                                              ? " 个匹配项" : " 个项目"))
                            font.pixelSize: 11
                            color: textSecondary
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Label {
                            text: fileBrowser.currentPath
                            visible: appPreferences.showStatusPath
                            font.pixelSize: 11
                            color: window.textSecondary
                            elide: Text.ElideMiddle
                            horizontalAlignment: Text.AlignRight
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.maximumWidth: 420
                        }

                        FinderToolButton {
                            visible: appPreferences.showStatusPath
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            symbolName: "doc.on.doc"
                            iconSize: 12
                            Accessible.name: "复制当前文件夹路径"
                            ToolTip.visible: hovered
                            ToolTip.text: "复制路径\n" + fileBrowser.currentPath
                            ToolTip.delay: 500
                            onClicked: window.runFileAction(fileBrowser.copyPathToClipboard(fileBrowser.currentPath))
                        }
                    }
                }
            }
        }
    }

    component BrowserEmptyState: ColumnLayout {
        id: emptyState

        property bool compact: false
        readonly property bool filtered: fileBrowser.filterText.length > 0

        spacing: compact ? 8 : 11

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: emptyState.compact ? 42 : 56
            Layout.preferredHeight: width
            radius: emptyState.compact ? 12 : 16
            color: emptyState.filtered ? window.accentFill : window.subtleFill

            MacSymbolIcon {
                anchors.centerIn: parent
                width: pointSize
                height: pointSize
                pointSize: emptyState.compact ? 18 : 25
                symbolName: emptyState.filtered ? "magnifyingglass" : "folder"
                tintColor: emptyState.filtered ? window.accentColor : window.textSecondary
            }
        }

        Label {
            Layout.fillWidth: true
            text: emptyState.filtered ? "没有匹配的项目" : "此文件夹为空"
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: emptyState.compact ? 14 : 17
            font.weight: Font.DemiBold
            color: window.textPrimary
        }

        Label {
            Layout.fillWidth: true
            visible: emptyState.filtered
            text: "在“" + fileBrowser.currentFolderName + "”中找不到“" + fileBrowser.filterText + "”"
            elide: Text.ElideMiddle
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 12
            color: window.textSecondary
        }

        GridLayout {
            Layout.alignment: Qt.AlignHCenter
            columns: emptyState.compact ? 1 : 2
            columnSpacing: 8
            rowSpacing: 4

            SettingsButton {
                visible: emptyState.filtered
                text: "清除筛选"
                onClicked: {
                    window.clearFolderSearch()
                    window.focusFileView()
                }
            }

            SettingsButton {
                text: emptyState.filtered ? "扩大到全盘" : "新建文件夹"
                prominent: true
                onClicked: {
                    if (emptyState.filtered)
                        window.openEverythingSearch(fileBrowser.filterText)
                    else
                        window.requestNewFolder(fileBrowser.currentPath)
                }
            }
        }
    }

    Component {
        id: settingsWorkspaceComponent

        Item {
            RowLayout {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    Layout.preferredWidth: 236
                    Layout.fillHeight: true
                    color: window.sidebarFill

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        anchors.topMargin: 18
                        anchors.bottomMargin: 16
                        spacing: 12

                        Label {
                            text: "偏好设置"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: window.textTertiary
                            leftPadding: 10
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: settingsSidebarModel
                            spacing: 4

                            delegate: Item {
                                id: settingsEntryDelegate
                                width: ListView.view.width
                                height: visibleInSidebar ? 38 : 0

                                required property string title
                                required property string subtitle
                                required property string symbolName
                                required property string settingsKey
                                required property bool devOnly

                                property bool visibleInSidebar: !devOnly || developerMode
                                property bool active: window.settingsSelection === settingsKey
                                property bool hovered: settingsEntryMouse.containsMouse
                                visible: visibleInSidebar

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 7
                                    color: active ? window.navigationSelectionFill
                                                  : (hovered ? window.hoverColor : "transparent")
                                    border.color: "transparent"
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 9

                                    MacSymbolIcon {
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        pointSize: 15
                                        symbolName: settingsEntryDelegate.active
                                                    ? window.selectedSymbolName(settingsEntryDelegate.symbolName)
                                                    : settingsEntryDelegate.symbolName
                                        weight: settingsEntryDelegate.active ? "semibold" : "medium"
                                        tintColor: window.navigationTint
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Label {
                                            text: title
                                            font.pixelSize: 12
                                            font.weight: active ? Font.DemiBold : Font.Normal
                                            color: window.textPrimary
                                        }

                                        Label {
                                            text: subtitle
                                            font.pixelSize: 9
                                            color: window.textSecondary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                MouseArea {
                                    id: settingsEntryMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.ArrowCursor
                                    enabled: visibleInSidebar
                                    onClicked: window.settingsSelection = settingsKey
                                }
                            }

                            ScrollBar.vertical: ScrollBar {
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: window.palette.window

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 1
                        color: window.separatorColor
                    }

                    ScrollView {
                        anchors.fill: parent
                        anchors.leftMargin: 1
                        clip: true
                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                        Loader {
                            width: parent.width
                            sourceComponent: window.settingsPageComponent()
                        }
                    }
                }
            }
        }
    }

    Component {
        id: settingsGeneralPage

        Item {
            readonly property real contentWidth: Math.min((parent ? parent.width : 920) - 56, 760)
            implicitHeight: generalSettingsColumn.implicitHeight + 48

            ColumnLayout {
                id: generalSettingsColumn
                x: 28
                y: 26
                width: contentWidth
                spacing: 20

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        text: "常规"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: "配置软件启动后的默认模式和基础行为。"
                        font.pixelSize: 13
                        color: window.textSecondary
                        wrapMode: Text.Wrap
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: startupSettings.implicitHeight

                    ColumnLayout {
                        id: startupSettings
                        anchors.fill: parent
                        anchors.margins: 0
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 68

                            ButtonGroup {
                                id: startupModeGroup
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: "启动默认模式"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: "下次启动应用时，默认打开这里选择的工作模式。"
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                        wrapMode: Text.Wrap
                                        Layout.fillWidth: true
                                    }
                                }

                                RowLayout {
                                    Layout.preferredWidth: 246
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 8

                                    SettingsRadioButton {
                                        compact: true
                                        Layout.preferredWidth: 118
                                        ButtonGroup.group: startupModeGroup
                                        text: "常规模式"
                                        accentColor: window.accentColor
                                        checked: appPreferences.startupSidebarMode !== "smart"
                                        onToggled: {
                                            if (checked)
                                                appPreferences.startupSidebarMode = "regular"
                                        }
                                    }

                                    SettingsRadioButton {
                                        compact: true
                                        Layout.preferredWidth: 118
                                        ButtonGroup.group: startupModeGroup
                                        text: "智能模式"
                                        accentColor: window.accentColor
                                        checked: appPreferences.startupSidebarMode === "smart"
                                        onToggled: {
                                            if (checked)
                                                appPreferences.startupSidebarMode = "smart"
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 56

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: "记住最近一次模式"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: "自动记住上次停留在常规模式还是智能模式。"
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                    }
                                }

                                SettingsSwitch {
                                    accentColor: window.accentColor
                                    checked: appPreferences.rememberLastMode
                                    onToggled: appPreferences.rememberLastMode = checked
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: behaviorSettings.implicitHeight

                    ColumnLayout {
                        id: behaviorSettings
                        anchors.fill: parent
                        anchors.margins: 0
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 56

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: "在底部状态栏显示完整路径"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: "常规模式底部显示当前目录的完整路径。"
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                    }
                                }

                                SettingsSwitch {
                                    accentColor: window.accentColor
                                    checked: appPreferences.showStatusPath
                                    onToggled: appPreferences.showStatusPath = checked
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 72

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: "恢复默认设置"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: "恢复界面和启动行为的默认值，不会删除扫描数据库。"
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                        wrapMode: Text.Wrap
                                    }
                                }

                                SettingsButton {
                                    text: "恢复默认"
                                    onClicked: {
                                        appPreferences.startupSidebarMode = "regular"
                                        appPreferences.defaultViewMode = "list"
                                        appPreferences.preferredSidebarWidth = 220
                                        appPreferences.autoStartSmartScan = true
                                        appPreferences.rememberLastMode = true
                                        appPreferences.showStatusPath = true
                                        window.viewMode = "list"
                                        window.sidebarWidth = 220
                                        window.ensureSettingsSelectionVisible()
                                    }
                                }
                            }
                        }
                    }
                }

                Label {
                    text: "修改后会立即应用到当前窗口。"
                    font.pixelSize: 11
                    color: window.textTertiary
                }
            }
        }
    }

    Component {
        id: settingsBrowsePage

        Item {
            readonly property real contentWidth: Math.min((parent ? parent.width : 920) - 56, 760)
            implicitHeight: browseSettingsColumn.implicitHeight + 48

            ColumnLayout {
                id: browseSettingsColumn
                x: 28
                y: 26
                width: contentWidth
                spacing: 20

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        text: "浏览"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: "调整文件浏览区的默认视图和侧边栏尺寸。"
                        font.pixelSize: 13
                        color: window.textSecondary
                        wrapMode: Text.Wrap
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: browseOptions.implicitHeight

                    ColumnLayout {
                        id: browseOptions
                        anchors.fill: parent
                        anchors.margins: 0
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 68

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: "默认视图"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: "设置常规模式启动时优先使用的文件显示方式。"
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                    }
                                }

                                SettingsComboBox {
                                    Layout.preferredWidth: 186
                                    textColor: window.textPrimary
                                    secondaryTextColor: window.textSecondary
                                    model: ["列表", "网格", "列视图", "画廊"]
                                    currentIndex: appPreferences.defaultViewMode === "grid"
                                                  ? 1
                                                  : (appPreferences.defaultViewMode === "columns"
                                                     ? 2
                                                     : (appPreferences.defaultViewMode === "gallery" ? 3 : 0))
                                    onActivated: index => {
                                        const mode = index === 1 ? "grid" : (index === 2 ? "columns" : (index === 3 ? "gallery" : "list"))
                                        appPreferences.defaultViewMode = mode
                                        window.viewMode = mode
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 84

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                anchors.topMargin: 12
                                anchors.bottomMargin: 12
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true

                                    Label {
                                        text: "侧边栏宽度"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                    }

                                    Label {
                                        text: Math.round(window.sidebarWidth) + " px"
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12

                                    SettingsSlider {
                                        Layout.fillWidth: true
                                        accentColor: window.accentColor
                                        from: 180
                                        to: 360
                                        stepSize: 1
                                        value: window.sidebarWidth
                                        onMoved: {
                                            window.sidebarWidth = value
                                            appPreferences.preferredSidebarWidth = value
                                        }
                                    }

                                    SettingsButton {
                                        text: "默认"
                                        onClicked: {
                                            window.sidebarWidth = 220
                                            appPreferences.preferredSidebarWidth = 220
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Label {
                    text: "这些设置主要影响常规模式的浏览体验。"
                    font.pixelSize: 11
                    color: window.textTertiary
                }
            }
        }
    }

    Component {
        id: settingsSmartPage

        Item {
            readonly property real contentWidth: Math.min((parent ? parent.width : 920) - 56, 760)
            implicitHeight: smartSettingsColumn.implicitHeight + 48

            ColumnLayout {
                id: smartSettingsColumn
                x: 28
                y: 26
                width: contentWidth
                spacing: 20

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        text: "智能分析"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: "管理本地分析行为和索引数据；文件内容不会上传。"
                        font.pixelSize: 13
                        color: window.textSecondary
                        wrapMode: Text.Wrap
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: smartScanSettings.implicitHeight

                    ColumnLayout {
                        id: smartScanSettings
                        anchors.fill: parent
                        anchors.margins: 0
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 56

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: "首次进入时分析当前文件夹"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: "只分析当前所在文件夹，不会自动扫描整个系统盘。"
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                    }
                                }

                                SettingsSwitch {
                                    accentColor: window.accentColor
                                    checked: appPreferences.autoStartSmartScan
                                    onToggled: appPreferences.autoStartSmartScan = checked
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 66

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: "个人目录"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: smartIndexManager.homeDirectory
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 72

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 18

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: "数据库位置"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: smartIndexManager.databasePath
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                        wrapMode: Text.WrapAnywhere
                                    }
                                }

                                SettingsButton {
                                    text: "复制路径"
                                    onClicked: fileBrowser.copyTextToClipboard(smartIndexManager.databasePath)
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: smartStats.implicitHeight

                    ColumnLayout {
                        id: smartStats
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 8

                        Label {
                            text: "扫描状态"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: window.textPrimary
                        }

                        Label {
                            text: smartIndexManager.indexing
                                  ? "当前正在读取可搜索内容。"
                                  : (smartIndexManager.scanning
                                     ? "当前正在建立文件清单。"
                                     : "当前没有运行中的分析任务。")
                            font.pixelSize: 11
                            color: window.textSecondary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            radius: 12
                            color: window.subtleFill
                            border.color: window.surfaceBorder
                            implicitHeight: scanSummaryColumn.implicitHeight + 24

                            ColumnLayout {
                                id: scanSummaryColumn
                                anchors.fill: parent
                                anchors.margins: 12
                                anchors.topMargin: 12
                                anchors.bottomMargin: 12
                                spacing: 6

                                Label {
                                    text: "已扫描文件夹：" + smartIndexManager.scannedDirectoryCount
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                }

                                Label {
                                    text: "已发现文件：" + smartIndexManager.scannedFileCount
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                }

                                Label {
                                    text: "当前路径：" + (smartIndexManager.currentScanPath.length > 0 ? smartIndexManager.currentScanPath : "等待扫描")
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    wrapMode: Text.WrapAnywhere
                                }
                            }
                        }

                        Label {
                            text: "智能分析在本机完成。系统盘扫描仅建立文件清单；分析当前文件夹会同时建立正文与重复检测索引。"
                            font.pixelSize: 11
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }
                    }
                }

                Label {
                    text: "文件内容不会上传；索引和分析结果都保存在本机。"
                    font.pixelSize: 11
                    color: window.textTertiary
                }
            }
        }
    }

    Component {
        id: settingsLicenseActivatePage

        Item {
            readonly property real contentWidth: Math.min((parent ? parent.width : 920) - 56, 760)
            implicitHeight: licenseActivateColumn.implicitHeight + 48

            ColumnLayout {
                id: licenseActivateColumn
                x: 28
                y: 26
                width: contentWidth
                spacing: 20

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        text: "授权"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: licenseManager.authorized
                              ? "当前设备已完成授权，软件可正常使用。"
                              : "普通用户从管理员处拿到授权码后，在这里完成设备绑定和授权验证。"
                        font.pixelSize: 13
                        color: window.textSecondary
                        wrapMode: Text.Wrap
                    }
                }

                Rectangle {
                    visible: licenseManager.authorized
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: licenseAuthorizedSummary.implicitHeight + 28

                    ColumnLayout {
                        id: licenseAuthorizedSummary
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        anchors.topMargin: 14
                        anchors.bottomMargin: 14
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 10
                                color: window.withAlpha(window.successColor, 0.14)
                                border.color: window.withAlpha(window.successColor, 0.28)

                                MacSymbolIcon {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    pointSize: 16
                                    symbolName: "checkmark.seal.fill"
                                    tintColor: window.successColor
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Label {
                                    text: "已完成授权"
                                    font.pixelSize: 16
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                }

                                Label {
                                    text: licenseManager.statusText.length > 0
                                          ? licenseManager.statusText
                                          : "当前设备授权状态正常。"
                                    font.pixelSize: 11
                                    color: window.successColor
                                    wrapMode: Text.Wrap
                                }
                            }
                        }

                        Label {
                            text: "授权码：" + (licenseManager.storedLicenseKey.length > 0
                                                 ? licenseManager.storedLicenseKey : "-")
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.WrapAnywhere
                        }

                        Label {
                            text: "绑定设备：" + (licenseManager.storedMacAddress.length > 0
                                                 ? licenseManager.storedMacAddress : "-")
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }

                        Label {
                            text: "最近鉴权时间：" + (licenseManager.lastValidatedAt.length > 0
                                                   ? licenseManager.lastValidatedAt : "-")
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }
                    }
                }

                Rectangle {
                    visible: !licenseManager.authorized
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: licenseActivateForm.implicitHeight + 28

                    ColumnLayout {
                        id: licenseActivateForm
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        anchors.topMargin: 14
                        anchors.bottomMargin: 14
                        spacing: 12

                        Label {
                            text: "授权码"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: window.textPrimary
                        }

                        TextField {
                            id: licenseKeyInput
                            Layout.fillWidth: true
                            placeholderText: "SOI-XXXX-XXXX-XXXX"
                            text: appPreferences.licenseKey
                            font.pixelSize: 12
                            selectByMouse: true
                            onTextEdited: appPreferences.licenseKey = text.trim()
                            background: Rectangle {
                                radius: 7
                                color: window.withAlpha(window.palette.windowText,
                                                        window.darkAppearance ? 0.10 : 0.04)
                                border.color: licenseKeyInput.activeFocus
                                              ? window.accentColor : window.surfaceBorder
                            }
                        }

                        Label {
                            text: "设备 MAC 地址"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: window.textPrimary
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            TextField {
                                id: licenseMacInput
                                Layout.fillWidth: true
                                placeholderText: "AA:BB:CC:DD:EE:FF"
                                text: appPreferences.licenseMacAddress
                                font.pixelSize: 12
                                selectByMouse: true
                                onTextEdited: appPreferences.licenseMacAddress = text.trim().toUpperCase()
                                background: Rectangle {
                                    radius: 7
                                    color: window.withAlpha(window.palette.windowText,
                                                            window.darkAppearance ? 0.10 : 0.04)
                                    border.color: licenseMacInput.activeFocus
                                                  ? window.accentColor : window.surfaceBorder
                                }
                            }

                            SettingsButton {
                                text: "读取本机 MAC"
                                onClicked: {
                                    const mac = fileBrowser.machineMacAddress()
                                    if (mac.length > 0) {
                                        window.localMacDeveloperMode = mac === window.localDebugDeveloperMacAddress
                                        appPreferences.licenseMacAddress = mac
                                        licenseMacInput.text = mac
                                        return
                                    }

                                    window.localMacDeveloperMode = false
                                    licenseValidateSuccess = false
                                    licenseValidateStatus = "未能读取到本机 MAC 地址，请手动输入。"
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Label {
                                Layout.fillWidth: true
                                text: window.licenseValidateStatus.length > 0
                                      ? window.licenseValidateStatus
                                      : "接口前缀：" + window.licenseApiBaseUrl
                                font.pixelSize: 11
                                color: window.licenseValidateStatus.length === 0
                                       ? window.textTertiary
                                       : (window.licenseValidateBusy
                                          ? window.textSecondary
                                          : (window.licenseValidateSuccess ? window.successColor : window.dangerColor))
                                wrapMode: Text.Wrap
                            }

                            SettingsButton {
                                text: window.licenseValidateBusy ? "验证中..." : "验证并授权"
                                prominent: true
                                accentColor: window.accentColor
                                enabled: !window.licenseValidateBusy
                                onClicked: window.requestLicenseValidation()
                            }
                        }
                    }
                }

                Label {
                    visible: !licenseManager.authorized
                    text: "首次验证成功后，授权码会与当前设备 MAC 绑定；换机验证会返回 machine_mismatch。"
                    font.pixelSize: 11
                    color: window.textTertiary
                    wrapMode: Text.Wrap
                }

                Label {
                    text: "本地授权数据库：" + licenseManager.databasePath
                    font.pixelSize: 11
                    color: window.textTertiary
                    wrapMode: Text.WrapAnywhere
                }
            }
        }
    }

    Component {
        id: settingsLicenseApplyPage

        Item {
            readonly property real contentWidth: Math.min((parent ? parent.width : 920) - 56, 760)
            implicitHeight: licenseApplyColumn.implicitHeight + 48

            ColumnLayout {
                id: licenseApplyColumn
                x: 28
                y: 26
                width: contentWidth
                spacing: 20

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        text: "申请授权"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: "开发模式下创建授权码，提交申请人、来源和有效期后返回 license_key。"
                        font.pixelSize: 13
                        color: window.textSecondary
                        wrapMode: Text.Wrap
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: licenseApplyForm.implicitHeight + 28

                    ColumnLayout {
                        id: licenseApplyForm
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        anchors.topMargin: 14
                        anchors.bottomMargin: 14
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Label {
                                    text: "申请人"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: window.textPrimary
                                }

                                TextField {
                                    id: applicantInput
                                    Layout.fillWidth: true
                                    placeholderText: "例如：张三"
                                    text: appPreferences.licenseApplicant
                                    font.pixelSize: 12
                                    selectByMouse: true
                                    onTextEdited: appPreferences.licenseApplicant = text.trim()
                                    background: Rectangle {
                                        radius: 7
                                        color: window.withAlpha(window.palette.windowText,
                                                                window.darkAppearance ? 0.10 : 0.04)
                                        border.color: applicantInput.activeFocus
                                                      ? window.accentColor : window.surfaceBorder
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Label {
                                    text: "来源"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: window.textPrimary
                                }

                                TextField {
                                    id: sourceInput
                                    Layout.fillWidth: true
                                    placeholderText: "例如：文件管理器"
                                    text: appPreferences.licenseSource
                                    font.pixelSize: 12
                                    selectByMouse: true
                                    onTextEdited: appPreferences.licenseSource = text.trim()
                                    background: Rectangle {
                                        radius: 7
                                        color: window.withAlpha(window.palette.windowText,
                                                                window.darkAppearance ? 0.10 : 0.04)
                                        border.color: sourceInput.activeFocus
                                                      ? window.accentColor : window.surfaceBorder
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ColumnLayout {
                                spacing: 4
                                Layout.preferredWidth: 160

                                Label {
                                    text: "有效期（天）"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: window.textPrimary
                                }

                                TextField {
                                    id: validityDaysInput
                                    Layout.fillWidth: true
                                    text: String(appPreferences.licenseValidityDays)
                                    font.pixelSize: 12
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    selectByMouse: true
                                    onEditingFinished: {
                                        appPreferences.licenseValidityDays = Math.max(1, parseInt(text) || 365)
                                        text = String(appPreferences.licenseValidityDays)
                                    }
                                    background: Rectangle {
                                        radius: 7
                                        color: window.withAlpha(window.palette.windowText,
                                                                window.darkAppearance ? 0.10 : 0.04)
                                        border.color: validityDaysInput.activeFocus
                                                      ? window.accentColor : window.surfaceBorder
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Label {
                                Layout.fillWidth: true
                                text: window.licenseApplyStatus.length > 0
                                      ? window.licenseApplyStatus
                                      : "创建成功后会返回 license_key。"
                                font.pixelSize: 11
                                color: window.licenseApplyStatus.length === 0
                                       ? window.textTertiary
                                       : (window.licenseApplyBusy
                                          ? window.textSecondary
                                          : (window.licenseApplySuccess ? window.successColor : window.dangerColor))
                                wrapMode: Text.Wrap
                            }

                            SettingsButton {
                                text: window.licenseApplyBusy ? "创建中..." : "创建授权"
                                prominent: true
                                accentColor: window.accentColor
                                enabled: !window.licenseApplyBusy
                                onClicked: window.requestLicenseCreation()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: window.latestCreatedLicenseKey.length > 0

                            Label {
                                Layout.fillWidth: true
                                text: "最新授权码：" + window.latestCreatedLicenseKey
                                font.pixelSize: 12
                                color: window.textPrimary
                                wrapMode: Text.WrapAnywhere
                            }

                            SettingsButton {
                                text: "复制授权码"
                                onClicked: window.runFileAction(fileBrowser.copyTextToClipboard(window.latestCreatedLicenseKey))
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: settingsLicenseManagePage

        Item {
            readonly property real contentWidth: Math.min((parent ? parent.width : 920) - 56, 760)
            implicitHeight: licenseManageColumn.implicitHeight + 48

            ColumnLayout {
                id: licenseManageColumn
                x: 28
                y: 26
                width: contentWidth
                spacing: 20

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        text: "管理授权"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: "开发模式下按页码、状态和关键字查询授权列表。"
                        font.pixelSize: 13
                        color: window.textSecondary
                        wrapMode: Text.Wrap
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: licenseManageFilters.implicitHeight + 28

                    ColumnLayout {
                        id: licenseManageFilters
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        anchors.topMargin: 14
                        anchors.bottomMargin: 14
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ColumnLayout {
                                Layout.preferredWidth: 96
                                spacing: 4

                                Label {
                                    text: "页码"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: window.textPrimary
                                }

                                TextField {
                                    id: managePageInput
                                    Layout.fillWidth: true
                                    text: String(appPreferences.licenseListPage)
                                    font.pixelSize: 12
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    selectByMouse: true
                                    onEditingFinished: {
                                        appPreferences.licenseListPage = Math.max(1, parseInt(text) || 1)
                                        text = String(appPreferences.licenseListPage)
                                    }
                                    background: Rectangle {
                                        radius: 7
                                        color: window.withAlpha(window.palette.windowText,
                                                                window.darkAppearance ? 0.10 : 0.04)
                                        border.color: managePageInput.activeFocus
                                                      ? window.accentColor : window.surfaceBorder
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.preferredWidth: 120
                                spacing: 4

                                Label {
                                    text: "每页数量"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: window.textPrimary
                                }

                                TextField {
                                    id: managePageSizeInput
                                    Layout.fillWidth: true
                                    text: String(appPreferences.licenseListPageSize)
                                    font.pixelSize: 12
                                    inputMethodHints: Qt.ImhDigitsOnly
                                    selectByMouse: true
                                    onEditingFinished: {
                                        appPreferences.licenseListPageSize = Math.max(1, Math.min(200, parseInt(text) || 20))
                                        text = String(appPreferences.licenseListPageSize)
                                    }
                                    background: Rectangle {
                                        radius: 7
                                        color: window.withAlpha(window.palette.windowText,
                                                                window.darkAppearance ? 0.10 : 0.04)
                                        border.color: managePageSizeInput.activeFocus
                                                      ? window.accentColor : window.surfaceBorder
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Label {
                                    text: "状态"
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    color: window.textPrimary
                                }

                                TextField {
                                    id: manageStatusInput
                                    Layout.fillWidth: true
                                    placeholderText: "all"
                                    text: appPreferences.licenseListStatus
                                    font.pixelSize: 12
                                    selectByMouse: true
                                    onTextEdited: appPreferences.licenseListStatus = text.trim()
                                    background: Rectangle {
                                        radius: 7
                                        color: window.withAlpha(window.palette.windowText,
                                                                window.darkAppearance ? 0.10 : 0.04)
                                        border.color: manageStatusInput.activeFocus
                                                      ? window.accentColor : window.surfaceBorder
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Label {
                                text: "关键字"
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                color: window.textPrimary
                            }

                            TextField {
                                id: manageKeywordInput
                                Layout.fillWidth: true
                                placeholderText: "申请人、来源或授权码"
                                text: appPreferences.licenseListKeyword
                                font.pixelSize: 12
                                selectByMouse: true
                                onTextEdited: appPreferences.licenseListKeyword = text.trim()
                                onAccepted: window.requestLicenseList()
                                background: Rectangle {
                                    radius: 7
                                    color: window.withAlpha(window.palette.windowText,
                                                            window.darkAppearance ? 0.10 : 0.04)
                                    border.color: manageKeywordInput.activeFocus
                                                  ? window.accentColor : window.surfaceBorder
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Label {
                                Layout.fillWidth: true
                                text: window.licenseListStatus.length > 0
                                      ? window.licenseListStatus
                                      : "支持 page、page_size、status、keyword 查询参数。"
                                font.pixelSize: 11
                                color: window.licenseListStatus.length === 0
                                       ? window.textTertiary
                                       : (window.licenseListBusy
                                          ? window.textSecondary
                                          : (window.licenseListSuccess ? window.successColor : window.dangerColor))
                                wrapMode: Text.Wrap
                            }

                            SettingsButton {
                                text: window.licenseListBusy ? "查询中..." : "查询授权"
                                prominent: true
                                accentColor: window.accentColor
                                enabled: !window.licenseListBusy
                                onClicked: window.requestLicenseList()
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: licenseManageListModel.count > 0 ? Math.min(licenseManageListView.contentHeight + 24, 420) : 132

                    Item {
                        anchors.fill: parent
                        anchors.margins: 12

                        Label {
                            anchors.centerIn: parent
                            visible: licenseManageListModel.count === 0
                            text: window.licenseListBusy ? "正在加载授权列表..." : "当前没有可展示的授权记录。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }

                        ListView {
                            id: licenseManageListView
                            anchors.fill: parent
                            clip: true
                            spacing: 8
                            model: licenseManageListModel
                            visible: licenseManageListModel.count > 0

                            delegate: Rectangle {
                                required property string licenseKey
                                required property string applicant
                                required property string source
                                required property string status
                                required property string macAddress
                                required property string validUntil
                                required property string createdAt

                                width: licenseManageListView.width
                                radius: 12
                                color: window.subtleFill
                                border.color: window.surfaceBorder
                                implicitHeight: itemColumn.implicitHeight + 20

                                ColumnLayout {
                                    id: itemColumn
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    anchors.topMargin: 10
                                    anchors.bottomMargin: 10
                                    spacing: 6

                                    Label {
                                        text: licenseKey.length > 0 ? licenseKey : "未返回授权码"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                        wrapMode: Text.WrapAnywhere
                                    }

                                    Label {
                                        text: "申请人：" + (applicant.length > 0 ? applicant : "-")
                                              + "  来源：" + (source.length > 0 ? source : "-")
                                              + "  状态：" + (status.length > 0 ? status : "-")
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                        wrapMode: Text.Wrap
                                    }

                                    Label {
                                        text: "MAC：" + (macAddress.length > 0 ? macAddress : "未绑定")
                                              + "  有效期至：" + (validUntil.length > 0 ? validUntil : "-")
                                              + "  创建时间：" + (createdAt.length > 0 ? createdAt : "-")
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                        wrapMode: Text.Wrap
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        SettingsButton {
                                            text: "复制授权码"
                                            enabled: licenseKey.length > 0
                                            onClicked: window.runFileAction(fileBrowser.copyTextToClipboard(licenseKey))
                                        }

                                        SettingsButton {
                                            text: "带到删除页"
                                            enabled: licenseKey.length > 0
                                            onClicked: {
                                                appPreferences.licenseDeleteKey = licenseKey
                                                window.settingsSelection = "licenseDelete"
                                            }
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }

                            ScrollBar.vertical: ScrollBar {
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: settingsLicenseDeletePage

        Item {
            readonly property real contentWidth: Math.min((parent ? parent.width : 920) - 56, 760)
            implicitHeight: licenseDeleteColumn.implicitHeight + 48

            ColumnLayout {
                id: licenseDeleteColumn
                x: 28
                y: 26
                width: contentWidth
                spacing: 20

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        text: "删除授权"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: "开发模式下删除指定授权码。"
                        font.pixelSize: 13
                        color: window.textSecondary
                        wrapMode: Text.Wrap
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: licenseDeleteForm.implicitHeight + 28

                    ColumnLayout {
                        id: licenseDeleteForm
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        anchors.topMargin: 14
                        anchors.bottomMargin: 14
                        spacing: 12

                        Label {
                            text: "授权码"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: window.textPrimary
                        }

                        TextField {
                            id: deleteLicenseKeyInput
                            Layout.fillWidth: true
                            placeholderText: "SOI-XXXX-XXXX-XXXX"
                            text: appPreferences.licenseDeleteKey
                            font.pixelSize: 12
                            selectByMouse: true
                            onTextEdited: appPreferences.licenseDeleteKey = text.trim()
                            background: Rectangle {
                                radius: 7
                                color: window.withAlpha(window.palette.windowText,
                                                        window.darkAppearance ? 0.10 : 0.04)
                                border.color: deleteLicenseKeyInput.activeFocus
                                              ? window.accentColor : window.surfaceBorder
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Label {
                                Layout.fillWidth: true
                                text: window.licenseDeleteStatus.length > 0
                                      ? window.licenseDeleteStatus
                                      : "删除后可重新到管理授权页刷新列表确认结果。"
                                font.pixelSize: 11
                                color: window.licenseDeleteStatus.length === 0
                                       ? window.textTertiary
                                       : (window.licenseDeleteBusy
                                          ? window.textSecondary
                                          : (window.licenseDeleteSuccess ? window.successColor : window.dangerColor))
                                wrapMode: Text.Wrap
                            }

                            SettingsButton {
                                text: window.licenseDeleteBusy ? "删除中..." : "删除授权"
                                destructive: true
                                enabled: !window.licenseDeleteBusy
                                onClicked: window.requestLicenseDelete("", true)
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: settingsAboutPage

        Item {
            readonly property real contentWidth: Math.min((parent ? parent.width : 920) - 56, 760)
            implicitHeight: aboutSettingsColumn.implicitHeight + 48

            ColumnLayout {
                id: aboutSettingsColumn
                x: 28
                y: 26
                width: contentWidth
                spacing: 20

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Label {
                        text: "关于"
                        font.pixelSize: 22
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: "当前应用信息和本地数据路径。"
                        font.pixelSize: 13
                        color: window.textSecondary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: aboutPanel.implicitHeight

                    ColumnLayout {
                        id: aboutPanel
                        anchors.fill: parent
                        anchors.margins: 0
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 82

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                anchors.topMargin: 14
                                anchors.bottomMargin: 14
                                spacing: 4

                                Label {
                                    text: "StellarFinder"
                                    font.pixelSize: 17
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                }

                                Label {
                                    text: "一个基于 Qt Quick / QML 的 macOS 风格文件管理器与智能扫描工作台。"
                                    font.pixelSize: 11
                                    color: window.textSecondary
                                    wrapMode: Text.Wrap
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 44

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18

                                Label {
                                    text: "平台"
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Label {
                                    text: Qt.platform.os
                                    font.pixelSize: 12
                                    color: window.textPrimary
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 44

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18

                                Label {
                                    text: "当前模式"
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Label {
                                    text: window.smartModeActive ? "智能" : "常规"
                                    font.pixelSize: 12
                                    color: window.textPrimary
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 68

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                anchors.topMargin: 12
                                anchors.bottomMargin: 12
                                spacing: 4

                                Label {
                                    text: "本地数据库"
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                }

                                Label {
                                    text: smartIndexManager.databasePath
                                    font.pixelSize: 12
                                    color: window.textPrimary
                                    wrapMode: Text.WrapAnywhere
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: window.separatorColor
                        }

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 44

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18

                                Label {
                                    text: "扫描根目录"
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Label {
                                    text: smartIndexManager.fullScanRoot
                                    font.pixelSize: 12
                                    color: window.textPrimary
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: smartWorkspaceComponent

        Item {
            readonly property Item storageCleanupPage: window.storageCleanupActive ? smartPageLoader.item : null

            Loader {
                id: smartPageLoader
                anchors.fill: parent
                active: window.everythingSearchActive || window.storageCleanupActive || window.localSearchActive
                visible: active
                sourceComponent: {
                    if (window.storageCleanupActive)
                        return smartStorageCleanupPage
                    if (window.everythingSearchActive)
                        return smartEverythingSearchPage
                    return window.smartSidebarSelection === "semanticSearch" ? smartSemanticSearchPage : smartFileSearchPage
                }
            }

            Flickable {
                id: smartScroll
                anchors.fill: parent
                visible: !smartPageLoader.active
                clip: true
                contentWidth: width
                contentHeight: smartContentColumn.implicitHeight + 36

                Column {
                    id: smartContentColumn
                    x: 18
                    y: 18
                    width: Math.max(520, smartScroll.width - 36)
                    spacing: 18

                    Rectangle {
                        width: parent.width
                        visible: window.smartSidebarSelection !== "overviewDashboard"
                                 && window.smartSidebarSelection !== "overviewFiles"
                                 && window.smartSidebarSelection !== "everythingSearch"
                                 && window.smartSidebarSelection !== "relationGraph"
                        radius: 12
                        color: window.surfaceFill
                        border.color: window.surfaceBorder
                        implicitHeight: heroColumn.implicitHeight + 34

                        ColumnLayout {
                            id: heroColumn
                            anchors.fill: parent
                            anchors.margins: 18
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true

                                Rectangle {
                                    Layout.preferredWidth: 42
                                    Layout.preferredHeight: 42
                                    radius: 8
                                    color: window.accentFill
                                    border.color: window.withAlpha(window.accentColor, 0.22)

                                    MacSymbolIcon {
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        pointSize: 18
                                        symbolName: window.smartSidebarSelection === "relationGraph"
                                                    ? "point.3.connected.trianglepath.dotted"
                                                    : "sparkles"
                                        tintColor: window.smartSidebarSelection === "relationGraph"
                                                   ? "#715CFF"
                                                   : window.accentColor
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Label {
                                        text: window.smartSelectionTitle()
                                        font.pixelSize: 22
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: window.smartSelectionSubtitle()
                                        wrapMode: Text.Wrap
                                        font.pixelSize: 13
                                        color: window.textSecondary
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            Row {
                                spacing: 8

                                Rectangle {
                                    radius: 8
                                    color: window.subtleFill
                                    border.color: window.surfaceBorder
                                    height: 28
                                    width: scopeLabel.implicitWidth + 22

                                    Label {
                                        id: scopeLabel
                                        anchors.centerIn: parent
                                        text: "扫描根目录：" + (smartIndexManager.currentRootPath.length > 0
                                                                ? smartIndexManager.currentRootPath
                                                                : smartIndexManager.fullScanRoot)
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }

                                Rectangle {
                                    radius: 8
                                    color: window.subtleFill
                                    border.color: window.surfaceBorder
                                    height: 28
                                    width: countLabel.implicitWidth + 22

                                    Label {
                                        id: countLabel
                                        anchors.centerIn: parent
                                        text: smartIndexManager.scannedFileCount + " 个文件 · "
                                              + smartIndexManager.scannedDirectoryCount + " 个文件夹"
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }
                            }

                            Label {
                                text: smartIndexManager.statusText
                                font.pixelSize: 12
                                color: window.textSecondary
                                wrapMode: Text.Wrap
                            }

                            Label {
                                visible: smartIndexManager.lastErrorMessage.length > 0
                                text: smartIndexManager.lastErrorMessage
                                font.pixelSize: 12
                                color: window.dangerColor
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    Loader {
                        width: parent.width
                        active: smartScroll.visible
                        sourceComponent: window.smartSidebarSelection === "overviewFiles"
                                         ? smartDiscoveriesPage
                                         : (window.smartSidebarSelection === "relationGraph"
                                            ? smartRelationGraphPage : smartOverviewDashboardV2Page)
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }
        }
    }

    Component {
        id: smartEverythingSearchPage

        EverythingSearch {
            searchManager: globalSearchManager
            indexManager: smartIndexManager
            browser: fileBrowser
            focusRequest: window.everythingSearchFocusRequest
            transferredQuery: window.everythingSearchQuery
            activeCategory: window.everythingSearchCategory
            sortKey: window.everythingSearchSortKey
            searchSource: window.everythingSearchSource
            onTransferredQueryConsumed: window.everythingSearchQuery = ""
            onActiveCategoryChanged: window.everythingSearchCategory = activeCategory
            onSortKeyChanged: window.everythingSearchSortKey = sortKey
            onSearchSourceChanged: window.everythingSearchSource = searchSource
            accentColor: window.accentColor
            successColor: window.successColor
            warningColor: window.warningColor
            dangerColor: window.dangerColor
            primaryTextColor: window.textPrimary
            secondaryTextColor: window.textSecondary
            tertiaryTextColor: window.textTertiary
            surfaceColor: window.surfaceFill
            subtleColor: window.subtleFill
            borderColor: window.surfaceBorder
            darkAppearance: window.darkAppearance
            onDirectoryOpened: window.sidebarMode = "regular"
            onOperationError: message => window.showOperationError(message)
            onAirDropRequested: path => window.sendViaAirDrop([path])
        }
    }

    Component {
        id: smartStorageCleanupPage

        StorageCleanup {
            manager: storageCleanupManager
            browser: fileBrowser
            accentColor: window.accentColor
            successColor: window.successColor
            warningColor: window.warningColor
            primaryTextColor: window.textPrimary
            secondaryTextColor: window.textSecondary
            tertiaryTextColor: window.textTertiary
            surfaceColor: window.surfaceFill
            subtleColor: window.subtleFill
            borderColor: window.surfaceBorder
            darkAppearance: window.darkAppearance
            onOperationError: message => window.showOperationError(message)
        }
    }

    Component {
        id: smartOverviewDashboardV2Page

        SmartDashboard {
            indexManager: smartIndexManager
            browser: fileBrowser
            accentColor: window.accentColor
            successColor: window.successColor
            warningColor: window.warningColor
            dangerColor: window.dangerColor
            primaryTextColor: window.textPrimary
            secondaryTextColor: window.textSecondary
            tertiaryTextColor: window.textTertiary
            surfaceColor: window.surfaceFill
            subtleColor: window.subtleFill
            borderColor: window.surfaceBorder
            darkAppearance: window.darkAppearance

            onSearchRequested: query => window.openSemanticSearch(query)
            onNavigateRequested: key => window.smartSidebarSelection = key
            onScanRequested: path => smartIndexManager.startScan(path)
            onFullScanRequested: smartIndexManager.startFullScan()
            onStopRequested: {
                smartIndexManager.stopScan()
                smartIndexManager.stopIndexing()
            }
            onRefreshRequested: smartIndexManager.refreshSummary()
            onOperationError: message => window.showOperationError(message)
        }
    }

    Component {
        id: smartDiscoveriesPage

        SmartDiscoveries {
            indexManager: smartIndexManager
            browser: fileBrowser
            accentColor: window.accentColor
            successColor: window.successColor
            warningColor: window.warningColor
            primaryTextColor: window.textPrimary
            secondaryTextColor: window.textSecondary
            tertiaryTextColor: window.textTertiary
            surfaceColor: window.surfaceFill
            subtleColor: window.subtleFill
            borderColor: window.surfaceBorder

            onScanRequested: path => smartIndexManager.startScan(path)
            onDirectoryOpened: window.sidebarMode = "regular"
            onOperationError: message => window.showOperationError(message)
            onSearchRequested: query => window.openSemanticSearch(query)
        }
    }

    Component {
        id: smartOverviewDashboardPage

        Item {
            implicitHeight: overviewLayout.implicitHeight

            ColumnLayout {
                id: overviewLayout
                width: parent.width
                spacing: 18

                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 960 ? 3 : (width > 660 ? 2 : 1)
                    rowSpacing: 14
                    columnSpacing: 14

                    Repeater {
                        model: window.smartOverviewCards()

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 132
                            radius: 10
                            color: window.surfaceFill
                            border.color: window.surfaceBorder

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Label {
                                    text: modelData.title
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: window.textTertiary
                                }

                                Label {
                                    text: modelData.value
                                    font.pixelSize: 20
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                    wrapMode: Text.Wrap
                                }

                                Label {
                                    text: modelData.detail
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: scanWorkbenchColumn.implicitHeight + 32

                    ColumnLayout {
                        id: scanWorkbenchColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Label {
                                text: "扫描工作台"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: window.textPrimary
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                radius: 8
                                color: smartIndexManager.scanning ? window.withAlpha(window.successColor, 0.14) : window.subtleFill
                                border.color: smartIndexManager.scanning ? window.withAlpha(window.successColor, 0.28) : window.surfaceBorder
                                Layout.preferredHeight: 28
                                Layout.preferredWidth: scanStateLabel.implicitWidth + 20

                                Label {
                                    id: scanStateLabel
                                    anchors.centerIn: parent
                                    text: smartIndexManager.scanning ? "扫描进行中" : "等待扫描"
                                    font.pixelSize: 12
                                    color: smartIndexManager.scanning ? window.successColor : window.textSecondary
                                }
                            }
                        }

                        Label {
                            text: "全盘扫描控制只保留在资料总览页面，文件检索也直接基于这里落下来的扫描结果。"
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Button {
                                text: smartIndexManager.scanning ? "扫描进行中" : "开始全盘扫描"
                                enabled: !smartIndexManager.scanning
                                onClicked: smartIndexManager.startFullScan()
                            }

                            Button {
                                text: "扫描当前目录"
                                enabled: !smartIndexManager.scanning
                                onClicked: smartIndexManager.startScan(fileBrowser.currentPath)
                            }

                            Button {
                                text: "停止"
                                enabled: smartIndexManager.scanning
                                visible: smartIndexManager.scanning
                                onClicked: smartIndexManager.stopScan()
                            }

                            Button {
                                text: "刷新摘要"
                                onClicked: smartIndexManager.refreshSummary()
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }

                        ProgressBar {
                            Layout.fillWidth: true
                            from: 0
                            to: Math.max(1, smartIndexManager.scanProgressMaximum)
                            value: smartIndexManager.scanProgressValue
                            visible: smartIndexManager.scanning || smartIndexManager.hasScanResults
                        }

                        Label {
                            text: smartIndexManager.hasScanResults
                                  ? ("目录进度 " + smartIndexManager.scanProgressValue + " / "
                                     + smartIndexManager.scanProgressMaximum + " · 待处理 "
                                     + smartIndexManager.pendingDirectoryCount + " 个目录")
                                  : "还没有扫描记录。首次扫描后，文件检索会从本地数据库直接读取。"
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }

                        Label {
                            text: "当前扫描位置：" + (smartIndexManager.currentScanPath.length > 0
                                                   ? smartIndexManager.currentScanPath
                                                   : smartIndexManager.fullScanRoot)
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.WrapAnywhere
                        }

                        Label {
                            visible: smartIndexManager.lastErrorMessage.length > 0
                            text: smartIndexManager.lastErrorMessage
                            font.pixelSize: 12
                            color: window.dangerColor
                            wrapMode: Text.Wrap
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: summaryBlocks.implicitHeight + 32

                    ColumnLayout {
                        id: summaryBlocks
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 16

                        Label {
                            text: "目录热度概览"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: width > 760 ? 2 : 1
                            rowSpacing: 14
                            columnSpacing: 14

                            Rectangle {
                                Layout.fillWidth: true
                                radius: 8
                                color: window.subtleFill
                                border.color: window.surfaceBorder
                                implicitHeight: dirColumn.implicitHeight + 24

                                Column {
                                    id: dirColumn
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    Label {
                                        text: "热点目录"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                    }

                                    Repeater {
                                        model: smartIndexManager.topDirectories

                                        delegate: Row {
                                            required property var modelData

                                            spacing: 8

                                            Rectangle {
                                                width: 6
                                                height: 6
                                                radius: 3
                                                y: 6
                                                color: "#5A9CFF"
                                            }

                                            Label {
                                                text: modelData.label + " · " + modelData.fileCount + " 个文件"
                                                      + (modelData.childDirectoryCount !== undefined
                                                         ? (" · " + modelData.childDirectoryCount + " 个子目录")
                                                         : "")
                                                font.pixelSize: 12
                                                color: window.textSecondary
                                            }
                                        }
                                    }

                                    Label {
                                        visible: smartIndexManager.topDirectories.length === 0
                                        text: "还没有目录统计，先运行一次扫描。"
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                radius: 8
                                color: window.subtleFill
                                border.color: window.surfaceBorder
                                implicitHeight: typeColumn.implicitHeight + 24

                                Column {
                                    id: typeColumn
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    Label {
                                        text: "最近扫描摘要"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                    }

                                    Label {
                                        visible: smartIndexManager.recentRuns.length > 0
                                        text: smartIndexManager.recentRuns.length > 0
                                              ? ("范围：" + smartIndexManager.recentRuns[0].rootPath)
                                              : ""
                                        wrapMode: Text.WrapAnywhere
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    Label {
                                        visible: smartIndexManager.recentRuns.length > 0
                                        text: smartIndexManager.recentRuns.length > 0
                                              ? ("已扫描 " + smartIndexManager.recentRuns[0].processedFiles
                                                 + " / " + smartIndexManager.recentRuns[0].queuedFiles
                                                 + " 个目录，发现 " + smartIndexManager.recentRuns[0].indexedFiles + " 个文件")
                                              : ""
                                        wrapMode: Text.Wrap
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    Label {
                                        visible: smartIndexManager.recentRuns.length > 0
                                        text: smartIndexManager.recentRuns.length > 0
                                              ? ("跳过目录：" + smartIndexManager.recentRuns[0].skippedDirectories + " 个")
                                              : ""
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    Label {
                                        visible: smartIndexManager.recentRuns.length === 0
                                        text: "扫描完成后，这里会显示最近一次任务的范围和统计。"
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: adviceColumn.implicitHeight + 32

                    ColumnLayout {
                        id: adviceColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "扫描骨架下一步"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            radius: 8
                            color: window.subtleFill
                            border.color: window.withAlpha(window.accentColor, 0.20)
                            implicitHeight: hintOne.implicitHeight + 22

                            Label {
                                id: hintOne
                                anchors.fill: parent
                                anchors.margins: 12
                                text: "先把全盘扫描跑通并稳定落库。这样每次打开应用，都能直接看到目录热度和扫描历史，不必重新开始。"
                                wrapMode: Text.Wrap
                                font.pixelSize: 13
                                color: window.textSecondary
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            radius: 8
                            color: window.subtleFill
                            border.color: window.surfaceBorder
                            implicitHeight: hintTwo.implicitHeight + 22

                            Label {
                                id: hintTwo
                                anchors.fill: parent
                                anchors.margins: 12
                                text: "下一阶段再按目录补文件内容提取、标签分类和关系抽取，这样语义搜索和图谱就能逐步从骨架统计走向真实理解。"
                                wrapMode: Text.Wrap
                                font.pixelSize: 13
                                color: window.textSecondary
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: recentRunsColumn.implicitHeight + 32

                    ColumnLayout {
                        id: recentRunsColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "最近扫描任务"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Repeater {
                            model: smartIndexManager.recentRuns

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 8
                                color: window.subtleFill
                                border.color: window.surfaceBorder
                                implicitHeight: runInfo.implicitHeight + 22

                                Column {
                                    id: runInfo
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 6

                                    Row {
                                        spacing: 8

                                        Label {
                                            text: modelData.rootLabel
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            color: window.textPrimary
                                        }

                                        Label {
                                            text: runStatusLabel(modelData.status)
                                            font.pixelSize: 12
                                            color: modelData.status === "completed" ? window.successColor : window.warningColor
                                        }
                                    }

                                    Label {
                                        text: "已扫描 " + modelData.processedFiles + " / " + modelData.queuedFiles
                                              + " 个目录，发现 " + modelData.indexedFiles + " 个文件"
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }
                                }
                            }
                        }

                        Label {
                            visible: smartIndexManager.recentRuns.length === 0
                            text: "还没有历史任务。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }
                    }
                }
            }
        }
    }

    Component {
        id: smartFileOverviewPage

        Item {
            implicitHeight: fileOverviewLayout.implicitHeight

            ColumnLayout {
                id: fileOverviewLayout
                width: parent.width
                spacing: 18

                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 960 ? 3 : (width > 660 ? 2 : 1)
                    rowSpacing: 14
                    columnSpacing: 14

                    Repeater {
                        model: window.smartFileCards()

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 132
                            radius: 10
                            color: window.surfaceFill
                            border.color: window.surfaceBorder

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Label {
                                    text: modelData.title
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: window.textTertiary
                                }

                                Label {
                                    text: modelData.value
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                    wrapMode: Text.WrapAnywhere
                                }

                                Label {
                                    text: modelData.detail
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: fileHintColumn.implicitHeight + 32

                    ColumnLayout {
                        id: fileHintColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "文件总览希望帮你先回答这些问题"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Repeater {
                            model: [
                                "哪些目录最值得先整理，整理后收益最大？",
                                "哪些文件只是导出残留、重复副本或临时中间件？",
                                "哪些项目资料已经接近完整，哪些还缺关键文档？"
                            ]

                            delegate: Rectangle {
                                required property string modelData

                                Layout.fillWidth: true
                                radius: 8
                                color: window.subtleFill
                                border.color: window.surfaceBorder
                                implicitHeight: textItem.implicitHeight + 20

                                Row {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 10

                                    Rectangle {
                                        width: 8
                                        height: 8
                                        radius: 4
                                        y: 5
                                        color: window.accentColor
                                    }

                                    Label {
                                        id: textItem
                                        width: parent.width - 24
                                        text: modelData
                                        wrapMode: Text.Wrap
                                        font.pixelSize: 13
                                        color: window.textSecondary
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component SmartLocalSearchView: LocalSearchPage {
        indexManager: smartIndexManager
        quickSearchManager: fileQuickSearchManager
        browser: fileBrowser
        accentColor: window.navigationTint
        selectionColor: window.navigationSelectionFill
        primaryTextColor: window.textPrimary
        secondaryTextColor: window.textSecondary
        separatorColor: window.separatorColor
        hoverColor: window.hoverColor
        errorColor: window.dangerColor
        onDirectoryOpened: window.sidebarMode = "regular"
        onOperationError: message => window.showOperationError(message)
        onRelationRequested: path => {
            window.smartSidebarSelection = "relationGraph"
            smartIndexManager.refreshRelationGraph(path)
        }
    }

    Component {
        id: smartFileSearchPage

        SmartLocalSearchView {
            initialQuery: window.localFileSearchDraft
            initialSort: window.localFileSearchSort
            onQueryEdited: query => window.localFileSearchDraft = query
            onSortEdited: sortKey => window.localFileSearchSort = sortKey
        }
    }

    Component {
        id: smartSemanticSearchPage

        SmartLocalSearchView {
            semantic: true
            initialQuery: window.semanticSearchDraft
            onQueryEdited: query => window.semanticSearchDraft = query
        }
    }

    Component {
        id: smartRelationGraphPage

        Item {
            id: graphPage
            implicitHeight: relationLayout.implicitHeight
            property var selectedGraphNode: null

            ColumnLayout {
                id: relationLayout
                width: parent.width
                spacing: 18

                Rectangle {
                    id: graphCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 380
                    radius: 12
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    clip: true

                    RowLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 16
                        anchors.rightMargin: 12
                        height: 42
                        spacing: 8

                        MacSymbolIcon {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            pointSize: 16
                            symbolName: "point.3.connected.trianglepath.dotted"
                            tintColor: window.accentColor
                        }

                        Label {
                            text: "本机文件知识图谱"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Label {
                            Layout.fillWidth: true
                            text: smartIndexManager.graphFocusPath
                            font.pixelSize: 12
                            color: window.textSecondary
                            elide: Text.ElideMiddle
                        }

                        Button {
                            text: "上一级"
                            flat: true
                            enabled: smartIndexManager.graphFocusPath !== "/"
                            onClicked: smartIndexManager.refreshRelationGraph(
                                           smartIndexManager.graphFocusPath + "/..")
                        }

                        Button {
                            text: "当前目录"
                            flat: true
                            onClicked: smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
                        }

                        Button {
                            text: "分析目录"
                            flat: true
                            enabled: !smartIndexManager.scanning && !smartIndexManager.indexing
                            onClicked: smartIndexManager.startScan(smartIndexManager.graphFocusPath)
                        }
                    }

                    Canvas {
                        id: relationCanvas
                        anchors.fill: parent
                        anchors.leftMargin: 22
                        anchors.rightMargin: 22
                        anchors.topMargin: 46
                        anchors.bottomMargin: 28

                        onPaint: {
                            const ctx = getContext("2d")
                            const nodes = smartIndexManager.graphNodes
                            const links = smartIndexManager.graphLinks
                            ctx.clearRect(0, 0, width, height)

                            for (let index = 0; index < links.length; ++index) {
                                const link = links[index]
                                const fromNode = nodes[link.from]
                                const toNode = nodes[link.to]
                                if (!fromNode || !toNode)
                                    continue
                                const fromX = fromNode.x * width
                                const fromY = fromNode.y * height
                                const toX = toNode.x * width
                                const toY = toNode.y * height
                                ctx.lineWidth = link.kind === "duplicate" ? 2.5
                                                : (link.kind === "similar" ? 2.0
                                                : (link.kind === "type" ? 1.2 : 1.6)
                                                )
                                ctx.strokeStyle = link.kind === "duplicate"
                                                  ? "rgba(224, 135, 52, 0.80)"
                                                  : (link.kind === "similar"
                                                     ? "rgba(135, 95, 215, 0.70)"
                                                  : (link.kind === "type"
                                                     ? "rgba(68, 168, 106, 0.52)"
                                                     : "rgba(85, 145, 218, 0.44)"))
                                ctx.setLineDash(link.kind === "type" ? [4, 4]
                                                : (link.kind === "similar" ? [6, 4] : []))
                                ctx.beginPath()
                                ctx.moveTo(fromX, fromY)
                                ctx.lineTo(toX, toY)
                                ctx.stroke()
                            }
                            ctx.setLineDash([])
                        }

                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        Connections {
                            target: smartIndexManager

                            function onGraphChanged() {
                                graphPage.selectedGraphNode = null
                                relationCanvas.requestPaint()
                            }
                        }
                    }

                    Repeater {
                        model: smartIndexManager.graphNodes

                        delegate: Rectangle {
                            id: graphNode
                            required property var modelData

                            width: modelData.kind === "file" || modelData.kind === "directory"
                                   ? 112 : (modelData.kind === "type" ? 66 : modelData.size)
                            height: modelData.kind === "file" || modelData.kind === "directory"
                                    ? 48 : (modelData.kind === "type" ? 42 : modelData.size)
                            radius: modelData.kind === "focus" ? width / 2 : 11
                            color: window.darkAppearance
                                   ? Qt.darker(modelData.color, 2.2) : modelData.color
                            readonly property bool selected: graphPage.selectedGraphNode
                                                             && graphPage.selectedGraphNode.kind === modelData.kind
                                                             && graphPage.selectedGraphNode.title === modelData.title
                                                             && graphPage.selectedGraphNode.path === modelData.path
                            border.color: selected
                                          ? window.accentColor : modelData.border
                            border.width: selected ? 2 : 1
                            x: relationCanvas.x + modelData.x * relationCanvas.width - width / 2
                            y: relationCanvas.y + modelData.y * relationCanvas.height - height / 2

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 16
                                spacing: 2

                                Label {
                                    width: parent.width
                                    text: modelData.title
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideMiddle
                                    maximumLineCount: 1
                                    font.pixelSize: modelData.kind === "focus" ? 14 : 11
                                    font.weight: Font.DemiBold
                                    color: window.darkAppearance ? "#F6F8FA" : "#26303A"
                                }

                                Label {
                                    width: parent.width
                                    text: modelData.subtitle
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    font.pixelSize: 9
                                    color: window.darkAppearance ? "#D6D8DE" : "#6D7480"
                                }
                            }

                            MouseArea {
                                id: graphNodeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    graphPage.selectedGraphNode = graphNode.modelData
                                    if (graphNode.modelData.kind === "directory")
                                        smartIndexManager.refreshRelationGraph(graphNode.modelData.path)
                                }
                                onDoubleClicked: {
                                    if (graphNode.modelData.kind === "file")
                                        fileBrowser.openPath(graphNode.modelData.path)
                                }
                            }

                            ToolTip.visible: graphNodeMouse.containsMouse
                            ToolTip.text: modelData.path.length > 0
                                          ? modelData.path : modelData.subtitle
                            ToolTip.delay: 600
                        }
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 16
                        anchors.bottomMargin: 6
                        spacing: 14

                        Label { text: "● 目录包含"; font.pixelSize: 10; color: "#5391DA" }
                        Label { text: "● 同类型"; font.pixelSize: 10; color: "#44A86A" }
                        Label { text: "● 相同内容"; font.pixelSize: 10; color: "#D28A3C" }
                        Label { text: "● 正文相近"; font.pixelSize: 10; color: "#875FD7" }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    visible: graphPage.selectedGraphNode !== null
                             && (graphPage.selectedGraphNode.kind === "file"
                                 || graphPage.selectedGraphNode.kind === "type")
                    implicitHeight: 50
                    radius: 8
                    color: window.subtleFill
                    border.color: window.surfaceBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 10

                        MacSymbolIcon {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 16
                            pointSize: 16
                            symbolName: graphPage.selectedGraphNode
                                        && graphPage.selectedGraphNode.kind === "type"
                                        ? "square.stack.3d.up" : "doc"
                            tintColor: window.accentColor
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Label {
                                Layout.fillWidth: true
                                text: graphPage.selectedGraphNode
                                      ? graphPage.selectedGraphNode.title : ""
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: window.textPrimary
                                elide: Text.ElideMiddle
                            }
                            Label {
                                Layout.fillWidth: true
                                text: graphPage.selectedGraphNode
                                      ? (graphPage.selectedGraphNode.kind === "type"
                                         ? "绿色虚线连接图中该类型的文件"
                                         : graphPage.selectedGraphNode.path) : ""
                                font.pixelSize: 10
                                color: window.textSecondary
                                elide: Text.ElideMiddle
                            }
                        }

                        Button {
                            visible: graphPage.selectedGraphNode !== null
                                     && graphPage.selectedGraphNode.kind === "file"
                            text: "打开"
                            onClicked: {
                                if (graphPage.selectedGraphNode)
                                    fileBrowser.openPath(graphPage.selectedGraphNode.path)
                            }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 960 ? 4 : (width > 700 ? 2 : 1)
                    rowSpacing: 14
                    columnSpacing: 14

                    Repeater {
                        model: smartIndexManager.graphHighlights

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 118
                            radius: 10
                            color: window.surfaceFill
                            border.color: window.surfaceBorder

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Label {
                                    text: modelData.title
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: window.textTertiary
                                }

                                Label {
                                    text: modelData.value
                                    font.pixelSize: 18
                                    font.weight: Font.DemiBold
                                    color: window.textPrimary
                                    wrapMode: Text.Wrap
                                }

                                Label {
                                    text: modelData.detail
                                    font.pixelSize: 12
                                    color: window.textSecondary
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: relatedItemColumn.implicitHeight + 32

                    ColumnLayout {
                        id: relatedItemColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true

                            Label {
                                text: "当前范围最近文件"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: window.textPrimary
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Button {
                                text: "聚焦当前目录"
                                onClicked: smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
                            }
                        }

                        Repeater {
                            model: smartIndexManager.graphRelatedItems

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 8
                                color: window.subtleFill
                                border.color: window.surfaceBorder
                                implicitHeight: relatedInfo.implicitHeight + 22

                                RowLayout {
                                    id: relatedInfo
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.title
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            color: window.textPrimary
                                            elide: Text.ElideMiddle
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.subtitle
                                            font.pixelSize: 12
                                            color: window.textSecondary
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.path
                                            font.pixelSize: 11
                                            color: window.textTertiary
                                            elide: Text.ElideMiddle
                                        }
                                    }

                                    Button {
                                        text: "打开"
                                        onClicked: fileBrowser.openPath(modelData.path)
                                    }
                                }
                            }
                        }

                        Label {
                            visible: smartIndexManager.graphRelatedItems.length === 0
                            text: "当前范围还没有分析结果；先分析这个目录，再回来查看文件地图。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    visible: false
                    radius: 10
                    color: window.surfaceFill
                    border.color: window.surfaceBorder
                    implicitHeight: relationQuestionsColumn.implicitHeight + 32

                    ColumnLayout {
                        id: relationQuestionsColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "关系图谱应该帮助回答的问题"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Repeater {
                            model: window.relationQuestionCards()

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 8
                                color: window.subtleFill
                                border.color: window.surfaceBorder
                                implicitHeight: relationText.implicitHeight + 22

                                Column {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 6

                                    Label {
                                        text: modelData.title
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                        color: window.textPrimary
                                        wrapMode: Text.Wrap
                                    }

                                    Label {
                                        id: relationText
                                        width: parent.width
                                        text: modelData.detail
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: listViewComponent

        FocusScope {
            focus: true

            ListView {
                id: fileList
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                clip: true
                spacing: 0
                model: fileBrowser
                focus: true
                activeFocusOnTab: true
                currentIndex: window.selectedIndex

                Keys.priority: Keys.BeforeItem
                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_Up && event.key !== Qt.Key_Down
                            || (event.modifiers & ~Qt.ShiftModifier) !== 0)
                        return
                    const delta = event.key === Qt.Key_Up ? -1 : 1
                    window.moveSelection(delta, (event.modifiers & Qt.ShiftModifier) !== 0)
                    if (window.selectedIndex >= 0)
                        fileList.positionViewAtIndex(window.selectedIndex, ListView.Contain)
                    event.accepted = true
                }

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

                    property bool selected: window.isPathSelected(path)
                    property bool contextSelected: entryContextMenu.opened && window.contextEntryPath === path
                    readonly property bool effectiveSelected: selected || contextSelected
                    property bool hovered: listMouse.containsMouse
                    property bool dropHovered: isDir && listDropArea.containsDrag

                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: 10
                        color: dropHovered
                               ? window.accentFill
                               : effectiveSelected
                               ? window.fileSelectionFill
                               : (hovered ? window.hoverColor : "transparent")
                        border.color: dropHovered
                                      ? window.withAlpha(window.accentColor, 0.52) : "transparent"
                    }

                    Rectangle {
                        visible: index < fileList.count - 1 && !effectiveSelected && !hovered && !dropHovered
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 44
                        anchors.rightMargin: 10
                        height: Math.max(0.5, 1 / Screen.devicePixelRatio)
                        color: window.separatorColor
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        RowLayout {
                            spacing: 10
                            Layout.fillWidth: true

                            Image {
                                source: iconSource
                                sourceSize.width: 24
                                sourceSize.height: 24
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                fillMode: Image.PreserveAspectFit
                            }

                            Label {
                                text: name
                                font.pixelSize: 13
                                font.weight: effectiveSelected ? Font.Medium : Font.Normal
                                color: effectiveSelected ? window.fileSelectionText : window.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Label {
                            text: modified
                            font.pixelSize: 12
                            color: window.textSecondary
                            Layout.preferredWidth: window.modifiedColumnWidth
                            elide: Text.ElideRight
                        }

                        Label {
                            text: sizeText
                            font.pixelSize: 12
                            color: window.textSecondary
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: window.sizeColumnWidth
                        }

                        Label {
                            text: kind
                            font.pixelSize: 12
                            color: window.textSecondary
                            Layout.preferredWidth: window.kindColumnWidth
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: listMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            fileList.forceActiveFocus()
                            if (window.isContextMenuTrigger(mouse)) {
                                window.ensureContextSelection(index, path)
                                window.openEntryContextMenu(path,
                                                            name,
                                                            isDir,
                                                            fileBrowser.currentPath)
                                return
                            }
                            window.selectEntry(index, path, mouse.modifiers)
                        }
                        onDoubleClicked: mouse => {
                            if (window.isContextMenuTrigger(mouse))
                                return
                            window.setSingleSelection(index, path)
                            window.runFileAction(fileBrowser.activatePath(path))
                        }
                    }

                    DragHandler {
                        target: null
                        acceptedButtons: Qt.LeftButton
                        onActiveChanged: {
                            if (active)
                                window.beginEntryDrag(index, path)
                        }
                    }

                    DropArea {
                        id: listDropArea
                        anchors.fill: parent
                        enabled: isDir
                        z: 2

                        onEntered: drag => {
                            if ((drag.supportedActions & Qt.CopyAction)
                                    && drag.hasUrls
                                    && window.canCopyDroppedUrls(drag.urls, path))
                                drag.accept(Qt.CopyAction)
                            else
                                drag.accepted = false
                        }
                        onDropped: drop => {
                            if (!(drop.supportedActions & Qt.CopyAction)
                                    || !drop.hasUrls
                                    || !window.copyDroppedUrls(drop.urls, path)) {
                                drop.accepted = false
                                return
                            }
                            drop.accept(Qt.CopyAction)
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: eventPoint => {
                        const position = eventPoint.position
                        if (fileList.indexAt(position.x + fileList.contentX, position.y + fileList.contentY) < 0) {
                            fileList.forceActiveFocus()
                            window.openBackgroundContextMenu(fileBrowser.currentPath)
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: eventPoint => {
                        const position = eventPoint.position
                        if (fileList.indexAt(position.x + fileList.contentX, position.y + fileList.contentY) < 0) {
                            fileList.forceActiveFocus()
                            window.clearSelection()
                        }
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }

        }
    }

    Component {
        id: columnViewComponent

        FocusScope {
            id: columnWorkspace
            focus: true
            activeFocusOnTab: true

            Keys.onPressed: event => {
                if (event.key !== Qt.Key_Up && event.key !== Qt.Key_Down
                        || (event.modifiers & ~Qt.ShiftModifier) !== 0)
                    return
                const delta = event.key === Qt.Key_Up ? -1 : 1
                window.moveSelection(delta, (event.modifiers & Qt.ShiftModifier) !== 0)
                const currentColumn = columnRepeater.itemAt(columnRepeater.count - 1)
                if (currentColumn && window.selectedIndex >= 0)
                    currentColumn.revealSelection()
                event.accepted = true
            }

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

                    function showCurrentColumn() {
                        contentX = Math.max(0, contentWidth - width)
                        const currentColumn = columnRepeater.itemAt(columnRepeater.count - 1)
                        if (currentColumn)
                            currentColumn.revealSelection()
                    }

                    Component.onCompleted: Qt.callLater(showCurrentColumn)

                    Connections {
                        target: columnBrowser

                        function onColumnsChanged() {
                            Qt.callLater(columnFlick.showCurrentColumn)
                        }
                    }

                    Row {
                        id: columnRow
                        height: columnFlick.height
                        spacing: 0

                        Repeater {
                            id: columnRepeater
                            model: columnBrowser.columns

                            delegate: Rectangle {
                                id: columnShell

                                required property var modelData
                                readonly property bool currentDirectory: modelData.directoryPath === fileBrowser.currentPath

                                function revealSelection() {
                                    if (currentDirectory && window.selectedIndex >= 0)
                                        columnList.positionViewAtIndex(window.selectedIndex, ListView.Contain)
                                }

                                width: 220
                                height: columnFlick.height
                                color: window.contentFill

                                Rectangle {
                                    anchors.right: parent.right
                                    width: 1
                                    height: parent.height
                                    color: window.separatorColor
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    Label {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: 14
                                        Layout.rightMargin: 10
                                        Layout.topMargin: 8
                                        Layout.bottomMargin: 3
                                        text: columnShell.modelData.title
                                        elide: Text.ElideMiddle
                                        color: columnShell.currentDirectory ? window.textPrimary : window.textSecondary
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                    }

                                    ListView {
                                        id: columnList
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.leftMargin: 6
                                        Layout.rightMargin: 6
                                        Layout.topMargin: 4
                                        Layout.bottomMargin: 8
                                        clip: true
                                        spacing: 2
                                        model: columnShell.modelData.items

                                        delegate: Item {
                                            id: itemDelegate

                                            required property var modelData

                                            width: columnList.width
                                            height: 30

                                            property bool selected: columnShell.currentDirectory
                                                                    ? window.isPathSelected(modelData.path)
                                                                    : columnShell.modelData.selectedPath === modelData.path
                                            property bool contextSelected: entryContextMenu.opened
                                                                           && window.contextEntryPath === itemDelegate.modelData.path
                                            property bool effectiveSelected: selected || contextSelected
                                            property bool hovered: columnMouse.containsMouse
                                            property bool dropHovered: itemDelegate.modelData.isDir
                                                                       && columnDropArea.containsDrag

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 8
                                                color: dropHovered
                                                       ? window.accentFill
                                                       : effectiveSelected
                                                       ? window.fileSelectionFill
                                                       : (hovered ? window.hoverColor : "transparent")
                                                border.color: dropHovered
                                                              ? window.withAlpha(window.accentColor, 0.52)
                                                              : "transparent"
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 10
                                                anchors.rightMargin: 8
                                                spacing: 8

                                                Image {
                                                    source: itemDelegate.modelData.iconSource
                                                    sourceSize.width: 19
                                                    sourceSize.height: 19
                                                    Layout.preferredWidth: 19
                                                    Layout.preferredHeight: 19
                                                    fillMode: Image.PreserveAspectFit
                                                }

                                                Label {
                                                    text: itemDelegate.modelData.name
                                                    font.pixelSize: 12
                                                    font.weight: effectiveSelected ? Font.Medium : Font.Normal
                                                    color: effectiveSelected
                                                           ? window.fileSelectionText : window.textPrimary
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                MacSymbolIcon {
                                                    visible: itemDelegate.modelData.isDir
                                                    Layout.preferredWidth: visible ? 10 : 0
                                                    Layout.preferredHeight: 10
                                                    pointSize: 10
                                                    weight: "semibold"
                                                    symbolName: "chevron.right"
                                                    tintColor: effectiveSelected
                                                               ? window.fileSelectionText : window.textTertiary
                                                }
                                            }

                                            MouseArea {
                                                id: columnMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                onClicked: mouse => {
                                                    columnWorkspace.forceActiveFocus()
                                                    const entry = itemDelegate.modelData
                                                    const inCurrentDirectory = columnShell.currentDirectory
                                                    if (window.isContextMenuTrigger(mouse)) {
                                                        window.openEntryContextMenu(entry.path,
                                                                                    entry.name,
                                                                                    entry.isDir,
                                                                                    columnShell.modelData.directoryPath)
                                                        return
                                                    }

                                                    if (!inCurrentDirectory || (entry.isDir && mouse.modifiers === Qt.NoModifier))
                                                        columnBrowser.activateEntry(entry.path, entry.isDir)
                                                    if (!entry.isDir || (inCurrentDirectory && mouse.modifiers !== Qt.NoModifier))
                                                        window.selectEntry(fileBrowser.indexForPath(entry.path),
                                                                           entry.path, mouse.modifiers)
                                                }
                                                onDoubleClicked: mouse => {
                                                    if (!window.isContextMenuTrigger(mouse))
                                                        window.runFileAction(fileBrowser.activatePath(itemDelegate.modelData.path))
                                                }
                                            }

                                            DragHandler {
                                                target: null
                                                acceptedButtons: Qt.LeftButton
                                                onActiveChanged: {
                                                    if (active) {
                                                        window.beginEntryDrag(
                                                                    fileBrowser.indexForPath(
                                                                        itemDelegate.modelData.path),
                                                                    itemDelegate.modelData.path)
                                                    }
                                                }
                                            }

                                            DropArea {
                                                id: columnDropArea
                                                anchors.fill: parent
                                                enabled: itemDelegate.modelData.isDir
                                                z: 2

                                                onEntered: drag => {
                                                    if ((drag.supportedActions & Qt.CopyAction)
                                                            && drag.hasUrls
                                                            && window.canCopyDroppedUrls(
                                                                drag.urls,
                                                                itemDelegate.modelData.path))
                                                        drag.accept(Qt.CopyAction)
                                                    else
                                                        drag.accepted = false
                                                }
                                                onDropped: drop => {
                                                    if (!(drop.supportedActions & Qt.CopyAction)
                                                            || !drop.hasUrls
                                                            || !window.copyDroppedUrls(
                                                                drop.urls,
                                                                itemDelegate.modelData.path)) {
                                                        drop.accepted = false
                                                        return
                                                    }
                                                    drop.accept(Qt.CopyAction)
                                                }
                                            }
                                        }

                                        TapHandler {
                                            acceptedButtons: Qt.RightButton
                                            onTapped: eventPoint => {
                                                const position = eventPoint.position
                                                if (columnList.indexAt(position.x + columnList.contentX,
                                                                       position.y + columnList.contentY) < 0)
                                                    window.openBackgroundContextMenu(columnShell.modelData.directoryPath)
                                            }
                                        }

                                        ScrollBar.vertical: ScrollBar {
                                        }
                                    }
                                }

                                BrowserEmptyState {
                                    anchors.centerIn: parent
                                    width: parent.width - 20
                                    visible: columnShell.currentDirectory && columnList.count === 0
                                    compact: true
                                }
                            }
                        }
                    }

                    ScrollBar.horizontal: ScrollBar {
                    }
                }

                Rectangle {
                    Layout.preferredWidth: window.compactBrowser ? 184 : 232
                    Layout.fillHeight: true
                    color: window.palette.window

                    Rectangle {
                        anchors.left: parent.left
                        width: 1
                        height: parent.height
                        color: window.separatorColor
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Rectangle {
                            width: 96
                            height: 96
                            radius: 0
                            color: "transparent"
                            border.color: "transparent"
                            anchors.horizontalCenter: parent.horizontalCenter

                            Image {
                                anchors.centerIn: parent
                                width: 64
                                height: 64
                                source: columnBrowser.previewItem.iconSource || ""
                                sourceSize.width: 64
                                sourceSize.height: 64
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
                            color: window.separatorColor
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
        id: galleryViewComponent

        FinderGalleryView {
            browserModel: fileBrowser
            selectedPaths: window.selectedPaths
            currentIndex: window.selectedIndex
            backgroundColor: window.contentFill
            chromeColor: window.palette.window
            primaryTextColor: window.textPrimary
            secondaryTextColor: window.textSecondary
            tertiaryTextColor: window.textTertiary
            separatorColor: window.separatorColor
            accentColor: window.accentColor
            selectionColor: window.fileSelectionFill
            hoverColor: window.hoverColor
            dropValidator: (urls, targetPath) => window.canCopyDroppedUrls(urls, targetPath)
            dropHandler: (urls, targetPath) => window.copyDroppedUrls(urls, targetPath)

            onEntryClicked: (index, path, modifiers) => window.selectEntry(index, path, modifiers)
            onEntryDoubleClicked: index => {
                const path = fileBrowser.pathAt(index)
                window.setSingleSelection(index, path)
                window.runFileAction(fileBrowser.activatePath(path))
            }
            onEntryContextRequested: (index, path, name, isDir) => {
                window.ensureContextSelection(index, path)
                window.openEntryContextMenu(path, name, isDir, fileBrowser.currentPath)
            }
            onEntryDragRequested: (index, path) => window.beginEntryDrag(index, path)
            onBackgroundContextRequested: window.openBackgroundContextMenu(fileBrowser.currentPath)
            onMoveRequested: (delta, extendSelection) => window.moveSelection(delta, extendSelection)
        }
    }

    Component {
        id: gridViewComponent

        FocusScope {
            focus: true

            GridView {
                id: gridView
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                model: fileBrowser
                cellWidth: 120
                cellHeight: 120
                clip: true
                focus: true
                activeFocusOnTab: true
                currentIndex: window.selectedIndex

                Keys.priority: Keys.BeforeItem
                Keys.onPressed: event => {
                    if ((event.modifiers & ~Qt.ShiftModifier) !== 0)
                        return
                    const columns = Math.max(1, Math.floor(width / cellWidth))
                    let delta = 0
                    if (event.key === Qt.Key_Left)
                        delta = -1
                    else if (event.key === Qt.Key_Right)
                        delta = 1
                    else if (event.key === Qt.Key_Up)
                        delta = -columns
                    else if (event.key === Qt.Key_Down)
                        delta = columns
                    else
                        return
                    window.moveSelection(delta, (event.modifiers & Qt.ShiftModifier) !== 0)
                    if (window.selectedIndex >= 0)
                        gridView.positionViewAtIndex(window.selectedIndex, GridView.Contain)
                    event.accepted = true
                }

                delegate: Item {
                    width: gridView.cellWidth
                    height: gridView.cellHeight

                    required property int index
                    required property string name
                    required property string path
                    required property string iconSource
                    required property bool isDir

                    property bool selected: window.isPathSelected(path)
                    property bool contextSelected: entryContextMenu.opened && window.contextEntryPath === path
                    readonly property bool effectiveSelected: selected || contextSelected
                    property bool hovered: gridMouse.containsMouse
                    property bool dropHovered: isDir && gridDropArea.containsDrag

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: 14
                        color: dropHovered ? window.accentFill
                                           : effectiveSelected ? window.fileSelectionFill
                                           : (hovered ? window.hoverColor : "transparent")
                        border.color: dropHovered
                                      ? window.withAlpha(window.accentColor, 0.52) : "transparent"
                    }

                    Image {
                        id: gridIcon
                        anchors.top: parent.top
                        anchors.topMargin: 13
                        anchors.horizontalCenter: parent.horizontalCenter
                        source: iconSource
                        sourceSize.width: 64
                        sourceSize.height: 64
                        width: 64
                        height: 64
                        fillMode: Image.PreserveAspectFit
                    }

                    Label {
                        anchors.top: gridIcon.bottom
                        anchors.topMargin: 4
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        text: name
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        color: effectiveSelected ? window.fileSelectionText : window.textPrimary
                        font.pixelSize: 12
                        font.weight: effectiveSelected ? Font.Medium : Font.Normal
                    }

                    MouseArea {
                        id: gridMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            gridView.forceActiveFocus()
                            if (window.isContextMenuTrigger(mouse)) {
                                window.ensureContextSelection(index, path)
                                window.openEntryContextMenu(path,
                                                            name,
                                                            isDir,
                                                            fileBrowser.currentPath)
                                return
                            }
                            window.selectEntry(index, path, mouse.modifiers)
                        }
                        onDoubleClicked: mouse => {
                            if (window.isContextMenuTrigger(mouse))
                                return
                            window.setSingleSelection(index, path)
                            window.runFileAction(fileBrowser.activatePath(path))
                        }
                    }

                    DragHandler {
                        target: null
                        acceptedButtons: Qt.LeftButton
                        onActiveChanged: {
                            if (active)
                                window.beginEntryDrag(index, path)
                        }
                    }

                    DropArea {
                        id: gridDropArea
                        anchors.fill: parent
                        enabled: isDir
                        z: 2

                        onEntered: drag => {
                            if ((drag.supportedActions & Qt.CopyAction)
                                    && drag.hasUrls
                                    && window.canCopyDroppedUrls(drag.urls, path))
                                drag.accept(Qt.CopyAction)
                            else
                                drag.accepted = false
                        }
                        onDropped: drop => {
                            if (!(drop.supportedActions & Qt.CopyAction)
                                    || !drop.hasUrls
                                    || !window.copyDroppedUrls(drop.urls, path)) {
                                drop.accepted = false
                                return
                            }
                            drop.accept(Qt.CopyAction)
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: eventPoint => {
                        const position = eventPoint.position
                        if (gridView.indexAt(position.x + gridView.contentX, position.y + gridView.contentY) < 0) {
                            gridView.forceActiveFocus()
                            window.openBackgroundContextMenu(fileBrowser.currentPath)
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: eventPoint => {
                        const position = eventPoint.position
                        if (gridView.indexAt(position.x + gridView.contentX, position.y + gridView.contentY) < 0) {
                            gridView.forceActiveFocus()
                            window.clearSelection()
                        }
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }

        }
    }
}

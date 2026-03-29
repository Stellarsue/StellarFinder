import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import QtCore
import StellarFinder

ApplicationWindow {
    id: window

    width: 1160
    height: 720
    minimumWidth: 920
    minimumHeight: 580
    visible: true
    title: window.settingsPageActive
           ? "设置"
           : (window.smartModeActive ? window.smartSelectionTitle() : fileBrowser.currentFolderName)
    color: "#F0F1F4"
    font.family: ".AppleSystemUIFont"

    property int selectedIndex: -1
    property string viewMode: "list"
    property string sidebarMode: "regular"
    property string smartSidebarSelection: "overviewDashboard"
    property bool settingsPageActive: false
    property string settingsSelection: "general"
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
    readonly property bool smartModeActive: sidebarMode === "smart"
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

    Settings {
        id: appPreferences
        category: "Preferences"
        property string startupSidebarMode: "regular"
        property string defaultViewMode: "list"
        property real preferredSidebarWidth: 220
        property bool autoStartSmartScan: true
        property bool rememberLastMode: true
        property bool showStatusPath: true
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

        if (smartModeActive && appPreferences.autoStartSmartScan
                && !smartIndexManager.scanning && !smartIndexManager.hasScanResults)
            smartIndexManager.startFullScan()
    }

    onSmartSidebarSelectionChanged: {
        if (smartSidebarSelection === "relationGraph")
            smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
    }

    onSettingsPageActiveChanged: {
        if (settingsPageActive)
            ensureSettingsSelectionVisible()
    }

    onDeveloperModeChanged: ensureSettingsSelectionVisible()

    Connections {
        target: fileBrowser

        function onCurrentPathChanged() {
            smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
        }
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
               || (mouse.button === Qt.LeftButton && (mouse.modifiers & Qt.ControlModifier))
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
            return "文件总览"
        case "fileSearch":
            return "文件检索"
        case "semanticSearch":
            return "语义搜索"
        case "relationGraph":
            return "文件关系图谱"
        default:
            return "资料总览"
        }
    }

    function smartSelectionSubtitle() {
        switch (smartSidebarSelection) {
        case "overviewFiles":
            return "从整理、清理、完整度和缺失项角度审视当前资料范围，帮助你快速决定先处理什么。"
        case "fileSearch":
            return "基于本地扫描结果做文件名包含匹配，快速把命中的文件直接列出来。"
        case "semanticSearch":
            return "围绕全盘索引、内容提取、语义理解和自动聚合搭建下一代资料检索入口。"
        case "relationGraph":
            return "把文件、人物、客户、合同、主题和项目串成关系网络，回答“它和什么有关”。"
        default:
            return "在这里统一处理扫描进度和资料规模，后续检索能力都基于扫描结果展开。"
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
            return "智能入库"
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
            return "配置智能模式进入方式、扫描行为和数据库相关信息。"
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

    function semanticFeatureCards() {
        return [
            { title: "全盘索引", detail: "遍历本机目录，建立文件、目录、时间、体积、格式和项目归属索引。" },
            { title: "文件内容提取", detail: "抽取 PDF、Office、Markdown、邮件、字幕、图片 OCR 等文本内容。" },
            { title: "智能标签分类", detail: "自动打上客户、主题、阶段、资料类型、敏感级别和归档状态标签。" },
            { title: "语义搜索", detail: "支持用自然语言搜索，例如“去年给某客户的报价和合同”。" },
            { title: "项目自动聚合", detail: "把分散在不同目录的相关资料按主题、客户或项目自动归并。" },
            { title: "重复 / 近重复发现", detail: "区分精确重复与语义近似材料，帮助瘦身资料库。" },
            { title: "资料总览仪表盘", detail: "持续展示资料规模、热点主题、关键缺口和清理收益。" }
        ]
    }

    function semanticQueryChips() {
        return [
            "找出和“报价单”相关的所有合同",
            "过去 30 天新增的客户资料",
            "某个项目缺少哪些关键文档",
            "内容近似但名字不同的文件",
            "某个人名出现在哪些文档里"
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
        ensureLicenseMacAddress()
        if (licenseManager.storedLicenseKey.length > 0)
            appPreferences.licenseKey = licenseManager.storedLicenseKey
        if (licenseManager.storedMacAddress.length > 0)
            appPreferences.licenseMacAddress = licenseManager.storedMacAddress
        ensureSettingsSelectionVisible()
        if (appPreferences.defaultViewMode === "grid" || appPreferences.defaultViewMode === "columns"
                || appPreferences.defaultViewMode === "gallery")
            window.viewMode = appPreferences.defaultViewMode
        window.sidebarWidth = Math.max(200, Math.min(280, appPreferences.preferredSidebarWidth))
        window.sidebarMode = appPreferences.startupSidebarMode === "smart" ? "smart" : "regular"
        smartIndexManager.refreshRelationGraph(fileBrowser.currentPath)
        if (smartModeActive && appPreferences.autoStartSmartScan
                && !smartIndexManager.scanning && !smartIndexManager.hasScanResults)
            smartIndexManager.startFullScan()
        const availableWidth = Screen.desktopAvailableWidth || Screen.width
        const availableHeight = Screen.desktopAvailableHeight || Screen.height
        x = Math.max(0, Math.round((availableWidth - width) / 2))
        y = Math.max(24, Math.round((availableHeight - height) / 2))
        if (!developerMode)
            licenseManager.performStartupCheck()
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

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.OpenHandCursor
            onPressed: mouse => {
                if (mouse.button === Qt.LeftButton)
                    window.beginWindowDrag()
            }
        }

        RowLayout {
            visible: !window.smartModeActive && !window.settingsPageActive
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
                enabled: !window.smartModeActive
                opacity: enabled ? 1.0 : 0.42
                currentMode: window.viewMode
                onModeChosen: mode => window.viewMode = mode
            }

            Rectangle {
                Layout.preferredWidth: 214
                Layout.preferredHeight: 34
                radius: 10
                color: Qt.rgba(1.0, 1.0, 1.0, 0.74)
                border.color: "#E0E2E8"
                opacity: window.smartModeActive ? 0.56 : 1.0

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
                    enabled: !window.smartModeActive
                    placeholderText: window.smartModeActive ? "智能模式使用下方工作台" : "搜索"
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

        RowLayout {
            visible: window.smartModeActive && !window.settingsPageActive
            anchors.fill: parent
            anchors.leftMargin: titlebarInset
            anchors.rightMargin: 18
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 14
                color: "#EAF3FF"
                border.color: "#D8E8FF"

                MacSymbolIcon {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    pointSize: 18
                    symbolName: "sparkles"
                    tintColor: window.accentColor
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 40

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 2

                    Label {
                        text: "智能模式"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: smartIndexManager.scanning
                              ? ("全盘扫描中 · " + smartIndexManager.currentScanPath)
                              : "默认进行全盘扫描骨架统计，后续逐步接入内容解析和语义能力"
                        font.pixelSize: 12
                        color: window.textSecondary
                        elide: Text.ElideMiddle
                        Layout.fillWidth: true
                    }
                }
            }

            Rectangle {
                radius: 9
                color: smartIndexManager.scanning ? "#EAF7F2" : "#F4F6FB"
                border.color: smartIndexManager.scanning ? "#D4EBDD" : "#E2E6EE"
                Layout.preferredHeight: 28
                Layout.preferredWidth: smartHeaderStatus.implicitWidth + 20

                Label {
                    id: smartHeaderStatus
                    anchors.centerIn: parent
                    text: smartIndexManager.scanning
                          ? ("文件 " + smartIndexManager.scannedFileCount + " · 文件夹 " + smartIndexManager.scannedDirectoryCount)
                          : "等待扫描"
                    font.pixelSize: 12
                    color: smartIndexManager.scanning ? "#177D62" : window.textSecondary
                }
            }
        }

        RowLayout {
            visible: window.settingsPageActive
            anchors.fill: parent
            anchors.leftMargin: titlebarInset
            anchors.rightMargin: 18
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                radius: 14
                color: "#F1F5FB"
                border.color: "#E0E7F1"

                MacSymbolIcon {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    pointSize: 18
                    symbolName: "gearshape"
                    tintColor: "#5D6B80"
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 40

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 2

                    Label {
                        text: "设置"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: window.settingsSelectionTitle() + " · " + window.settingsSelectionSubtitle()
                        font.pixelSize: 12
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

    ListModel {
        id: smartSidebarModel

        ListElement {
            title: "资料总览"
            section: "资料总览"
            symbolName: "square.grid.2x2"
            smartKey: "overviewDashboard"
        }
        ListElement {
            title: "文件总览"
            section: "资料总览"
            symbolName: "doc.on.doc"
            smartKey: "overviewFiles"
        }
        ListElement {
            title: "语义搜索"
            section: "语义检索"
            symbolName: "magnifyingglass"
            smartKey: "semanticSearch"
        }
        ListElement {
            title: "文件检索"
            section: "语义检索"
            symbolName: "doc.text.magnifyingglass"
            smartKey: "fileSearch"
        }
        ListElement {
            title: "文件关系图谱"
            section: "文件关系图谱"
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
            symbolName: "rectangle.split.3x1"
            settingsKey: "browse"
            devOnly: false
        }
        ListElement {
            title: "智能入库"
            subtitle: "扫描与数据库"
            symbolName: "externaldrive.badge.plus"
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
            symbolName: "plus.rectangle.on.key"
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

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 8
                anchors.bottomMargin: 10
                spacing: 10

                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: window.smartModeActive ? smartSidebarComponent : regularSidebarComponent
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    Layout.preferredHeight: 74
                    radius: 12
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.56)
                    border.color: "#DCE0E8"

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        spacing: 8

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

                            Rectangle {
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                radius: 8
                                color: window.settingsPageActive ? sidebarSelectedFill : "#F6F8FB"
                                border.color: window.settingsPageActive ? accentBorder : "#D8DCE4"

                                MacSymbolIcon {
                                    anchors.centerIn: parent
                                    width: 13
                                    height: 13
                                    pointSize: 13
                                    symbolName: "gearshape"
                                    tintColor: window.settingsPageActive ? window.accentColor : "#6D7480"
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        window.settingsPageActive = true
                                        window.settingsSelection = "general"
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: 10
                            color: Qt.rgba(0.969, 0.973, 0.982, 0.96)
                            border.color: "#D8DCE4"

                            Rectangle {
                                width: (parent.width - 4) / 2
                                height: parent.height - 4
                                radius: 8
                                x: window.smartModeActive ? width + 2 : 2
                                y: 2
                                color: "#FFFFFF"
                                border.color: window.smartModeActive ? "#DCE8FB" : "#D8DCE4"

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

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        MacSymbolIcon {
                                            width: 12
                                            height: 12
                                            pointSize: 12
                                            symbolName: "folder"
                                            tintColor: window.smartModeActive ? "#7B808A" : window.accentColor
                                        }

                                        Label {
                                            text: "常规"
                                            font.pixelSize: 12
                                            font.weight: window.smartModeActive ? Font.Medium : Font.DemiBold
                                            color: window.smartModeActive ? "#666B74" : "#1858AF"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            window.settingsPageActive = false
                                            window.sidebarMode = "regular"
                                        }
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 6

                                        MacSymbolIcon {
                                            width: 12
                                            height: 12
                                            pointSize: 12
                                            symbolName: "sparkles"
                                            tintColor: window.smartModeActive ? window.accentColor : "#7B808A"
                                        }

                                        Label {
                                            text: "智能"
                                            font.pixelSize: 12
                                            font.weight: window.smartModeActive ? Font.DemiBold : Font.Medium
                                            color: window.smartModeActive ? "#1858AF" : "#666B74"
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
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
        }

        Rectangle {
            id: contentPane
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: window.contentFill

            Loader {
                anchors.fill: parent
                sourceComponent: window.settingsPageActive
                                 ? settingsWorkspaceComponent
                                 : (window.smartModeActive ? smartWorkspaceComponent : regularWorkspaceComponent)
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
                    onClicked: {
                        window.settingsPageActive = false
                        fileBrowser.setCurrentPath(path)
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
                        symbolName: smartSidebarDelegate.symbolName
                        pointSize: 15
                        width: 18
                        height: 16
                        Layout.minimumWidth: 18
                        Layout.preferredWidth: 18
                        Layout.alignment: Qt.AlignVCenter
                        weight: "medium"
                        tintColor: active ? accentColor
                                          : (smartSidebarDelegate.section === "文件关系图谱" ? "#7D68FF"
                                                                                              : (smartSidebarDelegate.section === "语义检索" ? "#1E9C78" : "#2B8BFF"))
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

        Item {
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
                            visible: appPreferences.showStatusPath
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

    Component {
        id: settingsWorkspaceComponent

        Item {
            RowLayout {
                anchors.fill: parent
                spacing: 0

                Rectangle {
                    Layout.preferredWidth: 236
                    Layout.fillHeight: true
                    color: Qt.rgba(0.958, 0.964, 0.975, 0.96)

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
                                height: visibleInSidebar ? 46 : 0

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
                                    radius: 10
                                    color: active ? Qt.rgba(0.09, 0.45, 0.96, 0.12)
                                                  : (hovered ? Qt.rgba(1.0, 1.0, 1.0, 0.56) : "transparent")
                                    border.color: active ? Qt.rgba(0.09, 0.45, 0.96, 0.18) : "transparent"
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 9

                                    Rectangle {
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        radius: 8
                                        color: active ? "#EAF3FF" : Qt.rgba(1.0, 1.0, 1.0, 0.7)
                                        border.color: active ? "#D8E8FF" : "#E3E7EE"

                                        MacSymbolIcon {
                                            anchors.centerIn: parent
                                            width: 13
                                            height: 13
                                            pointSize: 13
                                            symbolName: settingsEntryDelegate.symbolName
                                            tintColor: active ? window.accentColor : "#6D7480"
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Label {
                                            text: title
                                            font.pixelSize: 12
                                            font.weight: active ? Font.DemiBold : Font.Medium
                                            color: active ? "#1758B0" : window.textPrimary
                                        }

                                        Label {
                                            text: subtitle
                                            font.pixelSize: 10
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
                                    cursorShape: Qt.PointingHandCursor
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
                    color: "#F4F5F8"

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 1
                        color: "#E1E4EA"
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
                    width: parent.width
                    spacing: 4

                    Label {
                        text: "常规"
                        font.pixelSize: 28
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                            height: 1
                            color: "#ECEFF4"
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                            height: 1
                            color: "#ECEFF4"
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
                    width: parent.width
                    spacing: 4

                    Label {
                        text: "浏览"
                        font.pixelSize: 28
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                            height: 1
                            color: "#ECEFF4"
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
                                        from: 200
                                        to: 280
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
                    width: parent.width
                    spacing: 4

                    Label {
                        text: "智能入库"
                        font.pixelSize: 28
                        font.weight: Font.DemiBold
                        color: window.textPrimary
                    }

                    Label {
                        text: "管理智能模式的扫描行为和本地数据库。"
                        font.pixelSize: 13
                        color: window.textSecondary
                        wrapMode: Text.Wrap
                    }
                }

                Rectangle {
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                                        text: "进入智能模式时自动开始全盘扫描"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: "首次进入智能模式后自动启动扫描骨架。"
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
                            height: 1
                            color: "#ECEFF4"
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
                                        text: "默认扫描根目录"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: window.textPrimary
                                    }

                                    Label {
                                        text: smartIndexManager.fullScanRoot
                                        font.pixelSize: 11
                                        color: window.textSecondary
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: "#ECEFF4"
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                            text: smartIndexManager.scanning ? "当前正在扫描中。" : "当前没有运行中的扫描任务。"
                            font.pixelSize: 11
                            color: window.textSecondary
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            radius: 12
                            color: "#F7F9FC"
                            border.color: "#E6EAF1"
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
                            text: "扫描控制集中在智能模式的“资料总览”，文件检索已拆到“语义检索”分组。"
                            font.pixelSize: 11
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }
                    }
                }

                Label {
                    text: "当前阶段先把扫描结果稳定落库，后续语义能力会基于这些扫描结果逐步补齐。"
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
                    width: parent.width
                    spacing: 4

                    Label {
                        text: "授权"
                        font.pixelSize: 28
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                                color: "#E8F7ED"
                                border.color: "#CFE8D7"

                                MacSymbolIcon {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    pointSize: 16
                                    symbolName: "checkmark.seal.fill"
                                    tintColor: "#1E7A37"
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
                                    color: "#1E7A37"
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                                radius: 10
                                color: "#F7F8FB"
                                border.color: licenseKeyInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                    radius: 10
                                    color: "#F7F8FB"
                                    border.color: licenseMacInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                          : (window.licenseValidateSuccess ? "#1E7A37" : "#BA3F36"))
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
                    width: parent.width
                    spacing: 4

                    Label {
                        text: "申请授权"
                        font.pixelSize: 28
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                                        radius: 10
                                        color: "#F7F8FB"
                                        border.color: applicantInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                        radius: 10
                                        color: "#F7F8FB"
                                        border.color: sourceInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                        radius: 10
                                        color: "#F7F8FB"
                                        border.color: validityDaysInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                          : (window.licenseApplySuccess ? "#1E7A37" : "#BA3F36"))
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
                    width: parent.width
                    spacing: 4

                    Label {
                        text: "管理授权"
                        font.pixelSize: 28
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                                        radius: 10
                                        color: "#F7F8FB"
                                        border.color: managePageInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                        radius: 10
                                        color: "#F7F8FB"
                                        border.color: managePageSizeInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                        radius: 10
                                        color: "#F7F8FB"
                                        border.color: manageStatusInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                    radius: 10
                                    color: "#F7F8FB"
                                    border.color: manageKeywordInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                          : (window.licenseListSuccess ? "#1E7A37" : "#BA3F36"))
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                                color: "#F8FAFD"
                                border.color: "#E5EAF2"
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
                    width: parent.width
                    spacing: 4

                    Label {
                        text: "删除授权"
                        font.pixelSize: 28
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                                radius: 10
                                color: "#F7F8FB"
                                border.color: deleteLicenseKeyInput.activeFocus ? "#BCD4FF" : "#D7DCE6"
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
                                          : (window.licenseDeleteSuccess ? "#1E7A37" : "#BA3F36"))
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
                    width: parent.width
                    spacing: 4

                    Label {
                        text: "关于"
                        font.pixelSize: 28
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
                    width: parent.width
                    radius: 14
                    color: "#FFFFFF"
                    border.color: "#E3E7EE"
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
                            height: 1
                            color: "#ECEFF4"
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
                            height: 1
                            color: "#ECEFF4"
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
                            height: 1
                            color: "#ECEFF4"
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
                            height: 1
                            color: "#ECEFF4"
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
            Flickable {
                id: smartScroll
                anchors.fill: parent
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
                        radius: 22
                        color: Qt.rgba(1.0, 1.0, 1.0, 0.82)
                        border.color: "#E6EAF1"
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
                                    radius: 14
                                    color: "#EAF3FF"
                                    border.color: "#D8E8FF"

                                    MacSymbolIcon {
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        pointSize: 18
                                        symbolName: window.smartSidebarSelection === "relationGraph"
                                                    ? "point.3.connected.trianglepath.dotted"
                                                    : ((window.smartSidebarSelection === "semanticSearch"
                                                        || window.smartSidebarSelection === "fileSearch")
                                                       ? "magnifyingglass"
                                                       : "sparkles")
                                        tintColor: window.smartSidebarSelection === "relationGraph"
                                                   ? "#715CFF"
                                                   : ((window.smartSidebarSelection === "semanticSearch"
                                                       || window.smartSidebarSelection === "fileSearch") ? "#14896A" : window.accentColor)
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
                                    color: "#F4F6FB"
                                    border.color: "#E2E6EE"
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
                                    color: "#F7F9FC"
                                    border.color: "#E6EAF1"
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
                                color: "#BA3F36"
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    Loader {
                        width: parent.width
                        sourceComponent: window.smartSidebarSelection === "overviewFiles"
                                         ? smartFileOverviewPage
                                         : (window.smartSidebarSelection === "fileSearch"
                                            ? smartFileSearchPage
                                         : (window.smartSidebarSelection === "semanticSearch"
                                            ? smartSemanticSearchPage
                                            : (window.smartSidebarSelection === "relationGraph"
                                               ? smartRelationGraphPage
                                               : smartOverviewDashboardPage)))
                    }
                }

                ScrollBar.vertical: ScrollBar {
                }
            }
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
                            radius: 18
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#E6EAF1"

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
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.88)
                    border.color: "#E6EAF1"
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
                                color: smartIndexManager.scanning ? "#EAF7F2" : "#F4F6FB"
                                border.color: smartIndexManager.scanning ? "#D4EBDD" : "#E2E6EE"
                                Layout.preferredHeight: 28
                                Layout.preferredWidth: scanStateLabel.implicitWidth + 20

                                Label {
                                    id: scanStateLabel
                                    anchors.centerIn: parent
                                    text: smartIndexManager.scanning ? "扫描进行中" : "等待扫描"
                                    font.pixelSize: 12
                                    color: smartIndexManager.scanning ? "#177D62" : window.textSecondary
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
                            color: "#BA3F36"
                            wrapMode: Text.Wrap
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                    border.color: "#E6EAF1"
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
                                radius: 16
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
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
                                radius: 16
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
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
                    radius: 20
                    color: Qt.rgba(0.992, 0.994, 0.998, 0.92)
                    border.color: "#E6EAF1"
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
                            radius: 14
                            color: "#F7FAFF"
                            border.color: "#DDE8F8"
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
                            radius: 14
                            color: "#FBFCFF"
                            border.color: "#E6EAF1"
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
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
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
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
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
                                            color: modelData.status === "completed" ? "#1E8A6A" : "#8A6A1E"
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
                            radius: 18
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#E6EAF1"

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
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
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
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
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

    Component {
        id: smartFileSearchPage

        Item {
            implicitHeight: fileSearchLayout.implicitHeight

            ColumnLayout {
                id: fileSearchLayout
                width: parent.width
                spacing: 18

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.88)
                    border.color: "#E6EAF1"
                    implicitHeight: fileSearchColumn.implicitHeight + 32

                    ColumnLayout {
                        id: fileSearchColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Label {
                                text: "文件检索"
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: window.textPrimary
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Label {
                                text: smartIndexManager.fileSearchQuery.length > 0
                                      ? ("已命中 " + smartIndexManager.fileSearchResults.length + " 条")
                                      : ("默认展示 " + smartIndexManager.fileSearchResults.length
                                         + " 条记录 · 扫描库约 " + smartIndexManager.scannedFileCount + " 个文件")
                                font.pixelSize: 12
                                color: window.textSecondary
                            }
                        }

                        Label {
                            text: "像 Everything 一样按文件名包含关系做检索；该页面只消费扫描结果，不负责触发扫描。"
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            radius: 13
                            color: "#F7FAFE"
                            border.color: "#DDE8F8"
                            implicitHeight: fileSearchRow.implicitHeight + 18

                            RowLayout {
                                id: fileSearchRow
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                MacSymbolIcon {
                                    width: 16
                                    height: 16
                                    pointSize: 16
                                    symbolName: "magnifyingglass"
                                    tintColor: "#158A6B"
                                }

                                TextField {
                                    id: fileSearchField
                                    Layout.fillWidth: true
                                    placeholderText: "输入文件名片段，例如：合同、报价、2025"
                                    text: smartIndexManager.fileSearchQuery
                                    onTextChanged: smartIndexManager.searchFiles(text)
                                    onAccepted: smartIndexManager.searchFiles(text)
                                }

                                Button {
                                    text: "清空"
                                    enabled: fileSearchField.text.length > 0
                                    onClicked: {
                                        fileSearchField.clear()
                                        smartIndexManager.searchFiles("")
                                    }
                                }
                            }
                        }

                        Label {
                            visible: !smartIndexManager.hasScanResults
                            text: "先到“资料总览”完成一次扫描，文件检索才能从本地扫描库里读到文件名。"
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }

                        Label {
                            visible: smartIndexManager.hasScanResults && fileSearchField.text.length === 0
                            text: "默认先列出最近扫描到的文件记录，输入任意文件名片段后会进一步筛选。"
                            font.pixelSize: 12
                            color: window.textSecondary
                            wrapMode: Text.Wrap
                        }

                        Repeater {
                            model: smartIndexManager.fileSearchResults

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: fileSearchResultInfo.implicitHeight + 24

                                ColumnLayout {
                                    id: fileSearchResultInfo
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            color: window.textPrimary
                                            elide: Text.ElideMiddle
                                        }

                                        Rectangle {
                                            radius: 8
                                            color: "#EAF7F2"
                                            border.color: "#D4EBDD"
                                            width: fileSearchKindLabel.implicitWidth + 16
                                            height: 24

                                            Label {
                                                id: fileSearchKindLabel
                                                anchors.centerIn: parent
                                                text: modelData.kind
                                                font.pixelSize: 11
                                                color: "#177D62"
                                            }
                                        }
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.directoryPath
                                        elide: Text.ElideMiddle
                                        font.pixelSize: 11
                                        color: window.textTertiary
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        Label {
                                            text: modelData.sizeText
                                            font.pixelSize: 11
                                            color: window.textSecondary
                                        }

                                        Label {
                                            text: modelData.modifiedAt.length > 0
                                                  ? ("修改时间 " + modelData.modifiedAt)
                                                  : "修改时间未知"
                                            font.pixelSize: 11
                                            color: window.textSecondary
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Button {
                                            text: "打开"
                                            onClicked: fileBrowser.openPath(modelData.path)
                                        }

                                        Button {
                                            text: "打开目录"
                                            onClicked: fileBrowser.openPath(modelData.directoryPath)
                                        }

                                        Button {
                                            text: "复制路径"
                                            onClicked: fileBrowser.copyPathToClipboard(modelData.path)
                                        }
                                    }
                                }
                            }
                        }

                        Label {
                            visible: smartIndexManager.hasScanResults
                                     && fileSearchField.text.length > 0
                                     && smartIndexManager.fileSearchResults.length === 0
                            text: "没有命中文件名，换一个关键词试试。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }

                        Label {
                            visible: smartIndexManager.fileSearchResults.length > 0
                            text: fileSearchField.text.length > 0
                                  ? "为避免列表过长，这里最多展示前 200 条命中结果。"
                                  : "默认展示最近 200 条扫描记录，方便先确认本地已经有检索数据。"
                            font.pixelSize: 11
                            color: window.textTertiary
                        }
                    }
                }
            }
        }
    }

    Component {
        id: smartSemanticSearchPage

        Item {
            implicitHeight: semanticLayout.implicitHeight

            ColumnLayout {
                id: semanticLayout
                width: parent.width
                spacing: 18

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
                    implicitHeight: semanticHero.implicitHeight + 30

                    ColumnLayout {
                        id: semanticHero
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: semanticSearchRow.implicitHeight + 18
                            radius: 13
                            color: "#F7FAFE"
                            border.color: "#DDE8F8"

                            RowLayout {
                                id: semanticSearchRow
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                MacSymbolIcon {
                                    width: 16
                                    height: 16
                                    pointSize: 16
                                    symbolName: "magnifyingglass"
                                    tintColor: "#158A6B"
                                }

                                TextField {
                                    id: semanticQueryField
                                    Layout.fillWidth: true
                                    placeholderText: "例如：去年某客户的报价、合同和会议纪要"
                                    text: smartIndexManager.semanticQuery
                                    onAccepted: smartIndexManager.searchSemantic(text)
                                }

                                Button {
                                    text: "搜索"
                                    onClicked: smartIndexManager.searchSemantic(semanticQueryField.text)
                                }

                                Button {
                                    text: "清空"
                                    enabled: semanticQueryField.text.length > 0
                                    onClicked: {
                                        semanticQueryField.clear()
                                        smartIndexManager.searchSemantic("")
                                    }
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: window.semanticQueryChips()

                                delegate: Rectangle {
                                    required property string modelData

                                    radius: 9
                                    color: "#F5F7FB"
                                    border.color: "#E2E7F0"
                                    height: 28
                                    width: chipLabel.implicitWidth + 18

                                    Label {
                                        id: chipLabel
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            semanticQueryField.text = modelData
                                            smartIndexManager.searchSemantic(modelData)
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14

                            Label {
                                text: smartIndexManager.semanticResults.length > 0
                                      ? "已找到 " + smartIndexManager.semanticResults.length + " 条候选结果"
                                      : (smartIndexManager.indexedFileCount > 0
                                         ? "当前没有命中结果"
                                         : "当前阶段先完成扫描骨架")
                                font.pixelSize: 12
                                color: window.textSecondary
                            }

                            Label {
                                text: "可全文检索文件：" + smartIndexManager.extractedTextFileCount
                                font.pixelSize: 12
                                color: window.textSecondary
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Label {
                                text: smartIndexManager.scanning
                                      ? ("扫描进行中 · 目录 " + smartIndexManager.scanProgressValue + "/"
                                         + smartIndexManager.scanProgressMaximum)
                                      : "内容检索将在后续阶段补全"
                                font.pixelSize: 12
                                color: smartIndexManager.scanning ? "#177D62" : window.textSecondary
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                    border.color: "#E6EAF1"
                    implicitHeight: semanticResultColumn.implicitHeight + 32

                    ColumnLayout {
                        id: semanticResultColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        Label {
                            text: "检索结果"
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: window.textPrimary
                        }

                        Repeater {
                            model: smartIndexManager.semanticResults

                            delegate: Rectangle {
                                required property var modelData

                                Layout.fillWidth: true
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
                                implicitHeight: resultInfo.implicitHeight + 24

                                ColumnLayout {
                                    id: resultInfo
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 10

                                        Label {
                                            Layout.fillWidth: true
                                            text: modelData.name
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            color: window.textPrimary
                                            elide: Text.ElideMiddle
                                        }

                                        Rectangle {
                                            radius: 8
                                            color: "#EAF7F2"
                                            border.color: "#D4EBDD"
                                            width: scoreLabel.implicitWidth + 16
                                            height: 24

                                            Label {
                                                id: scoreLabel
                                                anchors.centerIn: parent
                                                text: modelData.score > 0 ? ("匹配度 " + modelData.score) : modelData.kind
                                                font.pixelSize: 11
                                                color: "#177D62"
                                            }
                                        }
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.preview
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        font.pixelSize: 12
                                        color: window.textSecondary
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.directoryPath
                                        elide: Text.ElideMiddle
                                        font.pixelSize: 11
                                        color: window.textTertiary
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 12

                                        Label {
                                            text: modelData.kind + " · " + modelData.sizeText
                                            font.pixelSize: 11
                                            color: window.textSecondary
                                        }

                                        Label {
                                            text: modelData.extractedCharCount > 0
                                                  ? ("已抽取文本 " + modelData.extractedCharCount + " 字")
                                                  : "未抽取正文"
                                            font.pixelSize: 11
                                            color: window.textSecondary
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Button {
                                            text: "打开"
                                            onClicked: fileBrowser.openPath(modelData.path)
                                        }

                                        Button {
                                            text: "复制路径"
                                            onClicked: fileBrowser.copyPathToClipboard(modelData.path)
                                        }

                                        Button {
                                            text: "关系"
                                            onClicked: {
                                                smartIndexManager.refreshRelationGraph(modelData.directoryPath)
                                                window.smartSidebarSelection = "relationGraph"
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Label {
                            visible: smartIndexManager.semanticResults.length === 0
                            text: smartIndexManager.indexedFileCount > 0
                                  ? "没有命中结果，换一个关键词或先扩大索引范围。"
                                  : "先运行索引，语义搜索才会有数据。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: width > 960 ? 3 : (width > 660 ? 2 : 1)
                    rowSpacing: 14
                    columnSpacing: 14

                    Repeater {
                        model: window.semanticFeatureCards()

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 142
                            radius: 18
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#E6EAF1"

                            Column {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 10

                                Label {
                                    text: modelData.title
                                    font.pixelSize: 15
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
            }
        }
    }

    Component {
        id: smartRelationGraphPage

        Item {
            implicitHeight: relationLayout.implicitHeight

            ColumnLayout {
                id: relationLayout
                width: parent.width
                spacing: 18

                Rectangle {
                    id: graphCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 380
                    radius: 22
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                    border.color: "#E6EAF1"
                    clip: true

                    Canvas {
                        id: relationCanvas
                        anchors.fill: parent
                        anchors.margins: 18

                        onPaint: {
                            const ctx = getContext("2d")
                            const nodes = smartIndexManager.graphNodes
                            const links = smartIndexManager.graphLinks
                            ctx.clearRect(0, 0, width, height)
                            ctx.lineWidth = 1.5
                            ctx.strokeStyle = "rgba(111, 140, 198, 0.32)"

                            for (let index = 0; index < links.length; ++index) {
                                const link = links[index]
                                const fromNode = nodes[link[0]]
                                const toNode = nodes[link[1]]
                                const fromX = fromNode.x * width
                                const fromY = fromNode.y * height
                                const toX = toNode.x * width
                                const toY = toNode.y * height
                                ctx.beginPath()
                                ctx.moveTo(fromX, fromY)
                                ctx.lineTo(toX, toY)
                                ctx.stroke()
                            }
                        }

                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        Connections {
                            target: smartIndexManager

                            function onGraphChanged() {
                                relationCanvas.requestPaint()
                            }
                        }
                    }

                    Repeater {
                        model: smartIndexManager.graphNodes

                        delegate: Rectangle {
                            required property var modelData

                            width: modelData.size
                            height: modelData.size
                            radius: width / 2
                            color: modelData.color
                            border.color: modelData.border
                            border.width: 1
                            x: 18 + modelData.x * (graphCard.width - 36 - width)
                            y: 18 + modelData.y * (graphCard.height - 36 - height)

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 16
                                spacing: 2

                                Label {
                                    width: parent.width
                                    text: modelData.title
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    font.pixelSize: modelData.size > 80 ? 15 : 12
                                    font.weight: Font.DemiBold
                                    color: "#26303A"
                                }

                                Label {
                                    width: parent.width
                                    text: modelData.subtitle
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.Wrap
                                    font.pixelSize: 10
                                    color: "#6D7480"
                                }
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
                            radius: 18
                            color: Qt.rgba(1.0, 1.0, 1.0, 0.86)
                            border.color: "#E6EAF1"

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
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
                    implicitHeight: relatedItemColumn.implicitHeight + 32

                    ColumnLayout {
                        id: relatedItemColumn
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true

                            Label {
                                text: "最近关联材料"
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
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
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
                            text: "当前关系图还没有关联材料，先索引这个目录或切换到有数据的目录。"
                            font.pixelSize: 12
                            color: window.textSecondary
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 20
                    color: Qt.rgba(1.0, 1.0, 1.0, 0.84)
                    border.color: "#E6EAF1"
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
                                radius: 14
                                color: "#F7F9FC"
                                border.color: "#E6EAF1"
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

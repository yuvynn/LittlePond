pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS-inspired Quick Launch overlay for LittlePond:
// - Empty search: Serif search bar + 3 Top-Search cards (default: Install apps, Uninstall apps, top app; dynamically reordered by usage)
// - Commands: `install: <query>` (Winget search & install) and `uninstall: <query>` (Winget list & uninstall with 1-step confirmation)
// - Normal search: installed Windows apps only (keeps default height 226px even for 1 result, grows up to max 7 results)
PopupWindow {
    id: qlWin

    required property PondStyle style
    required property Theme theme
    required property rect area
    required property var barWindow
    property var barController: null

    property bool opened: false
    property string queryText: ""
    property int topSelectedIndex: 0
    property int selectedResultIdx: 0
    property int confirmUninstallIdx: -1

    property var wingetSearchResults: []
    property bool wingetSearching: false
    property string lastWingetQuery: ""
    property string pendingWingetQuery: ""

    property var wingetInstalledCache: []
    property bool wingetListing: false
    property bool wingetListLoaded: false

    property var extraAppsCache: []
    property bool extraAppsLoaded: false
    property bool extraAppsLoading: false

    DataFolder {
        id: qlDataFolder
    }

    readonly property int maxVisibleResults: 7
    readonly property real panelWidth: Math.min(560, Math.max(360, area.width - 48))
    readonly property real searchBarHeight: 60
    readonly property real defaultHeight: 226 // 60 search + 1 divider + 14 pad + 135 cards + 16 pad
    readonly property real rowHeight: 44
    readonly property real rowSpacing: 4

    readonly property string trimmedQuery: queryText.trim()
    readonly property bool isSearching: trimmedQuery.length > 0
    readonly property string lowerQuery: trimmedQuery.toLowerCase()

    readonly property string activeMode: {
        if (lowerQuery.indexOf("install:") === 0)
            return "install"
        if (lowerQuery.indexOf("uninstall:") === 0)
            return "uninstall"
        return "apps"
    }

    readonly property string subQuery: {
        if (activeMode === "install")
            return trimmedQuery.slice(8).trim()
        if (activeMode === "uninstall")
            return trimmedQuery.slice(10).trim()
        return trimmedQuery
    }

    readonly property string scriptPath: FileStore.resolve("widgets/Controls/winget_ql.ps1") || ""

    // Resolve the 3 Top-Search cards dynamically:
    //   1. Items with recorded usage (apps + Install/Uninstall commands) sorted by frequency then recency
    //   2. Default fallback order: Install apps -> Uninstall apps -> Minimap pinned apps -> installed apps
    readonly property var topThreeApps: {
        const lib = appLibrary.apps || []
        const rev = appLibrary.iconRevision
        const chosen = []
        const seen = ({})

        function findLibApp(idOrName) {
            if (!idOrName)
                return null
            const low = String(idOrName).toLowerCase()
            for (let i = 0; i < lib.length; i++) {
                const a = lib[i]
                if (!a) continue
                if ((a.id && a.id.toLowerCase() === low) || (a.name && a.name.toLowerCase() === low))
                    return a
            }
            return null
        }

        function pushCommand(cmdId) {
            if (chosen.length >= 3 || seen[cmdId])
                return
            seen[cmdId] = true
            if (cmdId === "cmd:install") {
                chosen.push({
                    kind: "command",
                    id: "cmd:install",
                    name: "Install apps",
                    commandPrefix: "install: ",
                    icon: Qt.resolvedUrl("../Shared/assets/quicklaunch/install.svg").toString(),
                    isSvgIcon: true
                })
            } else if (cmdId === "cmd:uninstall") {
                chosen.push({
                    kind: "command",
                    id: "cmd:uninstall",
                    name: "Uninstall apps",
                    commandPrefix: "uninstall: ",
                    icon: Qt.resolvedUrl("../Shared/assets/quicklaunch/uninstall.svg").toString(),
                    isSvgIcon: true
                })
            }
        }

        function pushApp(id, name, iconUrl) {
            if (chosen.length >= 3 || !id)
                return
            const key = String(id).toLowerCase()
            if (seen[key])
                return
            seen[key] = true
            chosen.push({
                kind: "app",
                id: String(id),
                name: String(name || id),
                commandPrefix: "",
                icon: iconUrl ? String(iconUrl).replace(/\/\d+$/, "/" + rev) : "",
                isSvgIcon: false
            })
        }

        // 1. Most frequently / recently used items (both commands & apps)
        const usage = (barController && "quickLaunchUsage" in barController)
            ? (barController.quickLaunchUsage || ({}))
            : ({})
        const usageList = []
        for (const k in usage) {
            const u = usage[k]
            if (u && typeof u === "object" && Number(u.count || 0) > 0 && (u.id || u.name))
                usageList.push(u)
        }
        usageList.sort((a, b) => {
            const dc = Number(b.count || 0) - Number(a.count || 0)
            if (dc !== 0) return dc
            return Number(b.lastUsed || 0) - Number(a.lastUsed || 0)
        })
        for (let i = 0; i < usageList.length && chosen.length < 3; i++) {
            const u = usageList[i]
            const uid = String(u.id || "").toLowerCase()
            if (uid === "cmd:install" || uid === "cmd:uninstall") {
                pushCommand(uid)
            } else {
                const match = findLibApp(u.id) || findLibApp(u.name)
                if (match)
                    pushApp(match.id, match.name, match.icon)
            }
        }

        // 2. Default commands (Install apps, Uninstall apps) for first-time / remaining slots
        pushCommand("cmd:install")
        pushCommand("cmd:uninstall")

        // 3. Fallback to Minimap Pinned Apps
        const miniPinned = (barController && "pinnedApps" in barController)
            ? (barController.pinnedApps || [])
            : []
        for (let i = 0; i < miniPinned.length && chosen.length < 3; i++) {
            const mp = miniPinned[i]
            if (!mp || !mp.id) continue
            const match = findLibApp(mp.id) || findLibApp(mp.name)
            if (match)
                pushApp(match.id, match.name, match.icon)
        }

        // 4. Fallback to first installed Windows apps
        for (let i = 0; i < lib.length && chosen.length < 3; i++) {
            const a = lib[i]
            if (a && a.id)
                pushApp(a.id, a.name, a.icon)
        }

        return chosen
    }

    // Lookup app icon from LaunchpadApps for Winget uninstall entries
    function iconForInstalledName(name: string): string {
        if (!name) return ""
        const low = name.trim().toLowerCase()
        const lib = appLibrary.apps || []
        const rev = appLibrary.iconRevision
        for (let i = 0; i < lib.length; i++) {
            const a = lib[i]
            if (!a || !a.name) continue
            const aLow = a.name.toLowerCase()
            if (aLow === low || (aLow.length >= 4 && low.indexOf(aLow) === 0))
                return a.icon ? String(a.icon).replace(/\/\d+$/, "/" + rev) : ""
        }
        return ""
    }

    // Unified search results list (strictly max 7 items)
    readonly property var matchedResults: {
        if (!isSearching)
            return []

        // Mode: install: <winget query>
        if (activeMode === "install") {
            const list = wingetSearchResults || []
            const out = []
            for (let i = 0; i < list.length && out.length < maxVisibleResults; i++) {
                const w = list[i]
                if (!w || !w.id) continue
                out.push({
                    kind: "installPkg",
                    id: String(w.id),
                    name: String(w.name || w.id),
                    subtitle: w.version ? `${w.id} \u00B7 ${w.version}` : String(w.id),
                    badge: "Install",
                    icon: Qt.resolvedUrl("../Shared/assets/quicklaunch/install.svg").toString(),
                    isSvgIcon: true
                })
            }
            return out
        }

        // Mode: uninstall: <installed winget apps>
        if (activeMode === "uninstall") {
            const q = subQuery.toLowerCase()
            const list = wingetInstalledCache || []
            const scored = []
            for (let i = 0; i < list.length; i++) {
                const w = list[i]
                if (!w || !w.id) continue
                const name = String(w.name || w.id)
                const low = name.toLowerCase()
                const idLow = String(w.id).toLowerCase()
                let idx = q.length === 0 ? 0 : low.indexOf(q)
                if (idx < 0 && q.length > 0)
                    idx = idLow.indexOf(q)
                if (idx < 0)
                    continue
                const rank = q.length === 0 ? 0 : (low.indexOf(q) === 0 ? 0 : 1)
                const appIc = iconForInstalledName(name)
                scored.push({
                    kind: "uninstallPkg",
                    id: String(w.id),
                    name: name,
                    subtitle: w.version ? `${w.id} \u00B7 ${w.version}` : String(w.id),
                    badge: "Uninstall",
                    icon: appIc !== "" ? appIc : Qt.resolvedUrl("../Shared/assets/quicklaunch/uninstall.svg").toString(),
                    isSvgIcon: appIc === "",
                    rank: rank,
                    pos: idx
                })
            }
            if (q.length > 0) {
                scored.sort((a, b) => (a.rank - b.rank) || (a.pos - b.pos) || a.name.localeCompare(b.name))
            }
            return scored.slice(0, maxVisibleResults)
        }

        // Mode: normal installed Windows apps + matching install/uninstall commands
        const q = lowerQuery
        const lib = appLibrary.apps || []
        const rev = appLibrary.iconRevision
        const usage = (barController && "quickLaunchUsage" in barController)
            ? (barController.quickLaunchUsage || ({}))
            : ({})
        const scored = []

        if ("install apps".indexOf(q) === 0 || "install:".indexOf(q) === 0) {
            scored.push({
                kind: "command",
                id: "cmd:install",
                name: "Install apps",
                subtitle: "install: <app name>",
                commandPrefix: "install: ",
                badge: "Command",
                icon: Qt.resolvedUrl("../Shared/assets/quicklaunch/install.svg").toString(),
                isSvgIcon: true,
                rank: 0,
                pos: 0,
                useCount: 0
            })
        }
        if ("uninstall apps".indexOf(q) === 0 || "uninstall:".indexOf(q) === 0) {
            scored.push({
                kind: "command",
                id: "cmd:uninstall",
                name: "Uninstall apps",
                subtitle: "uninstall: <app name>",
                commandPrefix: "uninstall: ",
                badge: "Command",
                icon: Qt.resolvedUrl("../Shared/assets/quicklaunch/uninstall.svg").toString(),
                isSvgIcon: true,
                rank: 0,
                pos: 0,
                useCount: 0
            })
        }

        // Combine LaunchpadApps + Desktop/App-Paths extraApps (deduped by name and target path)
        const seenApps = ({})
        const seenTargets = ({})
        const allApps = []

        for (let i = 0; i < lib.length; i++) {
            const a = lib[i]
            if (!a || !a.id)
                continue
            const nm = String(a.name || "").trim()
            if (nm === "")
                continue
            seenApps[nm.toLowerCase()] = true
            if (a.target)
                seenTargets[String(a.target).trim().toLowerCase()] = true
            allApps.push({
                kind: "app",
                id: String(a.id),
                launchPath: "",
                name: nm,
                icon: a.icon ? String(a.icon).replace(/\/\d+$/, "/" + rev) : ""
            })
        }

        const extras = extraAppsCache || []
        for (let i = 0; i < extras.length; i++) {
            const ex = extras[i]
            if (!ex || !ex.name || !ex.launch)
                continue
            const nm = String(ex.name).trim()
            const nLow = nm.toLowerCase()
            const tLow = ex.target ? String(ex.target).trim().toLowerCase() : ""
            if (seenApps[nLow] || (tLow !== "" && seenTargets[tLow]))
                continue
            seenApps[nLow] = true
            if (tLow !== "")
                seenTargets[tLow] = true
            allApps.push({
                kind: "extraApp",
                id: "extra:" + String(ex.launch),
                launchPath: String(ex.launch),
                name: nm,
                icon: ex.icon ? String(ex.icon) : ""
            })
        }

        for (let i = 0; i < allApps.length; i++) {
            const a = allApps[i]
            const name = a.name
            const low = name.toLowerCase()
            const idx = low.indexOf(q)
            if (idx < 0)
                continue

            let rank = 3
            if (low.indexOf(q) === 0)
                rank = 0
            else if (idx > 0 && /[\s\-_.]/.test(low.charAt(idx - 1)))
                rank = 1
            else
                rank = 2

            const uKey = String(a.id).toLowerCase()
            const useCount = (usage[uKey] && Number(usage[uKey].count || 0)) ? Number(usage[uKey].count) : 0

            scored.push({
                kind: a.kind,
                id: a.id,
                launchPath: a.launchPath,
                name: name,
                subtitle: "",
                commandPrefix: "",
                badge: "App",
                icon: a.icon,
                isSvgIcon: a.icon === "",
                rank: rank,
                pos: idx,
                useCount: useCount
            })
        }

        scored.sort((a, b) => {
            if (a.rank !== b.rank) return a.rank - b.rank
            if (a.useCount !== b.useCount) return b.useCount - a.useCount
            if (a.pos !== b.pos) return a.pos - b.pos
            return a.name.localeCompare(b.name)
        })

        return scored.slice(0, maxVisibleResults)
    }

    readonly property int visibleResultCount: matchedResults.length

    readonly property string prediction: {
        if (activeMode !== "apps")
            return ""
        const raw = trimmedQuery
        if (raw.length === 0 || matchedResults.length === 0)
            return ""
        const firstName = String(matchedResults[0].name || "")
        if (firstName.toLowerCase().indexOf(raw.toLowerCase()) === 0)
            return raw + firstName.slice(raw.length)
        return ""
    }

    onVisibleResultCountChanged: {
        if (selectedResultIdx >= visibleResultCount)
            selectedResultIdx = Math.max(0, visibleResultCount - 1)
    }

    onSelectedResultIdxChanged: confirmUninstallIdx = -1

    onActiveModeChanged: {
        confirmUninstallIdx = -1
        if (activeMode === "uninstall" && !wingetListLoaded && !wingetListing) {
            wingetListing = true
            wingetListProc.command = [
                "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
                "-File", qlWin.scriptPath, "-Action", "list"
            ]
            wingetListProc.run()
        }
        if (activeMode !== "install") {
            wingetDebounce.stop()
            wingetSearching = false
            wingetSearchResults = []
            lastWingetQuery = ""
        }
    }

    onSubQueryChanged: {
        confirmUninstallIdx = -1
        if (activeMode === "install") {
            if (subQuery.length < 2) {
                wingetDebounce.stop()
                wingetSearching = false
                wingetSearchResults = []
                lastWingetQuery = ""
            } else if (subQuery !== lastWingetQuery) {
                wingetSearching = true
                wingetDebounce.restart()
            }
        }
    }

    readonly property real targetPanelHeight: {
        if (!isSearching)
            return defaultHeight
        const n = visibleResultCount
        if (n <= 0)
            return defaultHeight
        const listH = searchBarHeight + 1 + 10 + n * rowHeight + Math.max(0, n - 1) * rowSpacing + 14
        return Math.max(defaultHeight, listH)
    }

    function activateCommand(prefix: string) {
        searchInput.text = prefix
        searchInput.cursorPosition = searchInput.text.length
        searchInput.forceActiveFocus()
    }

    function executeEntry(entry: var, rowIdx: int) {
        if (!entry)
            return
        if (entry.kind === "command") {
            activateCommand(entry.commandPrefix)
            return
        }
        if (entry.kind === "app") {
            if (barController && "recordQuickLaunchUsage" in barController)
                barController.recordQuickLaunchUsage(entry.id, entry.name)
            closeLauncher()
            appLibrary.launch(entry.id)
            return
        }
        if (entry.kind === "extraApp") {
            if (barController && "recordQuickLaunchUsage" in barController)
                barController.recordQuickLaunchUsage(entry.id, entry.name)
            const lp = String(entry.launchPath || "")
            closeLauncher()
            if (lp !== "") {
                const safeLp = lp.replace(/'/g, "''")
                launchExtraProc.command = [
                    "powershell.exe", "-NoProfile", "-WindowStyle", "Hidden",
                    "-Command", `Start-Process -FilePath '${safeLp}'`
                ]
                launchExtraProc.start()
            }
            return
        }
        if (entry.kind === "installPkg") {
            if (barController && "recordQuickLaunchUsage" in barController)
                barController.recordQuickLaunchUsage("cmd:install", "Install apps")
            const pkgId = entry.id
            const pkgName = entry.name || pkgId
            const jobId = "winget-install:" + pkgId
            activeWingetJobId = jobId
            if (barController && "startInstallJob" in barController)
                barController.startInstallJob(jobId, pkgName, entry.icon || "", false)
            closeLauncher()
            wingetExecProc.command = [
                "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
                "-File", qlWin.scriptPath, "-Action", "install", "-Id", pkgId
            ]
            wingetExecProc.run()
            return
        }
        if (entry.kind === "uninstallPkg") {
            if (confirmUninstallIdx !== rowIdx) {
                confirmUninstallIdx = rowIdx
                return
            }
            if (barController && "recordQuickLaunchUsage" in barController)
                barController.recordQuickLaunchUsage("cmd:uninstall", "Uninstall apps")
            const pkgId = entry.id
            const pkgName = entry.name || pkgId
            const jobId = "winget-uninstall:" + pkgId
            activeWingetJobId = jobId
            if (barController && "startInstallJob" in barController)
                barController.startInstallJob(jobId, pkgName, entry.icon || "", true)
            wingetListLoaded = false
            wingetInstalledCache = []
            closeLauncher()
            wingetExecProc.command = [
                "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
                "-File", qlWin.scriptPath, "-Action", "uninstall", "-Id", pkgId
            ]
            wingetExecProc.run()
        }
    }

    function launchTopCard(idx: int) {
        if (idx >= 0 && idx < topThreeApps.length)
            executeEntry(topThreeApps[idx], -1)
    }

    function executeVisibleResult(idx: int) {
        if (idx >= 0 && idx < matchedResults.length)
            executeEntry(matchedResults[idx], idx)
    }

    function openLauncher() {
        closeCleanup.stop()
        wingetDebounce.stop()
        queryText = ""
        searchInput.text = ""
        topSelectedIndex = 0
        selectedResultIdx = 0
        confirmUninstallIdx = -1
        wingetSearchResults = []
        wingetSearching = false
        lastWingetQuery = ""

        const maxPanelH = Math.round(searchBarHeight + 1 + 10 + maxVisibleResults * rowHeight + (maxVisibleResults - 1) * rowSpacing + 14)
        const shadowPad = 32
        width = Math.round(panelWidth + shadowPad * 2)
        height = Math.round(maxPanelH + shadowPad * 2)
        x = Math.round(area.x + (area.width - width) / 2)
        y = Math.round(area.y + Math.max(36, (area.height - maxPanelH) * 0.34) - shadowPad)

        visible = true
        opened = true
        ensureExtraAppsLoaded()
        appLibrary.takeFocus(qlWin)
        Qt.callLater(() => {
            searchInput.forceActiveFocus()
            qlWin.update()
        })
    }

    function closeLauncher() {
        if (!opened && !visible)
            return
        wingetDebounce.stop()
        confirmUninstallIdx = -1
        opened = false
        closeCleanup.restart()
    }

    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"

    onActiveChanged: {
        if (!active && opened)
            closeLauncher()
    }

    Component.onDestruction: hide()

    Timer {
        id: closeCleanup
        interval: 160
        onTriggered: {
            if (!qlWin.opened) {
                qlWin.visible = false
                qlWin.queryText = ""
                searchInput.text = ""
                qlWin.confirmUninstallIdx = -1
            }
        }
    }

    function _parseWingetItems(rawOutput: string): var {
        if (!rawOutput || rawOutput.trim().length === 0)
            return []
        try {
            const parsed = JSON.parse(rawOutput.trim())
            if (Array.isArray(parsed))
                return parsed
            if (parsed && Array.isArray(parsed.items))
                return parsed.items
            if (parsed && parsed.items && typeof parsed.items === "object" && parsed.items.id)
                return [parsed.items]
            if (parsed && parsed.id)
                return [parsed]
        } catch (e) {
            console.warn("QuickLaunch winget JSON parse error:", e)
        }
        return []
    }

    function _runWingetSearchNow(q: string) {
        if (!q || q.length < 2 || scriptPath === "")
            return
        if (wingetSearchProc.running) {
            pendingWingetQuery = q
            return
        }
        pendingWingetQuery = ""
        lastWingetQuery = q
        wingetSearching = true
        wingetSearchProc.command = [
            "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-File", qlWin.scriptPath, "-Action", "search", "-Query", q
        ]
        wingetSearchProc.run()
    }

    Timer {
        id: wingetDebounce
        interval: 320
        onTriggered: {
            if (qlWin.activeMode !== "install")
                return
            qlWin._runWingetSearchNow(qlWin.subQuery)
        }
    }

    Process {
        id: wingetSearchProc
        format: "text"
        encoding: "utf-8"
        onFailed: err => {
            console.warn("QuickLaunch winget search failed:", err)
            qlWin.wingetSearching = false
            if (qlWin.pendingWingetQuery !== "" && qlWin.activeMode === "install") {
                const nextQ = qlWin.pendingWingetQuery
                qlWin.pendingWingetQuery = ""
                qlWin._runWingetSearchNow(nextQ)
            }
        }
        onFinished: {
            const items = qlWin._parseWingetItems(String(wingetSearchProc.output || ""))
            if (qlWin.activeMode === "install")
                qlWin.wingetSearchResults = items
            if (qlWin.pendingWingetQuery !== "" && qlWin.activeMode === "install" && qlWin.pendingWingetQuery !== qlWin.lastWingetQuery) {
                const nextQ = qlWin.pendingWingetQuery
                qlWin.pendingWingetQuery = ""
                qlWin._runWingetSearchNow(nextQ)
            } else {
                qlWin.wingetSearching = false
            }
        }
    }

    Process {
        id: wingetListProc
        format: "text"
        encoding: "utf-8"
        onFailed: err => {
            console.warn("QuickLaunch winget list failed:", err)
            qlWin.wingetListing = false
        }
        onFinished: {
            qlWin.wingetListing = false
            qlWin.wingetListLoaded = true
            qlWin.wingetInstalledCache = qlWin._parseWingetItems(String(wingetListProc.output || ""))
        }
    }

    function ensureExtraAppsLoaded() {
        if (extraAppsLoaded || extraAppsLoading || scriptPath === "")
            return
        extraAppsLoading = true
        const scopes = (barController && "quickLaunchScopes" in barController)
            ? (barController.quickLaunchScopes || [])
            : []
        const scopesPath = qlDataFolder.file("ql_scopes.json")
        FileStore.write(scopesPath, JSON.stringify(scopes))
        extraAppsProc.command = [
            "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
            "-File", qlWin.scriptPath, "-Action", "extraApps",
            "-IconDir", qlDataFolder.file("ql_icons"),
            "-ScopesFile", scopesPath
        ]
        extraAppsProc.run()
    }

    Connections {
        target: qlWin.barController
        ignoreUnknownSignals: true
        function onQuickLaunchScopesChanged() {
            qlWin.extraAppsLoaded = false
            qlWin.ensureExtraAppsLoaded()
        }
    }

    Component.onCompleted: ensureExtraAppsLoaded()

    property string activeWingetJobId: ""

    Process {
        id: wingetExecProc
        onFinished: {
            if (qlWin.activeWingetJobId !== "" && qlWin.barController && "finishInstallJob" in qlWin.barController)
                qlWin.barController.finishInstallJob(qlWin.activeWingetJobId, true)
            qlWin.activeWingetJobId = ""
        }
        onFailed: {
            if (qlWin.activeWingetJobId !== "" && qlWin.barController && "finishInstallJob" in qlWin.barController)
                qlWin.barController.finishInstallJob(qlWin.activeWingetJobId, false)
            qlWin.activeWingetJobId = ""
        }
    }

    Process {
        id: launchExtraProc
    }

    Process {
        id: extraAppsProc
        format: "text"
        encoding: "utf-8"
        onFailed: qlWin.extraAppsLoading = false
        onFinished: {
            qlWin.extraAppsLoading = false
            qlWin.extraAppsLoaded = true
            qlWin.extraAppsCache = qlWin._parseWingetItems(String(extraAppsProc.output || ""))
        }
    }

    LaunchpadApps {
        id: appLibrary
    }

    // Subtle backdrop blur matching exact animated panel geometry
    Rectangle {
        id: panelBlurTarget
        x: panelWrap.x
        y: panelWrap.y
        width: panelWrap.width
        height: panelWrap.height
        radius: panelWrap.panelRadius
        color: "transparent"
        visible: qlWin.style.translucent && qlWin.visible && panelWrap.opacity > 0.001
        opacity: panelWrap.opacity
    }

    Backdrop {
        bar: qlWin.barWindow
        item: panelBlurTarget
    }

    // Main floating Quick Launch panel
    Item {
        id: panelWrap

        readonly property real panelRadius: 20

        x: 32
        y: 32
        width: qlWin.panelWidth
        height: qlWin.targetPanelHeight
        opacity: qlWin.opened ? 1 : 0
        scale: qlWin.opened ? 1.0 : 0.96
        transformOrigin: Item.Top

        Behavior on height {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        PondShadow {
            anchors.fill: parent
            cornerRadius: panelWrap.panelRadius
            shadows: qlWin.style.frontShadows
        }

        PondPanelSurface {
            anchors.fill: parent
            style: qlWin.style
            modalMode: false
            borderRadius: panelWrap.panelRadius
        }

        // Clipped interior
        Item {
            anchors.fill: parent
            clip: true

            // === SEARCH INPUT HEADER ===
            Item {
                id: searchHeader
                x: 0
                y: 0
                width: parent.width
                height: qlWin.searchBarHeight

                // Autocomplete ghost prediction behind typed text
                Text {
                    visible: qlWin.isSearching && qlWin.prediction.length > searchInput.text.length
                    x: searchInput.x
                    anchors.verticalCenter: parent.verticalCenter
                    width: searchInput.width
                    elide: Text.ElideRight
                    text: qlWin.prediction
                    color: qlWin.style.text
                    opacity: 0.24
                    font.family: qlWin.style.titleFontFamily
                    font.pixelSize: 22
                    font.letterSpacing: -0.2
                }

                // Editorial Serif placeholder ("Start typing to search")
                Text {
                    visible: searchInput.text.length === 0
                    x: searchInput.x
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Start typing to search"
                    color: qlWin.style.text
                    opacity: 0.36
                    font.family: qlWin.style.titleFontFamily
                    font.pixelSize: 22
                    font.letterSpacing: -0.2
                }

                TextInput {
                    id: searchInput
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 66
                    color: qlWin.style.text
                    selectionColor: Qt.alpha(qlWin.style.accent, 0.38)
                    selectedTextColor: qlWin.style.text
                    font.family: qlWin.style.titleFontFamily
                    font.pixelSize: 22
                    font.letterSpacing: -0.2
                    clip: true
                    selectByMouse: true

                    onTextChanged: {
                        qlWin.queryText = text
                        qlWin.selectedResultIdx = 0
                    }

                    Keys.onEscapePressed: event => {
                        if (qlWin.confirmUninstallIdx >= 0) {
                            qlWin.confirmUninstallIdx = -1
                        } else if (qlWin.isSearching) {
                            searchInput.text = ""
                        } else {
                            qlWin.closeLauncher()
                        }
                        event.accepted = true
                    }

                    Keys.onTabPressed: event => {
                        const shift = !!(event.modifiers & Qt.ShiftModifier)
                        if (!qlWin.isSearching) {
                            const n = Math.max(1, qlWin.topThreeApps.length)
                            qlWin.topSelectedIndex = shift
                                ? ((qlWin.topSelectedIndex - 1 + n) % n)
                                : ((qlWin.topSelectedIndex + 1) % n)
                        } else if (!shift && qlWin.prediction.length > searchInput.text.length) {
                            searchInput.text = qlWin.prediction
                            searchInput.cursorPosition = searchInput.text.length
                        } else if (qlWin.visibleResultCount > 0) {
                            const n = qlWin.visibleResultCount
                            qlWin.selectedResultIdx = shift
                                ? ((qlWin.selectedResultIdx - 1 + n) % n)
                                : ((qlWin.selectedResultIdx + 1) % n)
                        }
                        event.accepted = true
                    }

                    Keys.onBacktabPressed: event => {
                        if (!qlWin.isSearching) {
                            const n = Math.max(1, qlWin.topThreeApps.length)
                            qlWin.topSelectedIndex = (qlWin.topSelectedIndex - 1 + n) % n
                        } else if (qlWin.visibleResultCount > 0) {
                            const n = qlWin.visibleResultCount
                            qlWin.selectedResultIdx = (qlWin.selectedResultIdx - 1 + n) % n
                        }
                        event.accepted = true
                    }

                    Keys.onLeftPressed: event => {
                        if (!qlWin.isSearching && qlWin.topThreeApps.length > 0) {
                            const n = qlWin.topThreeApps.length
                            qlWin.topSelectedIndex = (qlWin.topSelectedIndex - 1 + n) % n
                            event.accepted = true
                        }
                    }

                    Keys.onRightPressed: event => {
                        if (!qlWin.isSearching && qlWin.topThreeApps.length > 0) {
                            const n = qlWin.topThreeApps.length
                            qlWin.topSelectedIndex = (qlWin.topSelectedIndex + 1) % n
                            event.accepted = true
                        }
                    }

                    Keys.onDownPressed: event => {
                        if (qlWin.isSearching && qlWin.visibleResultCount > 0) {
                            qlWin.selectedResultIdx = (qlWin.selectedResultIdx + 1) % qlWin.visibleResultCount
                            event.accepted = true
                        }
                    }

                    Keys.onUpPressed: event => {
                        if (qlWin.isSearching && qlWin.visibleResultCount > 0) {
                            qlWin.selectedResultIdx = (qlWin.selectedResultIdx - 1 + qlWin.visibleResultCount) % qlWin.visibleResultCount
                            event.accepted = true
                        }
                    }

                    Keys.onReturnPressed: event => {
                        if (!qlWin.isSearching)
                            qlWin.launchTopCard(qlWin.topSelectedIndex)
                        else
                            qlWin.executeVisibleResult(qlWin.selectedResultIdx)
                        event.accepted = true
                    }

                    Keys.onEnterPressed: event => {
                        if (!qlWin.isSearching)
                            qlWin.launchTopCard(qlWin.topSelectedIndex)
                        else
                            qlWin.executeVisibleResult(qlWin.selectedResultIdx)
                        event.accepted = true
                    }
                }

                // Right search magnifying glass (click clears non-empty text)
                Item {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28

                    PondIcon {
                        anchors.centerIn: parent
                        style: qlWin.style
                        size: 20
                        source: Qt.resolvedUrl("../Shared/assets/search.svg")
                        tintColor: qlWin.style.text
                        forceTint: true
                        opacity: searchIconMouse.containsMouse ? 0.80 : 0.45
                    }

                    MouseArea {
                        id: searchIconMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: qlWin.isSearching ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (qlWin.isSearching) {
                                searchInput.text = ""
                                searchInput.forceActiveFocus()
                            }
                        }
                    }
                }
            }

            // Hairline divider separating search bar from cards/results
            Rectangle {
                x: 18
                y: qlWin.searchBarHeight
                width: parent.width - 36
                height: 1
                color: qlWin.style.outline
            }

            // === EMPTY QUERY STATE: 3 TOP-SEARCH CARDS ===
            Row {
                id: topCardsRow
                visible: !qlWin.isSearching
                x: 16
                y: qlWin.searchBarHeight + 1 + 14
                width: parent.width - 32
                height: 135
                spacing: 12

                readonly property real cardW: Math.floor((width - spacing * 2) / 3)

                Repeater {
                    model: qlWin.topThreeApps

                    delegate: Rectangle {
                        id: topCard
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === qlWin.topSelectedIndex
                        readonly property bool isHovered: topCardMouse.containsMouse

                        width: topCardsRow.cardW
                        height: topCardsRow.height
                        radius: 12
                        color: (isSelected || isHovered)
                            ? (qlWin.style.isLight ? Qt.rgba(0, 0, 0, 0.085) : Qt.rgba(1, 1, 1, 0.115))
                            : (qlWin.style.isLight ? Qt.rgba(0, 0, 0, 0.035) : Qt.rgba(1, 1, 1, 0.045))
                        border.width: 1
                        border.color: (isSelected || isHovered)
                            ? (qlWin.style.isLight ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.14))
                            : (qlWin.style.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.06))
                        antialiasing: true

                        Behavior on color { ColorAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: 110; easing.type: Easing.OutCubic } }

                        // Top-left icon (command SVG or app icon)
                        PondIcon {
                            visible: !!topCard.modelData.isSvgIcon
                            x: 14
                            y: 14
                            style: qlWin.style
                            size: 20
                            source: topCard.modelData.isSvgIcon ? (topCard.modelData.icon || "") : ""
                            tintColor: qlWin.style.text
                            forceTint: true
                            opacity: (topCard.isSelected || topCard.isHovered) ? 0.95 : 0.72
                        }

                        Image {
                            visible: !topCard.modelData.isSvgIcon
                            x: 14
                            y: 14
                            width: 22
                            height: 22
                            source: !topCard.modelData.isSvgIcon ? (topCard.modelData.icon || "") : ""
                            sourceSize: Qt.size(44, 44)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            smooth: true
                        }

                        // Bottom-left Editorial Serif title
                        Text {
                            x: 14
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 12
                            width: parent.width - 28
                            elide: Text.ElideRight
                            text: topCard.modelData.name || ""
                            color: qlWin.style.text
                            opacity: (topCard.isSelected || topCard.isHovered) ? 0.96 : 0.84
                            font.family: qlWin.style.titleFontFamily
                            font.pixelSize: 16
                            font.letterSpacing: -0.15
                        }

                        MouseArea {
                            id: topCardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: qlWin.topSelectedIndex = topCard.index
                            onClicked: qlWin.launchTopCard(topCard.index)
                        }
                    }
                }
            }

            // === ACTIVE SEARCH RESULTS (min height = defaultHeight, max 7 items) ===
            Item {
                id: resultsContainer
                visible: qlWin.isSearching
                x: 10
                y: qlWin.searchBarHeight + 1 + 10
                width: parent.width - 20
                height: Math.max(0, parent.height - y - 10)

                Column {
                    id: resultsCol
                    width: parent.width
                    spacing: qlWin.rowSpacing

                    Repeater {
                        id: resultRep
                        model: qlWin.matchedResults

                        delegate: Rectangle {
                            id: resRow
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: index === qlWin.selectedResultIdx
                            readonly property bool isHovered: rowMouse.containsMouse
                            readonly property bool isConfirmingUninstall: resRow.modelData.kind === "uninstallPkg" && qlWin.confirmUninstallIdx === index

                            width: resultsCol.width
                            height: qlWin.rowHeight
                            radius: 10
                            color: isConfirmingUninstall
                                ? Qt.alpha(qlWin.style.errorText, 0.22)
                                : ((isSelected || isHovered)
                                    ? (qlWin.style.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.095))
                                    : "transparent")
                            border.width: isConfirmingUninstall ? 1 : 0
                            border.color: Qt.alpha(qlWin.style.errorText, 0.65)
                            antialiasing: true

                            Behavior on color { ColorAnimation { duration: 90; easing.type: Easing.OutCubic } }

                            // Left icon (SVG for command/install/fallback, Image for app icon)
                            PondIcon {
                                visible: !!resRow.modelData.isSvgIcon
                                x: 13
                                anchors.verticalCenter: parent.verticalCenter
                                style: qlWin.style
                                size: 19
                                source: resRow.modelData.isSvgIcon ? (resRow.modelData.icon || "") : ""
                                tintColor: resRow.isConfirmingUninstall ? qlWin.style.errorText : qlWin.style.text
                                forceTint: true
                                opacity: 0.85
                            }

                            Image {
                                id: appIconImg
                                visible: !resRow.modelData.isSvgIcon
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 22
                                height: 22
                                source: !resRow.modelData.isSvgIcon ? (resRow.modelData.icon || "") : ""
                                sourceSize: Qt.size(44, 44)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                            }

                            // Primary title + optional package ID/version subtitle
                            Item {
                                id: labelBox
                                anchors.left: parent.left
                                anchors.leftMargin: 46
                                anchors.right: badgeText.left
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                height: parent.height
                                clip: true

                                Text {
                                    id: mainTitle
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, labelBox.width)
                                    elide: Text.ElideRight
                                    text: resRow.modelData.name || ""
                                    color: resRow.isConfirmingUninstall ? qlWin.style.errorText : qlWin.style.text
                                    font.family: qlWin.style.bodyFontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: 14
                                }

                                Text {
                                    anchors.left: mainTitle.right
                                    anchors.leftMargin: 8
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: (resRow.modelData.subtitle || "") !== ""
                                        && (labelBox.width - mainTitle.width - 8) > 48
                                    elide: Text.ElideRight
                                    text: resRow.modelData.subtitle || ""
                                    color: qlWin.style.text
                                    opacity: 0.44
                                    font.family: qlWin.style.bodyFontFamily
                                    font.pixelSize: 12
                                }
                            }

                            // Right badge ("App", "Command", "Install", "Uninstall", or "Confirm uninstall")
                            Text {
                                id: badgeText
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: resRow.isConfirmingUninstall ? "Confirm uninstall" : (resRow.modelData.badge || "App")
                                color: resRow.isConfirmingUninstall ? qlWin.style.errorText : qlWin.style.text
                                opacity: resRow.isConfirmingUninstall ? 0.95 : 0.50
                                font.family: qlWin.style.bodyFontFamily
                                font.weight: resRow.isConfirmingUninstall ? Font.DemiBold : Font.Normal
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: qlWin.selectedResultIdx = resRow.index
                                onClicked: qlWin.executeVisibleResult(resRow.index)
                            }
                        }
                    }
                }

                // Subtle status text when empty or loading Winget
                Text {
                    visible: qlWin.visibleResultCount === 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 44
                    text: {
                        if (qlWin.activeMode === "install") {
                            if (qlWin.subQuery.length < 2)
                                return "Type at least 2 characters to search Winget..."
                            return qlWin.wingetSearching ? "Searching Winget..." : "No Winget packages found"
                        }
                        if (qlWin.activeMode === "uninstall") {
                            return qlWin.wingetListing ? "Loading installed apps..." : "No installed apps matched"
                        }
                        return appLibrary.loading ? "Loading apps..." : "No matching apps"
                    }
                    color: qlWin.style.text
                    opacity: 0.45
                    font.family: qlWin.style.bodyFontFamily
                    font.pixelSize: 13
                }
            }
        }
    }
}

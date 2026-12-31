pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS Minimap component adapted as a YASB 3.0 Taskbar & Virtual Desktop widget.
Item {
    id: minimap

    component Settings: QtObject {
        required property Theme theme

        property bool onlyThisScreen: false
        property bool strictFiltering: true
        property bool grouping: true
        property list<string> ignoreClasses: []
        property list<string> ignoreProcesses: []
        property list<string> ignoreTitles: []
        property int minimumRows: 3
        property bool useLeopardWM: true
        property string leopardCliPath: "leopardwm-cli.exe"
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: minimap.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: minimap.theme
        overrideName: ("activePondTheme" in minimap.bar) ? minimap.bar.activePondTheme : ""
    }

    readonly property bool isPondMinimap: true
    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    readonly property var essEntry: ("essentialConfigMap" in bar && bar.essentialConfigMap && ("Minimap" in bar.essentialConfigMap))
        ? bar.essentialConfigMap.Minimap : null
    readonly property var essCfg: essEntry ? essEntry.config : null
    readonly property bool isEnabledOnBar: essEntry ? !!essEntry.present : true
    readonly property int effectiveMinRows: (essCfg && ("minimumRows" in essCfg))
        ? Math.max(2, Math.min(5, Math.round(Number(essCfg.minimumRows) || 3)))
        : settings.minimumRows
    readonly property bool effectiveGrouping: (essCfg && ("grouping" in essCfg))
        ? !!essCfg.grouping
        : settings.grouping
    readonly property bool showInCompactCfg: (essCfg && ("showInCompact" in essCfg)) ? (essCfg.showInCompact !== false) : true
    readonly property bool beingDragged: ("customDragMovingId" in bar) && bar.customDragMovingId === "ess_Minimap"

    readonly property int controlSize: 40
    readonly property int collapsedControlSize: 32
    readonly property int controlGap: 8
    readonly property int rowGap: 10
    readonly property int controlPitch: controlSize + controlGap
    readonly property int rowPitch: controlSize + rowGap
    readonly property int contentPadding: 10
    readonly property int terminalLoaderVariant: ("terminalLoaderVariant" in bar)
        ? Math.max(1, Math.min(4, Number(bar.terminalLoaderVariant || 1))) : 1

    // Terminal Indicator state tracking per HWND (matching shell/minimap/TerminalIndicator.qml)
    readonly property var terminalProcesses: ({
        "windowsterminal.exe": true,
        "wt.exe": true,
        "wezterm-gui.exe": true,
        "alacritty.exe": true,
        "kitty.exe": true,
        "mintty.exe": true,
        "cmd.exe": true,
        "powershell.exe": true,
        "pwsh.exe": true,
        "conhost.exe": true,
        "warp.exe": true,
        "tabby.exe": true,
        "hyper.exe": true
    })
    property var terminalMetaByHwnd: ({})
    property int terminalStateRevision: 0

    function isTerminalProcess(procName: string): bool {
        if (!procName)
            return false
        return !!terminalProcesses[String(procName).trim().toLowerCase()]
    }

    function computeTerminalState(hwnd: var, titleStr: string, isActive: bool, isFlashing: bool): string {
        const key = String(hwnd)
        const nowMs = Date.now()
        const prev = terminalMetaByHwnd[key]
        const spinnerRe = /[\u280B\u2819\u2839\u2838\u283C\u2834\u2826\u2827\u2807\u280F\u25D0-\u25D3\u28FE\u28FD\u28FB\u28BF\u287F\u28DF\u28EF\u28F7]/
        const titleHasSpinner = spinnerRe.test(titleStr || "")
        let state = prev ? prev.state : "read"
        let lastTitle = prev ? prev.lastTitle : titleStr
        let lastChangeMs = prev ? prev.lastChangeMs : 0

        if (isFlashing) {
            state = "attention"
        } else if (titleHasSpinner) {
            state = "working"
            lastChangeMs = nowMs
        } else if (prev && titleStr !== lastTitle) {
            state = "working"
            lastChangeMs = nowMs
            lastTitle = titleStr
        } else if (state === "working" && (nowMs - lastChangeMs) > 4000) {
            state = isActive ? "read" : "unread"
        } else if (isActive && (state === "unread" || state === "attention")) {
            state = "read"
        }

        terminalMetaByHwnd[key] = {
            state: state,
            lastTitle: titleStr,
            lastChangeMs: lastChangeMs,
            active: isActive
        }
        return state
    }

    Timer {
        id: terminalStateSweepTimer
        interval: 2000
        repeat: true
        running: minimap.visible
        onTriggered: {
            const nowMs = Date.now()
            let changed = false
            for (const key in minimap.terminalMetaByHwnd) {
                const m = minimap.terminalMetaByHwnd[key]
                if (m && m.state === "working" && (nowMs - m.lastChangeMs) > 4000) {
                    m.state = m.active ? "read" : "unread"
                    changed = true
                }
            }
            if (changed)
                minimap.terminalStateRevision++
        }
    }

    readonly property bool isMultiMonitor: (leopardConnected && leopardMonitors.length > 1)
        || Qt.application.screens.length > 1

    property string expandedDisplayDevice: "__auto__"
    property int screenAppsRevision: 0
    property var registeredRows: []
    property var draggingWinData: null
    property string dragSourceDevice: ""
    property int dragSourceWs: 0
    property real dragCardX: 0
    property real dragCardY: 0
    property var hoverDropTarget: null

    function isDisplayExpanded(device: string, idx: int, devicesList: var): bool {
        if (expandedDisplayDevice === "__none__")
            return false
        if (expandedDisplayDevice !== "__auto__" && expandedDisplayDevice !== "") {
            for (let i = 0; i < devicesList.length; i++) {
                if (devicesList[i] === expandedDisplayDevice)
                    return device === expandedDisplayDevice
            }
        }
        return idx === 0
    }

    function toggleDisplayExpanded(device: string, currentlyExpanded: bool) {
        if (currentlyExpanded)
            expandedDisplayDevice = "__none__"
        else
            expandedDisplayDevice = device
    }

    function registerRow(item: var, device: string, wsNum: int, isPlaceholder: bool) {
        registeredRows.push({ item: item, device: device, wsNumber: wsNum, isPlaceholder: isPlaceholder })
    }

    function unregisterRow(item: var) {
        registeredRows = registeredRows.filter(r => r.item !== item)
    }

    function updateDropTarget(cardX: real, cardY: real) {
        let found = null
        for (let i = 0; i < registeredRows.length; i++) {
            const r = registeredRows[i]
            if (!r.item || !r.item.visible)
                continue
            const pt = r.item.mapFromItem(card, cardX, cardY)
            if (pt.x >= 0 && pt.x <= r.item.width
                && pt.y >= -minimap.rowGap / 2 && pt.y <= r.item.height + minimap.rowGap / 2) {
                found = { device: r.device, wsNumber: r.wsNumber, isPlaceholder: r.isPlaceholder }
                break
            }
        }
        hoverDropTarget = found
    }

    // Separate live apps on the current virtual desktop vs all desktops
    TaskbarApps {
        id: currentApps
        screenName: minimap.settings.onlyThisScreen ? minimap.bar.screenName : ""
        onlyVisible: true
        strictFiltering: minimap.settings.strictFiltering
        ignoreClasses: minimap.settings.ignoreClasses
        ignoreProcesses: minimap.settings.ignoreProcesses
        ignoreTitles: minimap.settings.ignoreTitles
    }

    Instantiator {
        id: screenAppsInstantiator
        model: minimap.isMultiMonitor && !minimap.leopardConnected ? Qt.application.screens : []
        delegate: TaskbarApps {
            required property var modelData
            screenName: modelData.name
            onlyVisible: true
            strictFiltering: minimap.settings.strictFiltering
            ignoreClasses: minimap.settings.ignoreClasses
            ignoreProcesses: minimap.settings.ignoreProcesses
            ignoreTitles: minimap.settings.ignoreTitles
            onAppsChanged: minimap.screenAppsRevision++
        }
    }

    TaskbarApps {
        id: allApps
        screenName: minimap.settings.onlyThisScreen ? minimap.bar.screenName : ""
        onlyVisible: false
        strictFiltering: minimap.settings.strictFiltering
        ignoreClasses: minimap.settings.ignoreClasses
        ignoreProcesses: minimap.settings.ignoreProcesses
        ignoreTitles: minimap.settings.ignoreTitles
    }

    property int pendingSwitchDesktop: 0

    function createAndSwitch(targetNum: int) {
        pendingSwitchDesktop = targetNum
        vdesktops.create()
        if (vdesktops.desktops.length >= targetNum) {
            pendingSwitchDesktop = 0
            vdesktops.switchTo(targetNum)
        }
    }

    VirtualDesktops {
        id: vdesktops
        onDesktopsChanged: {
            if (minimap.pendingSwitchDesktop > 0 && desktops.length >= minimap.pendingSwitchDesktop) {
                const target = minimap.pendingSwitchDesktop
                minimap.pendingSwitchDesktop = 0
                switchTo(target)
            }
        }
    }

    LaunchpadApps {
        id: appLibrary
    }

    // --- Minimap Pinned Apps ---
    readonly property bool pinnedAppsEnabled: (essCfg && ("pinnedAppsEnabled" in essCfg))
        ? !!essCfg.pinnedAppsEnabled
        : (("pinnedAppsEnabled" in bar) ? !!bar.pinnedAppsEnabled : true)
    readonly property var rawPinnedApps: ("pinnedApps" in bar) ? (bar.pinnedApps || []) : []
    property int pinnedScrollStart: 0

    function _extractProcessFromArgs(args: string): string {
        if (!args)
            return ""
        const m = args.match(/--processStart(?:=|\s+)"?([^\s"]+)"?/i)
        return m && m[1] ? m[1].toLowerCase() : ""
    }

    readonly property var pinnedAppItems: {
        if (!pinnedAppsEnabled || !rawPinnedApps || rawPinnedApps.length === 0)
            return []
        const libApps = appLibrary.apps || []
        const libRev = appLibrary.iconRevision
        const liveApps = allApps.apps || []
        const _lrev = leopardRevision
        const out = []

        for (let i = 0; i < rawPinnedApps.length; i++) {
            const entry = rawPinnedApps[i]
            if (!entry || !entry.id)
                continue
            const idLow = String(entry.id).toLowerCase()
            const nameLow = String(entry.name || "").toLowerCase()
            const targetLow = String(entry.target || "").toLowerCase()
            const argsStr = String(entry.arguments || "")

            let libMatch = null
            for (let j = 0; j < libApps.length; j++) {
                const a = libApps[j]
                if (!a) continue
                if (a.id === entry.id || (a.id && a.id.toLowerCase() === idLow)) {
                    libMatch = a
                    break
                }
            }
            if (!libMatch && nameLow !== "") {
                for (let j = 0; j < libApps.length; j++) {
                    const a = libApps[j]
                    if (a && a.name && a.name.toLowerCase() === nameLow) {
                        libMatch = a
                        break
                    }
                }
            }

            const finalId = libMatch ? libMatch.id : entry.id
            const finalName = (libMatch && libMatch.name) ? libMatch.name : (entry.name || entry.id)
            const finalNameLow = finalName.toLowerCase()
            const finalNameCompact = finalNameLow.replace(/\s+/g, "")
            const resolvedTarget = ((libMatch && libMatch.target) ? libMatch.target : targetLow).toLowerCase()
            const resolvedArgs = (libMatch && libMatch.arguments) ? libMatch.arguments : argsStr
            const argExe = _extractProcessFromArgs(resolvedArgs)
            let resolvedExe = argExe !== "" ? argExe : (resolvedTarget ? resolvedTarget.split(/[\\/]/).pop() : "")
            if (resolvedExe === "update.exe")
                resolvedExe = ""
            const baseExe = resolvedExe.replace(/\.exe$/, "")

            let iconUrl = ""
            if (libMatch && libMatch.icon)
                iconUrl = libMatch.icon.replace(/\/\d+$/, "/" + libRev)

            const matchedWindows = []
            for (let j = 0; j < liveApps.length; j++) {
                const ta = liveApps[j]
                if (!ta || !ta.windows || ta.windows.length === 0)
                    continue
                const taIdLow = (ta.id || "").toLowerCase()
                let isMatch = false
                if (taIdLow === idLow || taIdLow === ("aumid:" + idLow) || (resolvedTarget !== "" && taIdLow === ("path:" + resolvedTarget))) {
                    isMatch = true
                } else {
                    for (let k = 0; k < ta.windows.length; k++) {
                        const w = ta.windows[k]
                        const procLow = (w.process || "").toLowerCase()
                        const procBase = procLow.replace(/\.exe$/, "")
                        if (resolvedExe !== "" && (procLow === resolvedExe || procBase === baseExe)) {
                            isMatch = true
                            break
                        }
                        if (finalNameLow !== "" && (procBase === finalNameLow || procBase.replace(/\s+/g, "") === finalNameCompact)) {
                            isMatch = true
                            break
                        }
                    }
                }
                if (isMatch) {
                    if (!iconUrl && ta.icon)
                        iconUrl = ta.icon.replace(/\/\d+$/, "/" + allApps.iconRevision)
                    for (let k = 0; k < ta.windows.length; k++) {
                        matchedWindows.push(ta.windows[k])
                        if (!iconUrl && ta.windows[k].icon)
                            iconUrl = ta.windows[k].icon.replace(/\/\d+$/, "/" + allApps.iconRevision)
                    }
                }
            }

            let targetWs = 0
            let primaryHwnd = 0
            if (matchedWindows.length > 0) {
                const actWin = matchedWindows.find(w => w.active) ?? matchedWindows[0]
                primaryHwnd = actWin.hwnd
                if (leopardConnected) {
                    for (let wsIdx = 0; wsIdx < 9; wsIdx++) {
                        const hwList = leopardWorkspaceHwnds[wsIdx] || []
                        if (hwList.indexOf(primaryHwnd) >= 0) {
                            targetWs = wsIdx + 1
                            break
                        }
                    }
                }
            }

            out.push({
                id: finalId,
                name: finalName,
                icon: iconUrl,
                running: matchedWindows.length > 0,
                windows: matchedWindows,
                hwnd: primaryHwnd,
                workspaceNumber: targetWs,
                active: matchedWindows.some(w => w.active && !w.minimized)
            })
        }
        return out
    }

    readonly property bool showPinnedRow: pinnedAppsEnabled && pinnedAppItems.length > 0

    onPinnedAppItemsChanged: {
        const maxStart = Math.max(0, pinnedAppItems.length - 3)
        if (pinnedScrollStart > maxStart)
            pinnedScrollStart = maxStart
    }

    function openPinnedAppsSettings() {
        if ("requestSettingsPage" in bar)
            bar.requestSettingsPage("pinnedApps")
    }

    function activatePinnedApp(itemData: var) {
        if (!itemData)
            return
        if (!itemData.running || !itemData.windows || itemData.windows.length === 0) {
            appLibrary.launch(itemData.id)
            return
        }
        if (leopardConnected && itemData.workspaceNumber > 0 && itemData.workspaceNumber !== leopardActiveWorkspace) {
            pendingActivateHwnd = itemData.hwnd
            switchWorkspace(itemData.workspaceNumber)
            activateDelayTimer.restart()
            return
        }
        if (itemData.windows.length === 1) {
            allApps.activate(itemData.windows[0].hwnd)
            return
        }
        const idx = itemData.windows.findIndex(w => w.active)
        allApps.activate(itemData.windows[(idx + 1) % itemData.windows.length].hwnd)
    }

    // --- LeopardWM Live State Integration ---
    property bool leopardConnected: false
    property bool leopardAvailable: true
    property var leopardMonitorId: 0
    property string leopardMonitorDevice: ""
    property var leopardMonitors: []
    property var leopardMonitorData: ({})
    property int leopardActiveWorkspace: 1
    property var leopardFocusedHwnd: 0
    property var leopardWorkspaceNames: ({})
    property var leopardWorkspaceHwnds: ({})
    property var leopardColumnOrderCache: ({})
    property var leopardPendingSnapshot: null
    property int leopardRevision: 0
    property var pendingActivateHwnd: 0
    property var rowWindowStarts: ({})
    property var windowInfoCache: ({})

    function getRowStart(wsNum: int): int {
        const v = rowWindowStarts[wsNum]
        return (typeof v === "number") ? v : 0
    }

    function setRowStart(wsNum: int, val: int) {
        const clamped = Math.max(0, val)
        if (getRowStart(wsNum) === clamped)
            return
        const next = Object.assign({}, rowWindowStarts)
        next[wsNum] = clamped
        rowWindowStarts = next
    }

    function syncActiveWindowScroll() {
        const rows = spatialRows
        if (!rows)
            return
        for (let i = 0; i < rows.length; i++) {
            const r = rows[i]
            if (!r.active || !r.items || r.items.length === 0)
                continue
            const activeIdx = r.items.findIndex(item => item.active)
            if (activeIdx < 0)
                continue
            const maxStart = Math.max(0, r.items.length - 3)
            let start = Math.min(maxStart, getRowStart(r.number))
            if (activeIdx < start)
                start = activeIdx
            else if (activeIdx >= start + 3)
                start = Math.min(maxStart, activeIdx - 2)
            setRowStart(r.number, start)
        }
    }

    onSpatialRowsChanged: Qt.callLater(syncActiveWindowScroll)

    function _leopardTargetMonitor(monitors, focusedMonitor) {
        const screen = minimap.bar.screenName || ""
        if (screen !== "") {
            const match = monitors.find(m => m.device === screen)
            if (match)
                return match
        }
        if (focusedMonitor) {
            const focused = monitors.find(m => m.device === focusedMonitor)
            if (focused)
                return focused
        }
        return monitors.length > 0 ? monitors[0] : null
    }

    function _mergeWorkspaceOrder(wsIdx, rawHwnds) {
        const cached = leopardColumnOrderCache[wsIdx] || []
        const present = {}
        for (const h of rawHwnds)
            present[h] = true
        const ordered = []
        const seen = {}
        for (const h of cached) {
            if (present[h] && !seen[h]) {
                seen[h] = true
                ordered.push(h)
            }
        }
        for (const h of rawHwnds) {
            if (!seen[h]) {
                seen[h] = true
                ordered.push(h)
            }
        }
        return ordered
    }

    function handleLeopardEvent(ev) {
        if (!ev || !ev.type)
            return

        if (ev.type === "workspace_snapshot_begin") {
            leopardPendingSnapshot = {
                revision: ev.revision,
                focusedMonitor: ev.focused_monitor_device_name || "",
                monitors: [],
                names: {},
                windows: {}
            }
            return
        }

        if (ev.type === "workspace_snapshot_chunk") {
            const snap = leopardPendingSnapshot
            if (!snap || snap.revision !== ev.revision || !ev.records)
                return
            for (const rec of ev.records) {
                if (rec.kind === "monitor") {
                    snap.monitors.push({
                        device: rec.monitor_device_name,
                        id: rec.monitor_id,
                        active: rec.active_workspace_index
                    })
                } else if (rec.kind === "workspace") {
                    if (!snap.names[rec.monitor_device_name])
                        snap.names[rec.monitor_device_name] = {}
                    snap.names[rec.monitor_device_name][rec.workspace_index] = rec.name
                } else if (rec.kind === "window") {
                    if (!snap.windows[rec.monitor_device_name])
                        snap.windows[rec.monitor_device_name] = {}
                    if (!snap.windows[rec.monitor_device_name][rec.workspace_index])
                        snap.windows[rec.monitor_device_name][rec.workspace_index] = []
                    snap.windows[rec.monitor_device_name][rec.workspace_index].push(rec.hwnd)
                }
            }
            return
        }

        if (ev.type === "workspace_snapshot_end") {
            const snap = leopardPendingSnapshot
            leopardPendingSnapshot = null
            if (!snap || snap.revision !== ev.revision)
                return
            const mon = _leopardTargetMonitor(snap.monitors, snap.focusedMonitor)
            if (!mon)
                return
            leopardConnected = true
            leopardMonitors = snap.monitors.slice()
            const nextMonData = {}
            for (const m of snap.monitors) {
                const mRaw = snap.windows[m.device] || ({})
                const mHwnds = {}
                for (let i = 0; i < 9; i++)
                    mHwnds[i] = _mergeWorkspaceOrder(i, mRaw[i] || [])
                nextMonData[m.device] = {
                    id: m.id,
                    device: m.device,
                    active: m.active + 1,
                    names: snap.names[m.device] || ({}),
                    hwnds: mHwnds
                }
            }
            leopardMonitorData = nextMonData
            leopardMonitorId = mon.id
            leopardMonitorDevice = mon.device
            leopardActiveWorkspace = mon.active + 1
            leopardWorkspaceNames = snap.names[mon.device] || ({})

            const rawByWs = snap.windows[mon.device] || ({})
            const nextHwnds = {}
            for (let i = 0; i < 9; i++) {
                nextHwnds[i] = _mergeWorkspaceOrder(i, rawByWs[i] || [])
            }
            leopardWorkspaceHwnds = nextHwnds
            leopardRevision++
            return
        }

        if (ev.type === "workspace_changed") {
            const nextMonData = Object.assign({}, leopardMonitorData)
            for (const dev in nextMonData) {
                if (nextMonData[dev].id === ev.monitor) {
                    nextMonData[dev] = Object.assign({}, nextMonData[dev], { active: ev.new_index + 1 })
                }
            }
            leopardMonitorData = nextMonData
            if (leopardMonitorId === 0 || ev.monitor === leopardMonitorId) {
                leopardActiveWorkspace = ev.new_index + 1
            }
            leopardRevision++
            return
        }

        if (ev.type === "focused_window_changed") {
            leopardFocusedHwnd = ev.hwnd || 0
            leopardRevision++
            return
        }

        if (ev.type === "layout_changed") {
            if (leopardMonitorId !== 0 && ev.monitor !== leopardMonitorId)
                return
            const ordered = []
            const seen = {}
            const rowList = (ev.rows && ev.rows.length > 0) ? ev.rows : [{ columns: ev.columns || [] }]
            for (const row of rowList) {
                for (const col of (row.columns || [])) {
                    for (const id of (col.window_ids || [])) {
                        if (!seen[id]) {
                            seen[id] = true
                            ordered.push(id)
                        }
                    }
                }
            }
            const nextCache = Object.assign({}, leopardColumnOrderCache)
            nextCache[ev.workspace_index] = ordered
            leopardColumnOrderCache = nextCache

            const existing = leopardWorkspaceHwnds[ev.workspace_index] || []
            const merged = ordered.slice()
            for (const h of existing) {
                if (!seen[h]) {
                    seen[h] = true
                    merged.push(h)
                }
            }
            const nextHwnds = Object.assign({}, leopardWorkspaceHwnds)
            nextHwnds[ev.workspace_index] = merged
            leopardWorkspaceHwnds = nextHwnds
            leopardActiveWorkspace = ev.workspace_index + 1
            leopardRevision++
        }
    }

    Process {
        id: leopardSubscribe
        command: [
            minimap.settings.leopardCliPath,
            "subscribe",
            "--events",
            "workspace,focused_window,layout,workspace_state"
        ]
        format: "jsonLines"
        active: minimap.visible && minimap.isEnabledOnBar && minimap.settings.useLeopardWM && minimap.leopardAvailable
        interval: 3000
        onReceived: value => minimap.handleLeopardEvent(value)
        onFailed: {
            minimap.leopardConnected = false
            minimap.leopardAvailable = false
        }
        onFinished: {
            minimap.leopardConnected = false
        }
    }

    Process {
        id: leopardCmd
        format: "text"
    }

    Process {
        id: winMoveProc
        format: "text"
    }

    property int pendingMoveHwnd: 0
    property int pendingMoveWs: 0
    property bool pendingMoveCreate: false

    Timer {
        id: moveDelayTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (minimap.pendingMoveWs > 0) {
                const ws = minimap.pendingMoveWs
                const needCreate = minimap.pendingMoveCreate
                minimap.pendingMoveWs = 0
                minimap.pendingMoveCreate = false
                if (needCreate)
                    vdesktops.create()
                vdesktops.moveWindowTo(ws)
            }
        }
    }

    function moveWindowToTarget(winData: var, srcDevice: string, dstDevice: string, dstWsNum: int, dstIsPlaceholder: bool) {
        if (!winData || !winData.running || !winData.hwnd)
            return
        const srcWs = winData.workspaceNumber || (leopardConnected ? leopardActiveWorkspace : vdesktops.current)
        if (srcDevice === dstDevice && srcWs === dstWsNum)
            return

        if (leopardConnected) {
            allApps.activate(winData.hwnd)
            leopardCmd.kill()
            if (dstDevice !== srcDevice) {
                leopardCmd.command = [minimap.settings.leopardCliPath, "move-to-monitor"]
                leopardCmd.run()
            } else {
                leopardCmd.command = [minimap.settings.leopardCliPath, "move-to-workspace", String(dstWsNum)]
                leopardCmd.run()
            }
            return
        }

        allApps.activate(winData.hwnd)
        if (dstDevice !== "" && dstDevice !== srcDevice) {
            const screens = Qt.application.screens
            let targetScr = null
            for (let i = 0; i < screens.length; i++) {
                if (screens[i].name === dstDevice) {
                    targetScr = screens[i]
                    break
                }
            }
            if (targetScr) {
                const tx = Math.round(targetScr.virtualX + 80)
                const ty = Math.round(targetScr.virtualY + 80)
                const hwnd = winData.hwnd
                winMoveProc.kill()
                winMoveProc.command = [
                    "powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command",
                    `Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);' -Name Win32Move -Namespace Pond; [Pond.Win32Move]::SetWindowPos([IntPtr]${hwnd}, [IntPtr]0, ${tx}, ${ty}, 0, 0, 0x0001 -bor 0x0004 -bor 0x0040) | Out-Null`
                ]
                winMoveProc.run()
            }
        }
        if (dstWsNum > 0 && dstWsNum !== vdesktops.current) {
            pendingMoveHwnd = winData.hwnd
            pendingMoveWs = dstWsNum
            pendingMoveCreate = dstIsPlaceholder
            moveDelayTimer.restart()
        }
    }

    function switchWorkspaceOnDevice(targetNum: int, device: string) {
        if (leopardConnected) {
            const args = [minimap.settings.leopardCliPath, "workspace", String(targetNum)]
            const dev = device || leopardMonitorDevice
            if (dev !== "") {
                args.push("--monitor")
                args.push(dev)
            }
            leopardCmd.kill()
            leopardCmd.command = args
            leopardCmd.run()
            return
        }
        vdesktops.switchTo(targetNum)
    }

    Timer {
        id: activateDelayTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (minimap.pendingActivateHwnd) {
                const target = minimap.pendingActivateHwnd
                minimap.pendingActivateHwnd = 0
                allApps.activate(target)
            }
        }
    }

    function switchWorkspace(targetNum: int) {
        if (leopardConnected) {
            const args = [minimap.settings.leopardCliPath, "workspace", String(targetNum)]
            if (leopardMonitorDevice !== "") {
                args.push("--monitor")
                args.push(leopardMonitorDevice)
            }
            leopardCmd.kill()
            leopardCmd.command = args
            leopardCmd.run()
            return
        }
        vdesktops.switchTo(targetNum)
    }

    readonly property var windowByHwnd: {
        const _trev = terminalStateRevision
        const map = {}
        const cache = windowInfoCache || ({})

        for (const app of (allApps.apps || [])) {
            for (const w of app.windows) {
                const iconUrl = w.icon || app.icon
                const titleStr = w.title || app.name || w.process
                const isAct = (w.active && !w.minimized)
                    || (minimap.leopardConnected && minimap.leopardFocusedHwnd > 0 && w.hwnd === minimap.leopardFocusedHwnd)
                const isTerm = minimap.isTerminalProcess(w.process)
                const termState = isTerm ? minimap.computeTerminalState(w.hwnd, titleStr, isAct, !!w.flashing) : ""
                const entry = {
                    key: `win:${w.hwnd}`,
                    appId: app.id,
                    name: titleStr,
                    appName: app.name || w.process,
                    icon: iconUrl,
                    windows: [w],
                    hwnd: w.hwnd,
                    running: true,
                    active: isAct,
                    flashing: w.flashing,
                    isTerminal: isTerm,
                    terminalState: termState,
                    pinned: false,
                    workspaceNumber: 0
                }
                map[w.hwnd] = entry
                const prev = cache[w.hwnd]
                if (!prev || prev.icon !== iconUrl || prev.name !== titleStr) {
                    cache[w.hwnd] = entry
                }
            }
        }

        // Keep cached entries for windows currently tracked by LeopardWM even if cloaked/hidden
        if (minimap.leopardConnected) {
            const liveSet = {}
            for (let i = 0; i < 9; i++) {
                for (const h of (minimap.leopardWorkspaceHwnds[i] || []))
                    liveSet[h] = true
            }
            for (const key in cache) {
                const cached = cache[key]
                if (!liveSet[key] || !cached || typeof cached !== "object") {
                    delete cache[key]
                } else if (!map[key]) {
                    map[key] = Object.assign({}, cached, {
                        active: minimap.leopardFocusedHwnd > 0 && cached.hwnd === minimap.leopardFocusedHwnd,
                        flashing: false
                    })
                }
            }
        }

        return map
    }

    // Build flat app/window items for the current desktop or spatial grid
    function buildButtons(appSource: var): var {
        const list = []
        const pinned = []
        const others = []
        for (const app of appSource.apps) {
            const target = app.pinned ? pinned : others
            if (minimap.effectiveGrouping || app.windows.length === 0) {
                const win = app.windows.find(w => w.active) ?? app.windows[0] ?? null
                const isTerm = win ? minimap.isTerminalProcess(win.process) : false
                const isAct = win ? (win.active && !win.minimized) : false
                const isFlsh = app.windows.some(w => w.flashing)
                target.push({
                    key: app.id,
                    appId: app.id,
                    name: win?.title || app.name,
                    appName: app.name,
                    icon: (app.pinned || !win) ? app.icon : win.icon,
                    windows: app.windows,
                    hwnd: win ? win.hwnd : 0,
                    running: app.windows.length > 0,
                    active: isAct,
                    flashing: isFlsh,
                    isTerminal: isTerm,
                    terminalState: (isTerm && win) ? minimap.computeTerminalState(win.hwnd, win.title || app.name, isAct, isFlsh) : "",
                    pinned: app.pinned
                })
            } else {
                for (const w of app.windows) {
                    target.push({
                        key: `win:${w.hwnd}`,
                        appId: app.id,
                        name: w.title || app.name,
                        appName: app.name,
                        icon: w.icon || app.icon,
                        windows: [w],
                        hwnd: w.hwnd,
                        running: true,
                        active: w.active && !w.minimized,
                        flashing: w.flashing,
                        pinned: app.pinned
                    })
                }
            }
        }
        return pinned.concat(others)
    }

    readonly property var activeButtons: buildButtons(currentApps)
    readonly property var allButtons: buildButtons(allApps)

    // Spatial rows:
    // - Always map each Windows Virtual Desktop to 1 row (with minimumRows visual slots).
    // - The active desktop row displays all its taskbar apps in 1 horizontally scrollable row.
    // - Inactive desktop rows (Desktop 2, 3, ...) can be clicked to switch to that desktop (or create if placeholder).
    readonly property bool multiDesktopMode: vdesktops.desktops.length > 1

    readonly property var spatialRows: {
        if (leopardConnected) {
            const _rev = leopardRevision
            const hwndsByWs = leopardWorkspaceHwnds
            const namesByWs = leopardWorkspaceNames
            const winMap = windowByHwnd
            const wsItems = []
            let highestUsed = 1

            for (let i = 0; i < 9; i++) {
                const wsNum = i + 1
                const isCurr = wsNum === leopardActiveWorkspace
                const rawHwnds = hwndsByWs[i] || []
                const items = []
                for (const h of rawHwnds) {
                    const entry = winMap[h]
                    if (entry) {
                        items.push(Object.assign({}, entry, { workspaceNumber: wsNum }))
                    }
                }
                if (isCurr || items.length > 0)
                    highestUsed = wsNum
                wsItems.push({
                    number: wsNum,
                    name: namesByWs[i] || `Workspace ${wsNum}`,
                    active: isCurr,
                    populated: items.length > 0,
                    items: items,
                    isPlaceholderRow: false
                })
            }

            const visibleCount = Math.min(9, Math.max(minimap.effectiveMinRows, highestUsed))
            return wsItems.slice(0, visibleCount)
        }

        const rows = []
        const dlist = vdesktops.desktops
        if (dlist && dlist.length > 0) {
            for (let i = 0; i < dlist.length; i++) {
                const d = dlist[i]
                const isCurr = d.number === vdesktops.current
                rows.push({
                    number: d.number,
                    name: d.name || `Desktop ${d.number}`,
                    active: isCurr,
                    populated: isCurr ? (activeButtons.length > 0) : d.populated,
                    items: isCurr ? activeButtons : [],
                    isPlaceholderRow: false
                })
            }
        } else {
            rows.push({
                number: 1,
                name: "Desktop 1",
                active: true,
                populated: activeButtons.length > 0,
                items: activeButtons,
                isPlaceholderRow: false
            })
        }
        // Always add 1 trailing placeholder row to create the next desktop (e.g. 1 desktop -> 2 rows, 2 desktops -> 3 rows)
        if (minimap.rowOrder.length > 0) {
            rows.sort((a, b) => {
                const ia = minimap.rowOrder.indexOf(a.number)
                const ib = minimap.rowOrder.indexOf(b.number)
                if (ia < 0 && ib < 0) return a.number - b.number
                if (ia < 0) return 1
                if (ib < 0) return -1
                return ia - ib
            })
        }
        rows.push({
            number: rows.length + 1,
            name: `Desktop ${rows.length + 1}`,
            active: false,
            populated: false,
            items: [],
            isPlaceholderRow: true
        })
        return rows
    }

    property var rowOrder: []
    property int draggingRowNum: -1
    property real dragOffsetY: 0

    function reorderRow(fromNum: int, toIdx: int) {
        const realRows = spatialRows.filter(r => !r.isPlaceholderRow).map(r => r.number)
        const fromIdx = realRows.indexOf(fromNum)
        if (fromIdx < 0)
            return
        const clamped = Math.max(0, Math.min(realRows.length - 1, toIdx))
        if (clamped === fromIdx)
            return
        realRows.splice(fromIdx, 1)
        realRows.splice(clamped, 0, fromNum)
        rowOrder = realRows
    }

    readonly property var displaySections: {
        if (!isMultiMonitor)
            return []

        if (leopardConnected) {
            const _rev = leopardRevision
            const winMap = windowByHwnd
            const devList = leopardMonitors.map(m => m.device)
            const sections = []
            for (let mIdx = 0; mIdx < leopardMonitors.length; mIdx++) {
                const mon = leopardMonitors[mIdx]
                const data = leopardMonitorData[mon.device]
                const activeWs = data ? data.active : (mon.active + 1)
                const hwndsByWs = data ? data.hwnds : ({})
                const namesByWs = data ? data.names : ({})
                const wsItems = []
                let highestUsed = 1

                for (let i = 0; i < 9; i++) {
                    const wsNum = i + 1
                    const isCurr = wsNum === activeWs
                    const rawHwnds = hwndsByWs[i] || []
                    const items = []
                    for (const h of rawHwnds) {
                        const entry = winMap[h]
                        if (entry)
                            items.push(Object.assign({}, entry, { workspaceNumber: wsNum }))
                    }
                    if (isCurr || items.length > 0)
                        highestUsed = wsNum
                    wsItems.push({
                        number: wsNum,
                        name: namesByWs[i] || `Workspace ${wsNum}`,
                        active: isCurr,
                        populated: items.length > 0,
                        items: items,
                        isPlaceholderRow: false
                    })
                }
                const visibleCount = Math.min(9, Math.max(Math.max(2, minimap.effectiveMinRows), highestUsed))
                sections.push({
                    index: mIdx,
                    title: `Monitor ${mIdx + 1}`,
                    device: mon.device,
                    expanded: isDisplayExpanded(mon.device, mIdx, devList),
                    rows: wsItems.slice(0, visibleCount)
                })
            }
            return sections
        }

        const _srev = screenAppsRevision
        const screens = Qt.application.screens
        const dlist = vdesktops.desktops
        const scrNames = []
        for (let i = 0; i < screens.length; i++)
            scrNames.push(screens[i].name)
        const sections = []
        for (let mIdx = 0; mIdx < screens.length; mIdx++) {
            const scr = screens[mIdx]
            let scrApps = null
            for (let j = 0; j < screenAppsInstantiator.count; j++) {
                const inst = screenAppsInstantiator.objectAt(j)
                if (inst && inst.screenName === scr.name) {
                    scrApps = inst
                    break
                }
            }
            const activeItems = scrApps ? buildButtons(scrApps) : []
            const rows = []
            if (dlist && dlist.length > 0) {
                for (let i = 0; i < dlist.length; i++) {
                    const d = dlist[i]
                    const isCurr = d.number === vdesktops.current
                    rows.push({
                        number: d.number,
                        name: d.name || `Desktop ${d.number}`,
                        active: isCurr,
                        populated: isCurr ? (activeItems.length > 0) : d.populated,
                        items: isCurr ? activeItems : [],
                        isPlaceholderRow: false
                    })
                }
            } else {
                rows.push({
                    number: 1,
                    name: "Desktop 1",
                    active: true,
                    populated: activeItems.length > 0,
                    items: activeItems,
                    isPlaceholderRow: false
                })
            }
            while (rows.length < Math.max(2, minimap.effectiveMinRows)) {
                rows.push({
                    number: rows.length + 1,
                    name: `Desktop ${rows.length + 1}`,
                    active: false,
                    populated: false,
                    items: [],
                    isPlaceholderRow: true
                })
            }
            sections.push({
                index: mIdx,
                title: `Monitor ${mIdx + 1}`,
                device: scr.name,
                expanded: isDisplayExpanded(scr.name, mIdx, scrNames),
                rows: rows
            })
        }
        return sections
    }

    readonly property real expandedNaturalHeight: {
        const pinnedExtra = showPinnedRow ? (rowGap + 1 + rowGap + controlSize) : 0
        if (!isMultiMonitor) {
            return contentPadding * 2
                + spatialRows.length * controlSize
                + Math.max(0, spatialRows.length - 1) * rowGap
                + pinnedExtra
        }
        let h = contentPadding * 2
        const secs = displaySections
        for (let i = 0; i < secs.length; i++) {
            if (i > 0)
                h += 13 + rowGap
            h += 28
            if (secs[i].expanded && secs[i].rows.length > 0) {
                h += 6 + secs[i].rows.length * controlSize + Math.max(0, secs[i].rows.length - 1) * rowGap
            }
        }
        return h + pinnedExtra
    }

    readonly property real collapsedNaturalHeight: {
        const count = spatialRows.length
        const base = count <= 0 ? 48 : Math.max(48, 8 + count * 40 + (count - 1) * 6)
        if (!showPinnedRow)
            return base
        return base + 6 + 1 + 6 + pinnedAppItems.length * 36 + Math.max(0, pinnedAppItems.length - 1) * 4
    }

    readonly property real maxAvailableHeight: ("availableMinimapHeight" in bar) ? bar.availableMinimapHeight : 480
    readonly property real effectiveCollapsedHeight: showInCompactCfg ? collapsedNaturalHeight : 0
    readonly property real naturalHeight: style.lerp(expandedNaturalHeight, effectiveCollapsedHeight, heightProgress)
    readonly property real targetHeight: isEnabledOnBar ? Math.min(maxAvailableHeight, naturalHeight) : 0

    function activateItem(itemData: var) {
        if (!itemData)
            return
        if (!itemData.running) {
            allApps.launch(itemData.appId)
            return
        }
        if (leopardConnected && itemData.workspaceNumber > 0 && itemData.workspaceNumber !== leopardActiveWorkspace) {
            pendingActivateHwnd = itemData.hwnd
            switchWorkspace(itemData.workspaceNumber)
            activateDelayTimer.restart()
            return
        }
        if (itemData.windows.length === 1) {
            allApps.activate(itemData.windows[0].hwnd)
            return
        }
        const idx = itemData.windows.findIndex(w => w.active)
        allApps.activate(itemData.windows[(idx + 1) % itemData.windows.length].hwnd)
    }

    function openLauncherPopup() {
        if (launcherPopup.visible) {
            launcherPopup.close()
            return
        }
        searchField.text = ""
        if ("activePopup" in bar)
            bar.activePopup = "minimap-launcher"
        const start = mapToGlobal(0, 0)
        const screen = minimap.Screen
        const margin = 10
        const px = bar.edge === "right" ? start.x - launcherPopup.width - settings.popupGap : start.x + cardWidth + settings.popupGap
        const py = Math.max(screen.virtualY + margin, Math.min(start.y, screen.virtualY + screen.desktopAvailableHeight - launcherPopup.height - margin))
        launcherPopup.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - launcherPopup.width - margin)))
        launcherPopup.y = Math.round(py)
        launcherPopup.open()
        Qt.callLater(() => searchField.focusEditor())
    }

    implicitWidth: cardWidth
    implicitHeight: targetHeight
    width: implicitWidth
    height: targetHeight
    visible: isEnabledOnBar && targetHeight > 0.5
    enabled: isEnabledOnBar
    opacity: beingDragged ? 0 : (showInCompactCfg ? 1 : (1 - heightProgress))

    Component.onDestruction: launcherPopup.hide()

    Connections {
        target: minimap.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in minimap.bar && minimap.bar.activePopup !== "minimap-launcher" && launcherPopup.visible)
                launcherPopup.close()
        }
    }

    Connections {
        target: minimap.Window.window
        function onVisibleChanged() {
            if (!minimap.Window.window?.visible)
                launcherPopup.hide()
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: minimap.cardWidth
        height: parent.height
        style: minimap.style
        collapseWidthProgress: minimap.widthProgress
        contentClipped: false

        component WorkspaceRowDelegate: Item {
            id: rowItem

            required property var modelData
            required property int index
            property string rowDevice: ""
            property bool allowRowReorder: true

            readonly property int windowStart: Math.min(maxScrollStart, minimap.getRowStart(modelData.number))
            readonly property var rowItems: modelData.items
            readonly property int slotCount: Math.max(3, rowItems.length + 1)
            readonly property bool isDropHovered: minimap.draggingWinData !== null
                && minimap.hoverDropTarget !== null
                && minimap.hoverDropTarget.device === rowDevice
                && minimap.hoverDropTarget.wsNumber === modelData.number
            z: minimap.draggingRowNum === modelData.number ? 10 : 0
            transform: Translate {
                y: minimap.draggingRowNum === rowItem.modelData.number ? minimap.dragOffsetY : 0
            }
            readonly property bool isRowActive: modelData.active
            readonly property int maxScrollStart: Math.max(0, (rowHover.hovered ? slotCount : rowItems.length) - 3)

            width: expandedColumn.width
            height: minimap.controlSize

            Component.onCompleted: minimap.registerRow(rowItem, rowDevice, modelData.number, !!modelData.isPlaceholderRow)
            Component.onDestruction: minimap.unregisterRow(rowItem)

            HoverHandler {
                id: rowHover
            }

            // Active row highlight pill
            Rectangle {
                x: 5
                y: -minimap.rowGap / 2
                width: Math.max(0, parent.width - 10)
                height: minimap.rowPitch
                radius: 10
                color: rowItem.isRowActive ? minimap.style.workspaceActive : "transparent"

                Behavior on color {
                    ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }

            // Clicking empty row area switches workspace (or desktop fallback)
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (minimap.leopardConnected) {
                        if (mouse.button === Qt.LeftButton)
                            minimap.switchWorkspaceOnDevice(rowItem.modelData.number, rowItem.rowDevice)
                        else if (mouse.button === Qt.RightButton)
                            minimap.openLauncherPopup()
                        return
                    }
                    if (mouse.button === Qt.MiddleButton) {
                        if (!rowItem.modelData.isPlaceholderRow && vdesktops.desktops.length > 1)
                            vdesktops.remove(rowItem.modelData.number)
                    } else if (mouse.button === Qt.RightButton) {
                        vdesktops.create()
                    } else if (!rowItem.modelData.isPlaceholderRow) {
                        vdesktops.switchTo(rowItem.modelData.number)
                    } else {
                        minimap.createAndSwitch(rowItem.modelData.number)
                    }
                }
            }

            // Horizontal scroll wheel inside row with >3 items
            WheelHandler {
                target: null
                enabled: rowItem.maxScrollStart > 0
                acceptedDevices: PointerDevice.AllDevices
                grabPermissions: PointerHandler.CanTakeOverFromAnything
                onWheel: event => {
                    event.accepted = true
                    const maxStart = rowItem.maxScrollStart
                    const dy = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y
                    const dx = event.angleDelta.x !== 0 ? event.angleDelta.x : event.pixelDelta.x
                    const delta = dx !== 0 ? dx : dy
                    if (delta < 0)
                        minimap.setRowStart(rowItem.modelData.number, Math.min(maxStart, rowItem.windowStart + 1))
                    else if (delta > 0)
                        minimap.setRowStart(rowItem.modelData.number, Math.max(0, rowItem.windowStart - 1))
                }
            }

            // 3-column circular window viewport
            Item {
                x: minimap.contentPadding
                width: 3 * minimap.controlSize + 2 * minimap.controlGap
                height: parent.height
                clip: true

                Item {
                    x: -rowItem.windowStart * minimap.controlPitch
                    width: rowItem.slotCount * minimap.controlPitch - minimap.controlGap
                    height: parent.height

                    Behavior on x {
                        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                    }

                    Repeater {
                        model: rowItem.slotCount

                        delegate: Item {
                            id: slotItem

                            required property int index

                            readonly property bool hasWin: index < rowItem.rowItems.length
                            readonly property bool isAddSlot: index === rowItem.rowItems.length
                            readonly property bool isDropTargetSlot: rowItem.isDropHovered && isAddSlot
                            readonly property bool plusVisible: isAddSlot && rowHover.hovered && minimap.draggingWinData === null
                            readonly property var winData: hasWin ? rowItem.rowItems[index] : null
                            readonly property bool emptyActiveRing: index === 0 && rowItem.rowItems.length === 0 && rowItem.isRowActive

                            x: index * minimap.controlPitch
                            width: minimap.controlSize
                            height: minimap.controlSize

                            // Drop target circular outline when dragging an app over this workspace
                            Rectangle {
                                anchors.fill: parent
                                visible: slotItem.isDropTargetSlot
                                radius: width / 2
                                color: Qt.alpha(minimap.style.accent, 0.08)
                                border.width: 1
                                border.color: minimap.style.workspaceOutline
                                antialiasing: true
                            }

                            // Empty active ring (PondOS look when active workspace has 0 windows)
                            Rectangle {
                                anchors.fill: parent
                                visible: slotItem.emptyActiveRing && !slotItem.plusVisible && !slotItem.isDropTargetSlot
                                radius: width / 2
                                color: "transparent"
                                border.width: 1
                                border.color: minimap.style.workspaceActiveRing
                                antialiasing: true

                                Image {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    source: Qt.resolvedUrl("../Shared/assets/navigation/plus.svg")
                                    sourceSize: Qt.size(32, 32)
                                }
                            }

                            // Placeholder dot "•"
                            Rectangle {
                                anchors.centerIn: parent
                                visible: !slotItem.hasWin && !slotItem.emptyActiveRing && !slotItem.plusVisible && !slotItem.isDropTargetSlot
                                width: 4
                                height: 4
                                radius: 2
                                color: minimap.style.workspacePlaceholder
                            }

                            // Live app/window circular icon
                            Item {
                                anchors.fill: parent
                                visible: slotItem.hasWin
                                opacity: (minimap.draggingWinData && slotItem.winData && minimap.draggingWinData.hwnd === slotItem.winData.hwnd) ? 0.35 : 1.0

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    antialiasing: true
                                    color: slotItem.winData?.active ? Qt.alpha(minimap.style.accent, 0.16)
                                        : winMouse.containsMouse ? minimap.style.workspaceHover
                                        : "transparent"
                                    border.width: slotItem.winData?.active ? 1.5 : (winMouse.containsMouse ? 0 : 1)
                                    border.color: slotItem.winData?.active ? minimap.style.accent
                                        : slotItem.winData?.flashing ? minimap.theme.colors.critical
                                        : minimap.style.workspaceOutline

                                    Behavior on color {
                                        ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                                    }
                                }

                                Image {
                                    anchors.centerIn: parent
                                    width: 18
                                    height: 18
                                    visible: !(slotItem.winData?.isTerminal)
                                    source: (slotItem.winData?.icon ?? "").startsWith("image://icon/")
                                        ? slotItem.winData.icon.replace(/\/\d+$/, "/" + allApps.iconRevision)
                                        : (slotItem.winData?.icon ?? "")
                                    sourceSize: Qt.size(36, 36)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                    opacity: (slotItem.winData?.running ?? false) ? 1.0 : 0.65
                                }

                                TerminalIndicator {
                                    anchors.centerIn: parent
                                    visible: !!(slotItem.winData?.isTerminal)
                                    dotState: slotItem.winData?.terminalState || "read"
                                    loaderVariant: minimap.terminalLoaderVariant
                                }

                                // Subtle running dot when app is open
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 3
                                    width: slotItem.winData?.active ? 8 : 4
                                    height: 2
                                    radius: 1
                                    visible: !!(slotItem.winData?.running)
                                    color: slotItem.winData?.active ? minimap.style.accent : Qt.alpha(minimap.style.text, 0.55)
                                }

                                ToolTip.visible: winMouse.containsMouse && minimap.draggingWinData === null && (slotItem.winData?.name ?? "") !== ""
                                ToolTip.delay: 450
                                ToolTip.text: slotItem.winData?.name ?? ""

                                MouseArea {
                                    id: winMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                                    property real pressX: 0
                                    property real pressY: 0
                                    property bool isDragging: false

                                    onPressed: mouse => {
                                        if (mouse.button === Qt.LeftButton && slotItem.winData && slotItem.winData.running && slotItem.winData.hwnd) {
                                            pressX = mouse.x
                                            pressY = mouse.y
                                            isDragging = false
                                        }
                                    }

                                    onPositionChanged: mouse => {
                                        if (!(pressedButtons & Qt.LeftButton) || !slotItem.winData || !slotItem.winData.running || !slotItem.winData.hwnd)
                                            return
                                        const dx = mouse.x - pressX
                                        const dy = mouse.y - pressY
                                        if (!isDragging && (dx * dx + dy * dy) >= 36) {
                                            isDragging = true
                                            minimap.draggingWinData = slotItem.winData
                                            minimap.dragSourceDevice = rowItem.rowDevice
                                            minimap.dragSourceWs = rowItem.modelData.number
                                        }
                                        if (isDragging) {
                                            const pt = winMouse.mapToItem(card, mouse.x, mouse.y)
                                            minimap.dragCardX = pt.x
                                            minimap.dragCardY = pt.y
                                            minimap.updateDropTarget(pt.x, pt.y)
                                        }
                                    }

                                    onReleased: mouse => {
                                        if (isDragging) {
                                            isDragging = false
                                            const target = minimap.hoverDropTarget
                                            const win = minimap.draggingWinData
                                            const srcDev = minimap.dragSourceDevice
                                            minimap.draggingWinData = null
                                            minimap.hoverDropTarget = null
                                            if (target && win) {
                                                minimap.moveWindowToTarget(win, srcDev, target.device, target.wsNumber, target.isPlaceholder)
                                            }
                                            return
                                        }
                                        if (!slotItem.winData)
                                            return
                                        if (mouse.button === Qt.MiddleButton) {
                                            if (slotItem.winData.running && slotItem.winData.hwnd)
                                                allApps.close(slotItem.winData.hwnd)
                                            else
                                                allApps.launch(slotItem.winData.appId)
                                        } else if (mouse.button === Qt.RightButton) {
                                            if (slotItem.winData.pinned)
                                                allApps.unpin(slotItem.winData.appId)
                                            else if (!slotItem.winData.appId.startsWith("window:"))
                                                allApps.pin(slotItem.winData.appId)
                                        } else if (mouse.button === Qt.LeftButton) {
                                            minimap.activateItem(slotItem.winData)
                                        }
                                    }

                                    onCanceled: {
                                        if (isDragging) {
                                            isDragging = false
                                            minimap.draggingWinData = null
                                            minimap.hoverDropTarget = null
                                        }
                                    }
                                }
                            }

                            // PondOS '+' launcher button on hover
                            Item {
                                anchors.fill: parent
                                visible: opacity > 0.001
                                opacity: slotItem.plusVisible ? 1 : 0
                                scale: slotItem.plusVisible ? 1 : 0.7

                                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: plusMouse.containsMouse ? minimap.style.workspaceHover : "transparent"
                                    border.width: plusMouse.containsMouse ? 0 : 1
                                    border.color: minimap.style.workspaceOutline
                                }

                                Image {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    source: Qt.resolvedUrl("../Shared/assets/navigation/plus.svg")
                                    sourceSize: Qt.size(32, 32)
                                }

                                MouseArea {
                                    id: plusMouse
                                    anchors.fill: parent
                                    enabled: slotItem.plusVisible
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: minimap.openLauncherPopup()
                                }
                            }
                        }
                    }
                }
            }

            // Workspace number pill on left edge hover (turns into 3-dot drag handle on hover)
            Rectangle {
                id: wsHandlePill
                readonly property bool isDragging: minimap.draggingRowNum === rowItem.modelData.number
                readonly property bool showHandle: handleMouse.containsMouse || isDragging

                x: -4
                anchors.verticalCenter: parent.verticalCenter
                z: 4
                width: 14
                height: 20
                radius: 7
                opacity: (rowItem.allowRowReorder && !rowItem.modelData.isPlaceholderRow && (cardHoverHandler.hovered || showHandle)) ? 1 : 0
                visible: opacity > 0.001
                color: showHandle ? "#787570" : "#6B6864"
                antialiasing: true

                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    visible: !wsHandlePill.showHandle
                    text: rowItem.modelData.number
                    color: "#FFFFFF"
                    font.family: minimap.style.monoFontFamily
                    font.pixelSize: 10
                    font.weight: Font.Medium
                }

                Image {
                    anchors.centerIn: parent
                    visible: wsHandlePill.showHandle
                    width: 2
                    height: 10
                    source: Qt.resolvedUrl("../Shared/assets/navigation/drag-handle.svg")
                    sourceSize: Qt.size(4, 20)
                    fillMode: Image.PreserveAspectFit
                }

                MouseArea {
                    id: handleMouse
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    preventStealing: true
                    enabled: rowItem.allowRowReorder && !rowItem.modelData.isPlaceholderRow
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                    property real startGlobalY: 0

                    onPressed: mouse => {
                        startGlobalY = mapToGlobal(mouse.x, mouse.y).y
                        minimap.draggingRowNum = rowItem.modelData.number
                        minimap.dragOffsetY = 0
                    }

                    onPositionChanged: mouse => {
                        if (!pressed || minimap.draggingRowNum !== rowItem.modelData.number)
                            return
                        minimap.dragOffsetY = mapToGlobal(mouse.x, mouse.y).y - startGlobalY
                    }

                    onReleased: {
                        if (minimap.draggingRowNum === rowItem.modelData.number) {
                            const deltaRows = Math.round(minimap.dragOffsetY / minimap.rowPitch)
                            const targetIdx = rowItem.index + deltaRows
                            const num = rowItem.modelData.number
                            minimap.draggingRowNum = -1
                            minimap.dragOffsetY = 0
                            if (deltaRows !== 0)
                                minimap.reorderRow(num, targetIdx)
                        }
                    }

                    onCanceled: {
                        if (minimap.draggingRowNum === rowItem.modelData.number) {
                            minimap.draggingRowNum = -1
                            minimap.dragOffsetY = 0
                        }
                    }
                }
            }
        }

        // Expanded Minimap Grid
        Flickable {
            id: expandedScroll

            anchors.fill: parent
            contentHeight: expandedColumn.implicitHeight + minimap.contentPadding * 2
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: contentHeight > height
            opacity: 1.0 - minimap.style.ramp(minimap.collapseProgress, 0.24, 0.56)
            visible: opacity > 0.001

            HoverHandler {
                id: cardHoverHandler
            }

            Column {
                id: expandedColumn

                x: 0
                y: minimap.contentPadding
                width: expandedScroll.width
                spacing: minimap.rowGap

                // Single-monitor: flat workspace list
                Repeater {
                    model: !minimap.isMultiMonitor ? minimap.spatialRows : []
                    delegate: WorkspaceRowDelegate {}
                }

                // Multi-monitor: collapsible Display sections
                Repeater {
                    model: minimap.isMultiMonitor ? minimap.displaySections : []

                    delegate: Column {
                        id: displaySectionCol

                        required property var modelData
                        required property int index

                        width: expandedColumn.width
                        spacing: 6

                        // Thin divider between Display sections
                        Item {
                            visible: displaySectionCol.index > 0
                            width: displaySectionCol.width
                            height: 7

                            Rectangle {
                                x: minimap.contentPadding
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(0, parent.width - minimap.contentPadding * 2)
                                height: 1
                                color: minimap.style.sidebarBorder
                            }
                        }

                        // Monitor header ("Monitor 1 v", "Monitor 2 ^")
                        Item {
                            width: displaySectionCol.width
                            height: 28

                            Rectangle {
                                x: 5
                                width: Math.max(0, parent.width - 10)
                                height: parent.height
                                radius: 8
                                color: displayHdrMouse.containsMouse ? minimap.style.workspaceHover : "transparent"
                            }

                            Text {
                                x: minimap.contentPadding
                                anchors.verticalCenter: parent.verticalCenter
                                text: displaySectionCol.modelData.title
                                color: (displaySectionCol.modelData.expanded || displayHdrMouse.containsMouse)
                                    ? minimap.style.sidebarForeground
                                    : minimap.style.sidebarMuted
                                font.family: minimap.style.bodyFontFamily
                                font.pixelSize: 13
                                font.weight: Font.Medium

                                Behavior on color {
                                    ColorAnimation { duration: minimap.style.controlDuration; easing.type: Easing.OutCubic }
                                }
                            }

                            Image {
                                id: displayChevron
                                anchors.right: parent.right
                                anchors.rightMargin: minimap.contentPadding
                                anchors.verticalCenter: parent.verticalCenter
                                width: 11
                                height: 11
                                source: Qt.resolvedUrl("../Shared/assets/navigation/chevron-down.svg")
                                sourceSize: Qt.size(22, 22)
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: displayChevron
                                source: displayChevron
                                colorization: 1.0
                                colorizationColor: (displaySectionCol.modelData.expanded || displayHdrMouse.containsMouse)
                                    ? minimap.style.sidebarForeground
                                    : minimap.style.sidebarMuted
                                rotation: displaySectionCol.modelData.expanded ? 0 : 180

                                Behavior on rotation {
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                            }

                            MouseArea {
                                id: displayHdrMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: minimap.toggleDisplayExpanded(displaySectionCol.modelData.device, displaySectionCol.modelData.expanded)
                            }
                        }

                        // Display workspace rows
                        Column {
                            width: displaySectionCol.width
                            spacing: minimap.rowGap
                            visible: displaySectionCol.modelData.expanded

                            Repeater {
                                model: displaySectionCol.modelData.expanded ? displaySectionCol.modelData.rows : []
                                delegate: WorkspaceRowDelegate {
                                    rowDevice: displaySectionCol.modelData.device
                                    allowRowReorder: false
                                }
                            }
                        }
                    }
                }

                // Pinned apps divider + circular quick-access dock row
                Item {
                    id: expandedPinnedSection

                    readonly property int slotCount: Math.max(minimap.pinnedAppItems.length, (pinnedRowHover.hovered && minimap.pinnedAppItems.length < 3) ? minimap.pinnedAppItems.length + 1 : minimap.pinnedAppItems.length)
                    readonly property int maxScrollStart: Math.max(0, minimap.pinnedAppItems.length - 3)
                    readonly property int currentScroll: Math.min(maxScrollStart, minimap.pinnedScrollStart)

                    visible: minimap.showPinnedRow
                    width: expandedColumn.width
                    height: 1 + minimap.rowGap + minimap.controlSize

                    HoverHandler {
                        id: pinnedRowHover
                    }

                    // Right-click empty area of pinned row opens Pinned apps settings
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton
                        onClicked: minimap.openPinnedAppsSettings()
                    }

                    // Horizontal wheel scroll when > 3 pinned apps
                    WheelHandler {
                        target: null
                        enabled: expandedPinnedSection.maxScrollStart > 0
                        acceptedDevices: PointerDevice.AllDevices
                        grabPermissions: PointerHandler.CanTakeOverFromAnything
                        onWheel: event => {
                            event.accepted = true
                            const maxStart = expandedPinnedSection.maxScrollStart
                            const dy = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y
                            const dx = event.angleDelta.x !== 0 ? event.angleDelta.x : event.pixelDelta.x
                            const delta = dx !== 0 ? dx : dy
                            if (delta < 0)
                                minimap.pinnedScrollStart = Math.min(maxStart, expandedPinnedSection.currentScroll + 1)
                            else if (delta > 0)
                                minimap.pinnedScrollStart = Math.max(0, expandedPinnedSection.currentScroll - 1)
                        }
                    }

                    Rectangle {
                        x: minimap.contentPadding
                        y: 0
                        width: Math.max(0, parent.width - minimap.contentPadding * 2)
                        height: 1
                        color: minimap.style.sidebarDivider
                    }

                    Item {
                        x: minimap.contentPadding
                        y: 1 + minimap.rowGap
                        width: 3 * minimap.controlSize + 2 * minimap.controlGap
                        height: minimap.controlSize
                        clip: true

                        Item {
                            x: -expandedPinnedSection.currentScroll * minimap.controlPitch
                            width: Math.max(parent.width, expandedPinnedSection.slotCount * minimap.controlPitch - minimap.controlGap)
                            height: parent.height

                            Behavior on x {
                                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                            }

                            Repeater {
                                model: minimap.pinnedAppItems

                                delegate: Item {
                                    id: pinnedSlot

                                    required property var modelData
                                    required property int index

                                    x: index * minimap.controlPitch
                                    width: minimap.controlSize
                                    height: minimap.controlSize

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: width / 2
                                        antialiasing: true
                                        color: pinnedSlotMouse.containsMouse ? minimap.style.workspaceHover : "transparent"

                                        Behavior on color {
                                            ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Image {
                                        anchors.centerIn: parent
                                        width: 20
                                        height: 20
                                        source: pinnedSlot.modelData.icon || ""
                                        sourceSize: Qt.size(40, 40)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                    }

                                    ToolTip.visible: pinnedSlotMouse.containsMouse && (pinnedSlot.modelData.name || "") !== ""
                                    ToolTip.delay: 450
                                    ToolTip.text: pinnedSlot.modelData.name || ""

                                    MouseArea {
                                        id: pinnedSlotMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                        onClicked: mouse => {
                                            if (mouse.button === Qt.LeftButton)
                                                minimap.activatePinnedApp(pinnedSlot.modelData)
                                            else if (mouse.button === Qt.MiddleButton)
                                                appLibrary.launch(pinnedSlot.modelData.id)
                                            else if (mouse.button === Qt.RightButton)
                                                minimap.openPinnedAppsSettings()
                                        }
                                    }
                                }
                            }

                            // Dashed pin configuration slot revealed on hover when < 3 pinned apps
                            Item {
                                readonly property bool pinBtnVisible: pinnedRowHover.hovered && minimap.pinnedAppItems.length < 3
                                x: minimap.pinnedAppItems.length * minimap.controlPitch
                                width: minimap.controlSize
                                height: minimap.controlSize
                                opacity: pinBtnVisible ? 1 : 0
                                scale: pinBtnVisible ? 1 : 0.7
                                visible: opacity > 0.001

                                Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: addPinMouse.containsMouse ? minimap.style.workspaceHover : "transparent"
                                    antialiasing: true
                                }

                                Shape {
                                    anchors.fill: parent
                                    visible: !addPinMouse.containsMouse
                                    preferredRendererType: Shape.CurveRenderer

                                    ShapePath {
                                        strokeWidth: 1.2
                                        strokeColor: minimap.style.workspaceOutline
                                        strokeStyle: ShapePath.DashLine
                                        dashPattern: [3, 3]
                                        fillColor: "transparent"

                                        PathAngleArc {
                                            centerX: minimap.controlSize / 2
                                            centerY: minimap.controlSize / 2
                                            radiusX: minimap.controlSize / 2 - 1
                                            radiusY: minimap.controlSize / 2 - 1
                                            startAngle: 0
                                            sweepAngle: 360
                                        }
                                    }
                                }

                                Image {
                                    id: addPinGlyph
                                    anchors.centerIn: parent
                                    width: 18
                                    height: 18
                                    source: Qt.resolvedUrl("../Shared/assets/navigation/pin.svg")
                                    sourceSize: Qt.size(36, 36)
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: addPinGlyph
                                    source: addPinGlyph
                                    colorization: 1.0
                                    colorizationColor: minimap.style.text
                                    opacity: addPinMouse.containsMouse ? 0.85 : 0.45
                                }

                                ToolTip.visible: addPinMouse.containsMouse
                                ToolTip.delay: 450
                                ToolTip.text: "Configure pinned apps"

                                MouseArea {
                                    id: addPinMouse
                                    anchors.fill: parent
                                    enabled: minimap.pinnedAppItems.length < 3
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: minimap.openPinnedAppsSettings()
                                }
                            }
                        }
                    }
                }
            }
        }

        // Floating dragged app icon pill (purple ring following cursor)
        Item {
            id: draggedWinPill

            visible: minimap.draggingWinData !== null
            x: Math.round(minimap.dragCardX - width / 2)
            y: Math.round(minimap.dragCardY - height / 2)
            width: minimap.controlSize
            height: minimap.controlSize
            z: 50

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: minimap.style.sidebarBackground
                antialiasing: true
            }

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Qt.alpha(minimap.style.accent, 0.25)
                border.width: 1.5
                border.color: minimap.style.accent
                antialiasing: true
            }

            Image {
                anchors.centerIn: parent
                width: 18
                height: 18
                source: (minimap.draggingWinData?.icon ?? "").startsWith("image://icon/")
                    ? minimap.draggingWinData.icon.replace(/\/\d+$/, "/" + allApps.iconRevision)
                    : (minimap.draggingWinData?.icon ?? "")
                sourceSize: Qt.size(36, 36)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
            }
        }

        // Collapsed 48px vertical workspace / window stack
        Flickable {
            id: collapsedScroll

            anchors.fill: parent
            contentHeight: collapsedColumn.implicitHeight + 8
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            opacity: minimap.style.ramp(minimap.collapseProgress, 0.56, 0.88)
            visible: opacity > 0.001

            Column {
                id: collapsedColumn

                x: 0
                y: 4
                width: collapsedScroll.width
                spacing: 6

                Repeater {
                    model: minimap.spatialRows

                    delegate: Item {
                        id: cRow

                        required property var modelData
                        required property int index
                        readonly property var cItems: modelData.items
                        readonly property int visibleApps: Math.min(4, cItems.length)
                        readonly property int cHeight: 40

                        width: collapsedColumn.width
                        height: cHeight

                        // Divider between compact workspace rows
                        Rectangle {
                            visible: cRow.index > 0
                            x: 10
                            y: -3
                            width: parent.width - 20
                            height: 1
                            color: minimap.style.sidebarDivider
                        }

                        Rectangle {
                            x: 4
                            width: parent.width - 8
                            height: parent.height
                            radius: 12
                            color: cRow.modelData.active ? minimap.style.workspaceCollapsedActive
                                : cRowMouse.containsMouse ? minimap.style.workspaceHover : "transparent"
                        }

                        MouseArea {
                            id: cRowMouse
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (minimap.leopardConnected) {
                                    if (mouse.button === Qt.LeftButton)
                                        minimap.switchWorkspace(cRow.modelData.number)
                                    else if (mouse.button === Qt.RightButton)
                                        minimap.openLauncherPopup()
                                    return
                                }
                                if (mouse.button === Qt.MiddleButton) {
                                    if (!cRow.modelData.isPlaceholderRow && vdesktops.desktops.length > 1)
                                        vdesktops.remove(cRow.modelData.number)
                                } else if (mouse.button === Qt.RightButton) {
                                    vdesktops.create()
                                } else if (!cRow.modelData.isPlaceholderRow) {
                                    vdesktops.switchTo(cRow.modelData.number)
                                } else {
                                    minimap.createAndSwitch(cRow.modelData.number)
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                height: 16
                                verticalAlignment: Text.AlignVCenter
                                text: cRow.modelData.number < 10 ? `0${cRow.modelData.number}` : String(cRow.modelData.number)
                                color: minimap.style.sidebarForeground
                                opacity: cRow.modelData.active ? 1.0 : 0.5
                                font.family: minimap.style.monoFontFamily
                                font.pixelSize: 13
                            }

                            // Active workspace status dot
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: cRow.modelData.active
                                width: 5
                                height: 5
                                radius: 2.5
                                color: minimap.style.accent
                                antialiasing: true
                            }

                            // Dim dots when inactive & populated
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 3
                                visible: !cRow.modelData.active && cRow.modelData.populated

                                Repeater {
                                    model: Math.min(3, Math.max(1, cRow.cItems.length))
                                    delegate: Rectangle {
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: minimap.style.text
                                        opacity: 0.45
                                    }
                                }
                            }
                        }

                        // Active row window icons hidden in compact mode (number + status dot only)
                        Flickable {
                            id: cAppScroll
                            visible: false
                            x: 0
                            y: 34
                            width: 0
                            height: 0
                            contentWidth: width
                            contentHeight: cAppCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: false

                            Column {
                                id: cAppCol
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 6

                                Repeater {
                                    model: cRow.cItems
                                    delegate: Item {
                                        id: cWin
                                        required property var modelData
                                        width: minimap.collapsedControlSize
                                        height: minimap.collapsedControlSize

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: width / 2
                                            color: cWin.modelData.active ? Qt.alpha(minimap.style.accent, 0.16)
                                                : cWinMouse.containsMouse ? minimap.style.workspaceHover : "transparent"
                                            border.width: cWin.modelData.active ? 1.5 : 1
                                            border.color: cWin.modelData.active ? minimap.style.accent : minimap.style.workspaceOutline
                                        }

                                        Image {
                                            anchors.centerIn: parent
                                            width: 16
                                            height: 16
                                            visible: !(cWin.modelData.isTerminal)
                                            source: (cWin.modelData.icon ?? "").startsWith("image://icon/")
                                                ? cWin.modelData.icon.replace(/\/\d+$/, "/" + allApps.iconRevision)
                                                : (cWin.modelData.icon ?? "")
                                            sourceSize: Qt.size(32, 32)
                                            fillMode: Image.PreserveAspectFit
                                        }

                                        TerminalIndicator {
                                            anchors.centerIn: parent
                                            visible: !!(cWin.modelData.isTerminal)
                                            scale: 0.84
                                            dotState: cWin.modelData.terminalState || "read"
                                            loaderVariant: minimap.terminalLoaderVariant
                                        }

                                        MouseArea {
                                            id: cWinMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: minimap.activateItem(cWin.modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Compact mode vertical pinned apps list below workspaces
                Column {
                    visible: minimap.showPinnedRow
                    width: collapsedColumn.width
                    spacing: 6

                    Rectangle {
                        x: 10
                        width: parent.width - 20
                        height: 1
                        color: minimap.style.sidebarDivider
                    }

                    Column {
                        width: parent.width
                        spacing: 4

                        Repeater {
                            model: minimap.showPinnedRow ? minimap.pinnedAppItems : []

                            delegate: Item {
                                id: cPinnedItem

                                required property var modelData
                                width: collapsedColumn.width
                                height: 36

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 32
                                    height: 32
                                    radius: 16
                                    antialiasing: true
                                    color: cPinnedMouse.containsMouse ? minimap.style.workspaceHover : "transparent"

                                    Behavior on color {
                                        ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                                    }
                                }

                                Image {
                                    anchors.centerIn: parent
                                    width: 18
                                    height: 18
                                    source: cPinnedItem.modelData.icon || ""
                                    sourceSize: Qt.size(36, 36)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                }

                                ToolTip.visible: cPinnedMouse.containsMouse && (cPinnedItem.modelData.name || "") !== ""
                                ToolTip.delay: 450
                                ToolTip.text: cPinnedItem.modelData.name || ""

                                MouseArea {
                                    id: cPinnedMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.LeftButton)
                                            minimap.activatePinnedApp(cPinnedItem.modelData)
                                        else if (mouse.button === Qt.MiddleButton)
                                            appLibrary.launch(cPinnedItem.modelData.id)
                                        else if (mouse.button === Qt.RightButton)
                                            minimap.openPinnedAppsSettings()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Quick Launcher popup opened by PondOS '+' slot in Minimap
    BackdropPopup {
        id: launcherPopup

        property real reveal: 0
        readonly property var filteredApps: {
            const q = searchField.text.trim().toLowerCase()
            const list = []
            for (const app of appLibrary.apps) {
                if (!q || app.name.toLowerCase().includes(q))
                    list.push(app)
                if (list.length >= 24)
                    break
            }
            return list
        }

        title: "Launch App"
        width: minimap.style.panelWidth
        height: 360
        anchor: minimap
        font: minimap.theme.popup.font
        theme: minimap.theme
        backdropItem: launcherSurface
        enter: NumberAnimation { target: launcherPopup; property: "reveal"; to: 1; duration: minimap.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: launcherPopup; property: "reveal"; to: 0; duration: minimap.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                if ("activePopup" in minimap.bar && minimap.bar.activePopup === "minimap-launcher")
                    minimap.bar.activePopup = ""
            }
        }

        PondPanelSurface {
            id: launcherSurface

            anchors.fill: parent
            style: minimap.style
            opacity: launcherPopup.reveal
            scale: minimap.style.popupClosedScale + launcherPopup.reveal * (1 - minimap.style.popupClosedScale)
            transformOrigin: Item.TopLeft

            Text {
                x: minimap.style.panelPadding
                y: minimap.style.panelPadding
                text: "Apps"
                color: minimap.style.text
                font.family: minimap.style.titleFontFamily
                font.pixelSize: minimap.style.fontSectionTitle
            }

            PondField {
                id: searchField
                x: minimap.style.panelPadding
                y: 56
                style: minimap.style
                showSearchIcon: true
                clearable: true
                placeholderText: "Search installed apps..."
                onAccepted: {
                    if (launcherPopup.filteredApps.length > 0) {
                        appLibrary.launch(launcherPopup.filteredApps[0].id)
                        launcherPopup.close()
                    }
                }
            }

            ListView {
                x: minimap.style.stackInset
                y: 110
                width: parent.width - minimap.style.stackInset * 2
                height: parent.height - 118
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: launcherPopup.filteredApps
                ScrollBar.vertical: ScrollBar {}

                delegate: PondListRow {
                    id: appRow
                    required property var modelData
                    width: ListView.view.width
                    style: minimap.style
                    rowHeight: minimap.style.compactRowHeight
                    rowRadius: minimap.style.stackRowRadius
                    onClicked: {
                        appLibrary.launch(appRow.modelData.id)
                        launcherPopup.close()
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: minimap.style.spaceMd
                        anchors.rightMargin: minimap.style.spaceMd
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            source: appRow.modelData.icon.replace(/\/\d+$/, "/" + appLibrary.iconRevision)
                            sourceSize: Qt.size(40, 40)
                            fillMode: Image.PreserveAspectFit
                        }

                        Text {
                            Layout.fillWidth: true
                            text: appRow.modelData.name
                            elide: Text.ElideRight
                            color: minimap.style.text
                            font.family: minimap.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: minimap.style.fontBody
                        }
                    }
                }
            }
        }
    }
}

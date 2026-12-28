import QtQuick
import Yasb
import Yasb.Bar
import "../widgets/PondShared"
import "../widgets/PondShared/WinAccent"
import "../widgets/PondCustomComponents"

// PondOS floating card-stack sidebar layout for YASB 3.0.
// Supports dynamic expanded (156px) <-> compact (48px) mode backed by config.yaml thickness.
Bar {
    id: pondBar

    readonly property PondData pondData: PondData {}

    function readConfiguredCollapsed(): bool {
        const raw = FileStore.read(FileStore.resolve("config.yaml"))
        const m = raw ? raw.match(/^\s*thickness:\s*(\d+)/m) : null
        return m ? Number(m[1]) <= 64 : false
    }

    function readSavedWindScheme(): string {
        const raw = pondData.read("pond-wind-mode.txt")
        const m = raw ? raw.trim().toLowerCase() : ""
        if (m === "auto" || m === "dark" || m === "light")
            return m
        return "auto"
    }

    function effectiveWindTheme(scheme: string): string {
        if (scheme === "light")
            return "wind-light"
        if (scheme === "dark")
            return "wind"
        return winTheme.dark ? "wind" : "wind-light"
    }

    function readSavedPondTheme(): string {
        const raw = pondData.read("pond-theme.txt")
        const key = raw ? raw.trim().toLowerCase() : ""
        if (key === "wind" || key === "wind-light")
            return effectiveWindTheme(readSavedWindScheme())
        if (["north", "hazel", "wisteria", "daylight", "unthemed"].includes(key))
            return key
        const cfg = FileStore.read(FileStore.resolve("config.yaml"))
        const m = cfg ? cfg.match(/^\s*theme:\s*(\S+)/m) : null
        const cfgTheme = m ? m[1].trim().toLowerCase() : ""
        if (cfgTheme === "wind" || cfgTheme === "wind-light")
            return effectiveWindTheme(readSavedWindScheme())
        if (["north", "hazel", "wisteria", "daylight", "unthemed"].includes(cfgTheme))
            return cfgTheme
        return "north"
    }

    signal hotkeyToggleRequested(string actionId)
    signal settingsPageRequested(string page)
    signal customComponentEditRequested(string instanceId)
    signal customPopupRequested(string popupKind, var anchorItem)

    function requestSettingsPage(page: string) {
        settingsPageRequested(page)
    }

    function requestEditCustomComponent(instanceId: string) {
        customComponentEditRequested(instanceId)
    }

    function requestCustomPopup(popupKind: string, anchorItem: var) {
        if (!popupKind)
            return
        customPopupRequested(popupKind, anchorItem)
    }

    property bool animReady: false
    property bool collapsed: readConfiguredCollapsed()
    property real collapseProgress: collapsed ? 1 : 0
    property string activePopup: ""
    property string windColorScheme: readSavedWindScheme()
    property string activePondTheme: readSavedPondTheme()
    property bool sawLowBatteryBlurLoss: false

    WindowsTheme {
        id: winTheme
        onDarkChanged: {
            if ((pondBar.activePondTheme === "wind" || pondBar.activePondTheme === "wind-light")
                && pondBar.windColorScheme === "auto") {
                pondBar.activePondTheme = pondBar.effectiveWindTheme("auto")
            }
            pondBar.refreshWindowsAccent()
        }
    }

    Process {
        id: winAccentProc
        format: "json"
        command: [
            "powershell.exe", "-NoProfile", "-WindowStyle", "Hidden", "-Command",
            "try { $b=(Get-ItemProperty 'HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\Accent' -Name AccentPalette -ErrorAction Stop).AccentPalette; $h={param($idx) '#{0:X2}{1:X2}{2:X2}' -f $b[$idx*4],$b[$idx*4+1],$b[$idx*4+2]}; @{ dark=(& $h 1); base=(& $h 3); light=(& $h 4) } | ConvertTo-Json -Compress } catch { '{\"dark\":\"#94B5AF\",\"base\":\"#486860\",\"light\":\"#3D5A52\"}' }"
        ]
        onFinished: {
            const d = winAccentProc.data
            if (d && d.dark && d.light) {
                WinAccentState.accentDark = d.dark
                WinAccentState.accentLight = d.light
                WinAccentState.accentBase = d.base || d.light
            }
        }
    }

    function refreshWindowsAccent() {
        if (!winAccentProc.running)
            winAccentProc.run()
    }

    Timer {
        interval: 6000
        running: pondBar.activePondTheme === "wind" || pondBar.activePondTheme === "wind-light"
        repeat: true
        onTriggered: pondBar.refreshWindowsAccent()
    }
    property bool recordingKeybind: false

    readonly property var defaultKeybinds: ({
        settings: "",
        systray: "",
        appearance: "",
        wallpaper: "",
        keybinds: "",
        information: "",
        audio: "",
        wifi: "",
        bluetooth: "",
        collapse: "",
        clock: "",
        battery: "",
        weather: "",
        notifications: "",
        obs: "",
        obsRecord: "",
        obsStream: "",
        gpu: "",
        todo: ""
    })
    property var keybinds: readSavedKeybinds()

    function readSavedKeybinds(): var {
        const result = Object.assign({}, defaultKeybinds)
        const raw = pondData.read("pond-keybinds.json")
        if (raw && raw.trim().length > 0) {
            try {
                const parsed = JSON.parse(raw)
                if (parsed && typeof parsed === "object") {
                    for (const k in defaultKeybinds) {
                        if (k in parsed && typeof parsed[k] === "string")
                            result[k] = parsed[k].trim().toLowerCase()
                    }
                }
            } catch (e) {}
        }
        return result
    }

    function saveKeybindsToDisk(kb: var) {
        pondData.write("pond-keybinds.json", JSON.stringify(kb))
    }

    function setKeybind(actionId: string, combo: string) {
        if (!(actionId in defaultKeybinds))
            return
        const next = Object.assign({}, keybinds)
        next[actionId] = (combo || "").trim().toLowerCase()
        keybinds = next
        saveKeybindsToDisk(next)
    }

    function resetKeybinds() {
        const next = Object.assign({}, defaultKeybinds)
        keybinds = next
        saveKeybindsToDisk(next)
    }

    // Clock format state (12h vs 24h persisted to pond-clock.json)
    property bool clockHour24: readSavedClockHour24()

    function readSavedClockHour24(): bool {
        const raw = pondData.read("pond-clock.json")
        if (raw && raw.trim().length > 0) {
            try {
                const parsed = JSON.parse(raw)
                if (parsed && typeof parsed === "object" && "hour24" in parsed)
                    return !!parsed.hour24
            } catch (e) {}
        }
        return false
    }

    function setClockHour24(enabled: bool) {
        const next = !!enabled
        if (clockHour24 !== next) {
            clockHour24 = next
            pondData.write("pond-clock.json", JSON.stringify({ hour24: next }))
        }
        // Keep Clock essential component config in sync
        const clk = findCustomComponentByType("widget:PondClock")
        if (clk && (!clk.config || !!clk.config.hour24 !== next)) {
            const merged = Object.assign({}, clk.config || ({}), { hour24: next })
            updateCustomComponent(clk.id, merged)
        }
    }

    // Minimap Pinned Apps state (persisted to pond-pinned-apps.json)
    property bool pinnedAppsEnabled: readPinnedAppsState().enabled
    property var pinnedApps: readPinnedAppsState().apps

    function readPinnedAppsState(): var {
        const raw = pondData.read("pond-pinned-apps.json")
        if (raw && raw.trim().length > 0) {
            try {
                const parsed = JSON.parse(raw)
                if (parsed && typeof parsed === "object") {
                    const en = ("enabled" in parsed) ? !!parsed.enabled : true
                    const list = Array.isArray(parsed.apps)
                        ? parsed.apps.filter(a => a && typeof a === "object" && typeof a.id === "string" && a.id.length > 0)
                        : []
                    return { enabled: en, apps: list }
                }
            } catch (e) {}
        }
        return { enabled: true, apps: [] }
    }

    function savePinnedAppsState() {
        pondData.write("pond-pinned-apps.json", JSON.stringify({
            enabled: pinnedAppsEnabled,
            apps: pinnedApps
        }))
    }

    function setPinnedAppsEnabled(enabled: bool) {
        const next = !!enabled
        if (pinnedAppsEnabled !== next) {
            pinnedAppsEnabled = next
            savePinnedAppsState()
        }
        // Keep Minimap essential component config in sync
        const mini = findCustomComponentByType("widget:PondMinimap")
        if (mini && (!mini.config || (mini.config.pinnedAppsEnabled !== false) !== next)) {
            const merged = Object.assign({}, mini.config || ({}), { pinnedAppsEnabled: next })
            updateCustomComponent(mini.id, merged)
        }
    }

    function isAppPinned(appId: string): bool {
        if (!appId)
            return false
        for (let i = 0; i < pinnedApps.length; i++) {
            if (pinnedApps[i] && pinnedApps[i].id === appId)
                return true
        }
        return false
    }

    function togglePinnedApp(appObj: var) {
        if (!appObj || !appObj.id)
            return
        const idx = pinnedApps.findIndex(a => a && a.id === appObj.id)
        const next = pinnedApps.slice()
        if (idx >= 0) {
            next.splice(idx, 1)
        } else {
            next.push({
                id: String(appObj.id),
                name: String(appObj.name || ""),
                target: String(appObj.target || ""),
                arguments: String(appObj.arguments || ""),
                kind: String(appObj.kind || "")
            })
        }
        pinnedApps = next
        savePinnedAppsState()
    }

    function unpinPinnedApp(appId: string) {
        if (!appId)
            return
        const next = pinnedApps.filter(a => a && a.id !== appId)
        if (next.length === pinnedApps.length)
            return
        pinnedApps = next
        savePinnedAppsState()
    }

    function _loadCatalog() {
        const comp = Qt.createComponent(Qt.resolvedUrl("../widgets/PondCustomComponents/CustomCatalog.qml?rev=20261225_01"))
        if (comp.status === Component.Ready)
            return comp.createObject(pondBar)
        return fallbackCatalog
    }

    CustomCatalog {
        id: fallbackCatalog
    }

    readonly property var customCatalog: _loadCatalog()

    function isEssentialType(t: string): bool {
        if (customCatalog && ("isEssentialWidget" in customCatalog))
            return customCatalog.isEssentialWidget(t)
        return t === "widget:PondClock" || t === "widget:PondMinimap" || t === "widget:PondMedia"
            || t === "widget:PondNotifications" || t === "widget:PondControls"
    }

    // --- Unified Sidebar Components (Essentials + Clocks/Utility/Widgets, interleaved real-time layout, 0ms YASB reload) ---
    property bool sidebarEditMode: false
    onSidebarEditModeChanged: scheduleCustomLayout()
    property bool _needsMigrationSave: false
    property var customComponents: readCustomComponents()
    readonly property var nonEssentialCustomComponents: (customComponents || []).filter(it => it && !pondBar.isEssentialType(it.type))
    property var essentialConfigMap: _buildEssentialMap(customComponents)
    property var customItemPositions: ({})
    property var customRenderedPositions: ({})
    property real customPlaceholderY: -999
    property int customShiftTick: 0
    property var _wiredEssentialWidgets: []
    property string _lastOrderSignature: ""
    property bool _layoutQueued: false

    property bool customDragActive: false
    property string customDragMovingId: ""
    property string customDragType: ""
    property var customDragConfig: ({})
    property string customDragSlot: ""
    property int customDragIndex: -1
    property real customDragHeight: 0

    readonly property bool customNeedsFastSweep: {
        const list = customComponents || []
        for (let i = 0; i < list.length; i++) {
            const it = list[i]
            if (it && it.config && it.config.movement === "sweep")
                return true
        }
        return false
    }

    PondStyle {
        id: barPondStyle
        theme: pondBar.theme
        overrideName: pondBar.activePondTheme
    }

    CustomTelemetry {
        id: barCustomTelemetry
        fastSweep: pondBar.customNeedsFastSweep
    }

    function _buildEssentialMap(list: var): var {
        const map = ({})
        const defs = ["PondClock", "PondMinimap", "PondMedia", "PondNotifications", "PondControls"]
        for (let i = 0; i < defs.length; i++) {
            const wName = defs[i]
            const wType = "widget:" + wName
            const baseCfg = customCatalog.cloneConfig(wType, {})
            map[wName] = { present: false, id: "ess_" + wName, config: baseCfg }
        }
        const items = list || []
        for (let i = 0; i < items.length; i++) {
            const it = items[i]
            if (!it || !pondBar.isEssentialType(it.type))
                continue
            const wName = customCatalog.nativeWidgetName(it.type)
            map[wName] = {
                present: true,
                id: it.id,
                slot: it.slot || "top",
                config: customCatalog.cloneConfig(it.type, it.config)
            }
        }
        return map
    }

    function essentialState(wName: string): var {
        const m = essentialConfigMap
        if (m && (wName in m))
            return m[wName]
        return { present: true, id: "ess_" + wName, config: ({}) }
    }

    function _findEssentialWidgetInfo(wName: string): var {
        if (!wName)
            return null
        for (let s = 0; s < slots.length; s++) {
            const slot = slots[s]
            if (!slot || !slot.content)
                continue
            const kids = slot.content.children
            for (let i = 0; i < kids.length; i++) {
                const l = kids[i]
                if (!l || !("modelData" in l) || !l.modelData || l.modelData.name !== wName)
                    continue
                return { loader: l, slot: slot, widget: l.item }
            }
        }
        return null
    }

    function _customItemHeight(type: string, cfg: var): real {
        const tpl = customCatalog.getTemplate(type)
        const resolved = customCatalog.cloneConfig(type, cfg)
        const expH = tpl ? tpl.expandedHeight : 96
        const compH = (resolved.showInCompact !== false) ? (tpl ? tpl.compactHeight : 48) : 0
        const hp = barPondStyle.collapseHeight(pondBar.collapseProgress)
        return barPondStyle.lerp(expH, compH, hp)
    }

    function _liveCustomHeight(it: var): real {
        if (!it)
            return 0
        if (pondBar.isEssentialType(it.type)) {
            const wName = customCatalog.nativeWidgetName(it.type)
            const info = _findEssentialWidgetInfo(wName)
            if (info && info.widget) {
                if (("isEnabledOnBar" in info.widget) && !info.widget.isEnabledOnBar)
                    return 0
                const h = info.widget.implicitHeight > 0.5 ? info.widget.implicitHeight : info.widget.height
                if (h <= 0.5)
                    return 0
                return h
            }
            return _customItemHeight(it.type, it.config)
        }
        for (let i = 0; i < customCompRepeater.count; i++) {
            const del = customCompRepeater.itemAt(i)
            if (del && del.instanceId === it.id)
                return Math.max(0, del.targetHeight)
        }
        if (customCatalog.isNativeWidget(it.type)) {
            const tpl = customCatalog.getTemplate(it.type)
            if (tpl && tpl.autoHide && !sidebarEditMode)
                return 0
        }
        return _customItemHeight(it.type, it.config)
    }

    function findCustomComponentByType(type: string): var {
        const list = customComponents || []
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].type === type)
                return list[i]
        }
        return null
    }

    function _normalizeSidebarItems(rawList: var): var {
        const topList = []
        const botList = []
        for (let i = 0; i < rawList.length; i++) {
            const it = rawList[i]
            if (!it || typeof it !== "object" || typeof it.type !== "string")
                continue
            if (it.type === "widget:PondSystem" || it.type === "widget:PondGpu")
                continue
            const slot = (it.slot === "bottom") ? "bottom" : "top"
            const entry = {
                id: String(it.id || (`cc_${Date.now()}_${i}`)),
                type: it.type,
                slot: slot,
                index: 0,
                config: customCatalog.cloneConfig(it.type, it.config)
            }
            if (slot === "bottom")
                botList.push(entry)
            else
                topList.push(entry)
        }
        for (let i = 0; i < topList.length; i++) topList[i].index = i
        for (let i = 0; i < botList.length; i++) botList[i].index = i
        return topList.concat(botList)
    }

    function readCustomComponents(): var {
        let existingItems = []
        let alreadySeeded = false
        const raw = pondData.read("pond-custom-components.json")
        if (raw && raw.trim().length > 0) {
            try {
                const parsed = JSON.parse(raw)
                if (parsed && typeof parsed === "object") {
                    alreadySeeded = parsed.essentialsSeeded === true
                    if (Array.isArray(parsed.items)) {
                        existingItems = parsed.items.filter(it => it && typeof it === "object" && typeof it.id === "string" && typeof it.type === "string" && it.type !== "widget:PondSystem" && it.type !== "widget:PondGpu")
                    }
                }
            } catch (e) {}
        }

        if (alreadySeeded)
            return _normalizeSidebarItems(existingItems)

        // One-time seamless migration: preserve legacy custom items interleaved around the 5 default Essentials
        const topCustom = existingItems.filter(it => (it.slot || "top") === "top")
        const botCustom = existingItems.filter(it => it.slot === "bottom")
        const topDefaults = ["PondClock", "PondMinimap", "PondMedia", "PondNotifications"]
        const botDefaults = ["PondControls"]

        const topOut = []
        for (let idx = 0; idx <= topDefaults.length; idx++) {
            for (let c = 0; c < topCustom.length; c++) {
                const ci = topCustom[c]
                const clamped = Math.max(0, Math.min(topDefaults.length, ci.index || 0))
                if (clamped === idx)
                    topOut.push(ci)
            }
            if (idx < topDefaults.length) {
                const wName = topDefaults[idx]
                const overrides = wName === "PondClock" ? { hour24: clockHour24 }
                    : (wName === "PondMinimap" ? { pinnedAppsEnabled: pinnedAppsEnabled } : ({}))
                topOut.push({
                    id: "ess_" + wName,
                    type: "widget:" + wName,
                    slot: "top",
                    index: 0,
                    config: customCatalog.cloneConfig("widget:" + wName, overrides)
                })
            }
        }

        const botOut = []
        for (let idx = 0; idx <= botDefaults.length; idx++) {
            for (let c = 0; c < botCustom.length; c++) {
                const ci = botCustom[c]
                const clamped = Math.max(0, Math.min(botDefaults.length, ci.index || 0))
                if (clamped === idx)
                    botOut.push(ci)
            }
            if (idx < botDefaults.length) {
                const wName = botDefaults[idx]
                botOut.push({
                    id: "ess_" + wName,
                    type: "widget:" + wName,
                    slot: "bottom",
                    index: 0,
                    config: customCatalog.cloneConfig("widget:" + wName, {})
                })
            }
        }

        _needsMigrationSave = true
        return _normalizeSidebarItems(topOut.concat(botOut))
    }

    function saveCustomComponents() {
        pondData.write("pond-custom-components.json", JSON.stringify({ essentialsSeeded: true, items: customComponents }))
    }

    function addCustomComponent(type: string, cfg: var, slotName: string, insertIndex: int): string {
        // Native Pond widgets (Essentials & Widgets) are singletons on the sidebar: move if already placed
        if (customCatalog.isNativeWidget(type)) {
            const existing = findCustomComponentByType(type)
            if (existing) {
                if (cfg && typeof cfg === "object")
                    updateCustomComponent(existing.id, cfg)
                moveCustomComponent(existing.id, slotName, insertIndex)
                return existing.id
            }
        }
        const id = pondBar.isEssentialType(type)
            ? ("ess_" + customCatalog.nativeWidgetName(type))
            : `cc_${Date.now()}_${Math.floor(Math.random() * 10000)}`
        const targetSlot = (slotName === "bottom") ? "bottom" : "top"
        const resolvedCfg = customCatalog.cloneConfig(type, cfg)
        const list = customComponents || []
        const topList = list.filter(it => it && (it.slot || "top") === "top")
        const botList = list.filter(it => it && it.slot === "bottom")
        const newItem = { id: id, type: type, slot: targetSlot, index: 0, config: resolvedCfg }
        if (targetSlot === "bottom") {
            const idx = Math.max(0, Math.min(botList.length, insertIndex))
            botList.splice(idx, 0, newItem)
        } else {
            const idx = Math.max(0, Math.min(topList.length, insertIndex))
            topList.splice(idx, 0, newItem)
        }
        customComponents = _normalizeSidebarItems(topList.concat(botList))
        essentialConfigMap = _buildEssentialMap(customComponents)
        if (type === "widget:PondClock" && ("hour24" in resolvedCfg))
            setClockHour24(!!resolvedCfg.hour24)
        else if (type === "widget:PondMinimap" && ("pinnedAppsEnabled" in resolvedCfg))
            setPinnedAppsEnabled(!!resolvedCfg.pinnedAppsEnabled)
        saveCustomComponents()
        scheduleCustomLayout()
        return id
    }

    function updateCustomComponent(instanceId: string, newCfg: var) {
        const list = customComponents || []
        const next = []
        let changed = false
        let updatedType = ""
        let mergedCfg = ({})
        for (let i = 0; i < list.length; i++) {
            const it = list[i]
            if (it && it.id === instanceId) {
                mergedCfg = customCatalog.cloneConfig(it.type, newCfg)
                updatedType = it.type
                next.push({
                    id: it.id,
                    type: it.type,
                    slot: it.slot,
                    index: it.index,
                    config: mergedCfg
                })
                changed = true
            } else {
                next.push(it)
            }
        }
        if (changed) {
            customComponents = next
            essentialConfigMap = _buildEssentialMap(next)
            if (updatedType === "widget:PondClock" && ("hour24" in mergedCfg)) {
                if (clockHour24 !== !!mergedCfg.hour24)
                    setClockHour24(!!mergedCfg.hour24)
            } else if (updatedType === "widget:PondMinimap" && ("pinnedAppsEnabled" in mergedCfg)) {
                if (pinnedAppsEnabled !== !!mergedCfg.pinnedAppsEnabled)
                    setPinnedAppsEnabled(!!mergedCfg.pinnedAppsEnabled)
            }
            saveCustomComponents()
            scheduleCustomLayout()
        }
    }

    function removeCustomComponent(instanceId: string) {
        const list = customComponents || []
        const next = list.filter(it => it && it.id !== instanceId)
        if (next.length === list.length)
            return
        customComponents = _normalizeSidebarItems(next)
        essentialConfigMap = _buildEssentialMap(customComponents)
        saveCustomComponents()
        scheduleCustomLayout()
    }

    function findCustomComponent(instanceId: string): var {
        const list = customComponents || []
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === instanceId)
                return list[i]
        }
        return null
    }

    property var _refreshedEssentialLoaders: []

    function _wireEssentialWidgets() {
        const defs = ["PondClock", "PondMinimap", "PondMedia", "PondNotifications", "PondControls"]
        // Prune dead references
        const kept = []
        for (let i = 0; i < _wiredEssentialWidgets.length; i++) {
            if (_wiredEssentialWidgets[i])
                kept.push(_wiredEssentialWidgets[i])
        }
        _wiredEssentialWidgets = kept

        for (let d = 0; d < defs.length; d++) {
            const wName = defs[d]
            const info = _findEssentialWidgetInfo(wName)
            if (!info || !info.loader || !info.widget)
                continue
            // Bust stale Qt cache if hot-reloading pond.qml over an older widget build
            const needsRefresh = !("isEnabledOnBar" in info.widget) || (wName === "PondClock" && !("customPopupReady" in info.widget))
            if (needsRefresh && _refreshedEssentialLoaders.indexOf(wName) < 0 && info.loader.modelData && info.loader.modelData.url) {
                _refreshedEssentialLoaders = _refreshedEssentialLoaders.concat([wName])
                const rawUrl = String(info.loader.modelData.url).split("?")[0]
                info.loader.setSource(rawUrl + "?rev=20261222_04", { bar: pondBar })
                info.widget = info.loader.item
                if (!info.widget) {
                    Qt.callLater(pondBar._wireEssentialWidgets)
                    continue
                }
            }
            info.loader.clip = false
            if (_wiredEssentialWidgets.indexOf(info.widget) >= 0)
                continue
            _wiredEssentialWidgets.push(info.widget)
            info.widget.heightChanged.connect(pondBar.scheduleCustomLayout)
            info.widget.visibleChanged.connect(pondBar.scheduleCustomLayout)
            const essId = "ess_" + wName
            const slotRef = info.slot
            const loaderRef = info.loader
            info.widget.y = Qt.binding(() => {
                const posMap = pondBar.customRenderedPositions
                const targetBarY = (posMap && (essId in posMap)) ? posMap[essId] : 0
                const originY = slotRef ? (slotRef.y + (slotRef.content ? slotRef.content.y : 0)) : 0
                const loaderY = loaderRef ? loaderRef.y : 0
                return targetBarY - originY - loaderY
            })
        }
    }

    Timer {
        id: shiftAnimTimer
        interval: 16
        repeat: true
        onTriggered: {
            const targetMap = pondBar.customItemPositions || ({})
            const curMap = Object.assign({}, pondBar.customRenderedPositions || ({}))
            let anyMoving = false
            for (const id in targetMap) {
                const ty = targetMap[id]
                const cy = (id in curMap) ? curMap[id] : ty
                const diff = ty - cy
                if (Math.abs(diff) <= 0.5) {
                    curMap[id] = ty
                } else {
                    curMap[id] = cy + diff * 0.34
                    anyMoving = true
                }
            }
            pondBar.customRenderedPositions = curMap
            pondBar.customShiftTick++
            if (!anyMoving) {
                pondBar.customRenderedPositions = Object.assign({}, targetMap)
                shiftAnimTimer.stop()
            }
        }
    }

    function moveCustomComponent(instanceId: string, slotName: string, insertIndex: int) {
        const list = customComponents || []
        const topList = []
        const botList = []
        let target = null
        for (let i = 0; i < list.length; i++) {
            const it = list[i]
            if (!it) continue
            if (it.id === instanceId) {
                target = it
            } else if ((it.slot || "top") === "bottom") {
                botList.push(it)
            } else {
                topList.push(it)
            }
        }
        if (!target)
            return
        const targetSlot = (slotName === "bottom") ? "bottom" : "top"
        const movedItem = {
            id: target.id,
            type: target.type,
            slot: targetSlot,
            index: 0,
            config: target.config || customCatalog.cloneConfig(target.type, {})
        }
        if (targetSlot === "bottom") {
            const idx = Math.max(0, Math.min(botList.length, insertIndex))
            botList.splice(idx, 0, movedItem)
        } else {
            const idx = Math.max(0, Math.min(topList.length, insertIndex))
            topList.splice(idx, 0, movedItem)
        }
        customComponents = _normalizeSidebarItems(topList.concat(botList))
        essentialConfigMap = _buildEssentialMap(customComponents)
        saveCustomComponents()
        scheduleCustomLayout()
    }

    function _visibleDragList(slotName: string, movingId: string): var {
        const list = customComponents || []
        const out = []
        for (let i = 0; i < list.length; i++) {
            const it = list[i]
            if (!it || it.id === movingId || (it.slot || "top") !== slotName)
                continue
            out.push(it)
        }
        return out
    }

    function updateCustomDragPosition(globalX: real, globalY: real, type: string, cfg: var, movingId: string) {
        const pt = pondBar.mapFromGlobal(globalX, globalY)
        const movingObj = movingId ? findCustomComponent(movingId) : null
        const dragH = movingObj ? Math.max(36, _liveCustomHeight(movingObj)) : _customItemHeight(type, cfg)
        customDragActive = true
        customDragMovingId = movingId || ""
        customDragType = type
        customDragConfig = cfg || ({})
        customDragHeight = dragH

        // Hit-test horizontal zone around sidebar
        if (pt.x < -36 || pt.x > pondBar.width + 56) {
            if (customDragSlot !== "" || customDragIndex !== -1) {
                customDragSlot = ""
                customDragIndex = -1
                recomputeCustomLayout()
            }
            return
        }

        const topItems = _visibleDragList("top", movingId)
        const botItems = _visibleDragList("bottom", movingId)

        let botTotalH = 0
        for (let i = 0; i < botItems.length; i++) {
            const ch = _liveCustomHeight(botItems[i])
            if (ch > 0.5)
                botTotalH += ch + spacing
        }
        if (botTotalH > 0)
            botTotalH = Math.max(0, botTotalH - spacing)

        const botStartY = pondBar.height - botTotalH
        const bottomThresholdY = botItems.length > 0 ? (botStartY - 36) : (pondBar.height - 96)

        let chosenSlot = "top"
        let chosenIdx = topItems.length

        if (pt.y >= bottomThresholdY) {
            chosenSlot = "bottom"
            chosenIdx = botItems.length
            let accY = botStartY
            for (let i = 0; i < botItems.length; i++) {
                const h = _liveCustomHeight(botItems[i])
                if (h > 0.5) {
                    const midY = accY + h * 0.5
                    if (pt.y < midY) {
                        chosenIdx = i
                        break
                    }
                    accY += h + spacing
                }
            }
        } else {
            chosenSlot = "top"
            chosenIdx = topItems.length
            let accY = 0
            for (let i = 0; i < topItems.length; i++) {
                const h = _liveCustomHeight(topItems[i])
                if (h > 0.5) {
                    const midY = accY + h * 0.5
                    if (pt.y < midY) {
                        chosenIdx = i
                        break
                    }
                    accY += h + spacing
                }
            }
        }

        if (customDragSlot !== chosenSlot || customDragIndex !== chosenIdx) {
            customDragSlot = chosenSlot
            customDragIndex = chosenIdx
            recomputeCustomLayout()
        } else if (customDragMovingId !== "") {
            recomputeCustomLayout()
        }
    }

    function commitCustomDrag(): string {
        let resultId = ""
        if (customDragActive && customDragSlot !== "" && customDragIndex >= 0 && customDragType !== "") {
            if (customDragMovingId !== "") {
                moveCustomComponent(customDragMovingId, customDragSlot, customDragIndex)
                resultId = customDragMovingId
            } else {
                resultId = addCustomComponent(customDragType, customDragConfig, customDragSlot, customDragIndex)
            }
        }
        endCustomDrag()
        return resultId
    }

    function endCustomDrag() {
        if (!customDragActive && customDragSlot === "" && customDragIndex === -1 && customDragMovingId === "")
            return
        customDragActive = false
        customDragMovingId = ""
        customDragType = ""
        customDragConfig = ({})
        customDragSlot = ""
        customDragIndex = -1
        customDragHeight = 0
        recomputeCustomLayout()
    }

    function _runQueuedLayout() {
        _layoutQueued = false
        recomputeCustomLayout()
    }

    function scheduleCustomLayout() {
        if (_layoutQueued)
            return
        _layoutQueued = true
        Qt.callLater(_runQueuedLayout)
    }

    function recomputeCustomLayout() {
        if (leftSlot) {
            leftSlot.clip = false
            if (leftSlot.content) leftSlot.content.clip = false
        }
        if (rightSlot) {
            rightSlot.clip = false
            if (rightSlot.content) rightSlot.content.clip = false
        }

        _wireEssentialWidgets()

        const list = customComponents || []
        const topItems = []
        const botItems = []
        for (let i = 0; i < list.length; i++) {
            const it = list[i]
            if (!it || it.id === customDragMovingId)
                continue
            if ((it.slot || "top") === "bottom")
                botItems.push(it)
            else
                topItems.push(it)
        }

        const posMap = ({})
        let phY = -999

        // --- TOP SECTION (top-down from y = 0) ---
        let curY = 0
        for (let idx = 0; idx <= topItems.length; idx++) {
            if (customDragActive && customDragSlot === "top" && Math.max(0, Math.min(topItems.length, customDragIndex)) === idx) {
                phY = curY
                if (customDragHeight > 0.5)
                    curY += customDragHeight + spacing
            }
            if (idx < topItems.length) {
                const it = topItems[idx]
                const ch = _liveCustomHeight(it)
                posMap[it.id] = curY
                if (ch > 0.5)
                    curY += ch + spacing
            }
        }

        // --- BOTTOM SECTION (bottom-up so bottom stack stays anchored to bar bottom) ---
        let botEdgeY = pondBar.height
        for (let idx = botItems.length; idx >= 0; idx--) {
            if (customDragActive && customDragSlot === "bottom" && Math.max(0, Math.min(botItems.length, customDragIndex)) === idx) {
                if (customDragHeight > 0.5) {
                    botEdgeY -= customDragHeight
                    phY = botEdgeY
                    botEdgeY -= spacing
                }
            }
            if (idx > 0) {
                const it = botItems[idx - 1]
                const ch = _liveCustomHeight(it)
                if (ch > 0.5) {
                    botEdgeY -= ch
                    posMap[it.id] = botEdgeY
                    botEdgeY -= spacing
                } else {
                    posMap[it.id] = botEdgeY
                }
            }
        }

        const dragKey = customDragActive ? `${customDragSlot}:${customDragIndex}:${customDragMovingId}` : ""
        const orderSig = topItems.map(x => x.id).join(",") + "|" + botItems.map(x => x.id).join(",") + "|" + dragKey

        customPlaceholderY = phY
        customItemPositions = posMap

        if (!animReady) {
            _lastOrderSignature = orderSig
            customRenderedPositions = Object.assign({}, posMap)
        } else if (orderSig !== _lastOrderSignature) {
            _lastOrderSignature = orderSig
            const seed = Object.assign({}, customRenderedPositions || ({}))
            for (const id in posMap) {
                if (!(id in seed))
                    seed[id] = (phY >= 0 ? phY : posMap[id])
            }
            customRenderedPositions = seed
            shiftAnimTimer.start()
        } else if (!shiftAnimTimer.running) {
            customRenderedPositions = Object.assign({}, posMap)
        }

        customShiftTick++
    }

    onHeightChanged: scheduleCustomLayout()
    onCollapseProgressChanged: recomputeCustomLayout()
    onCustomComponentsChanged: {
        essentialConfigMap = _buildEssentialMap(customComponents)
        scheduleCustomLayout()
    }

    Connections {
        target: pondBar.leftSlot && pondBar.leftSlot.content ? pondBar.leftSlot.content : null
        ignoreUnknownSignals: true
        function onHeightChanged() { pondBar.scheduleCustomLayout() }
        function onChildrenChanged() { Qt.callLater(pondBar._wireEssentialWidgets); pondBar.scheduleCustomLayout() }
    }

    Connections {
        target: pondBar.rightSlot && pondBar.rightSlot.content ? pondBar.rightSlot.content : null
        ignoreUnknownSignals: true
        function onHeightChanged() { pondBar.scheduleCustomLayout() }
        function onChildrenChanged() { Qt.callLater(pondBar._wireEssentialWidgets); pondBar.scheduleCustomLayout() }
    }

    // Live Custom Sidebar Components & Drag Drop Placeholder Layer
    Item {
        id: customOverlayLayer
        anchors.fill: parent
        z: 5

        // Animated drop slot placeholder (opens smoothly when dragging over sidebar)
        Rectangle {
            id: customDropPlaceholder
            x: 0
            y: pondBar.customPlaceholderY
            width: pondBar.cardWidth
            height: pondBar.customDragHeight
            radius: barPondStyle.lerp(barPondStyle.cardExpandedRadius, barPondStyle.cardRadius, barPondStyle.collapseWidth(pondBar.collapseProgress))
            visible: pondBar.customDragActive && pondBar.customDragSlot !== "" && pondBar.customDragIndex >= 0 && pondBar.customPlaceholderY >= -4
            color: Qt.rgba(0.18, 0.20, 0.21, 0.55)
            border.width: 1.5
            border.color: Qt.alpha(barPondStyle.accent, 0.72)
            antialiasing: true

            Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }

        Repeater {
            id: customCompRepeater
            model: pondBar.nonEssentialCustomComponents

            delegate: Item {
                id: ccDelegate
                required property var modelData
                readonly property real targetY: (pondBar.customRenderedPositions && (modelData.id in pondBar.customRenderedPositions))
                    ? pondBar.customRenderedPositions[modelData.id]
                    : ((pondBar.customItemPositions && (modelData.id in pondBar.customItemPositions))
                        ? pondBar.customItemPositions[modelData.id]
                        : 0)
                readonly property string instanceId: modelData.id
                readonly property real targetHeight: ccViewLoader.item ? ccViewLoader.item.targetHeight : 0
                readonly property var loadedWidget: ccViewLoader.item ? ccViewLoader.item.loadedWidget : null

                x: 0
                y: targetY
                width: pondBar.cardWidth
                height: targetHeight
                // Never set visible: false on delegate (breaks child native widget implicitHeight/visible queries during drag/init)
                opacity: (pondBar.customDragMovingId === modelData.id || targetHeight <= 0.5) ? 0 : 1
                enabled: pondBar.customDragMovingId !== modelData.id && targetHeight > 0.5

                Loader {
                    id: ccViewLoader
                    width: parent.width
                    Component.onCompleted: {
                        setSource(Qt.resolvedUrl("../widgets/PondCustomComponents/CustomComponentView.qml?rev=20261225_01"), {
                            bar: pondBar,
                            style: barPondStyle,
                            telemetry: barCustomTelemetry,
                            componentType: ccDelegate.modelData.type,
                            config: ccDelegate.modelData.config || ({}),
                            instanceId: ccDelegate.modelData.id,
                            collapseProgress: pondBar.collapseProgress,
                            previewMode: false,
                            editMode: pondBar.sidebarEditMode
                        })
                    }
                    onLoaded: {
                        if (item) {
                            item.editRequested.connect(id => pondBar.requestEditCustomComponent(id))
                            item.removeRequested.connect(id => pondBar.removeCustomComponent(id))
                        }
                        pondBar.scheduleCustomLayout()
                    }
                }

                Binding { target: ccViewLoader.item; property: "style"; value: barPondStyle; when: ccViewLoader.item !== null }
                Binding { target: ccViewLoader.item; property: "telemetry"; value: barCustomTelemetry; when: ccViewLoader.item !== null }
                Binding { target: ccViewLoader.item; property: "componentType"; value: ccDelegate.modelData.type; when: ccViewLoader.item !== null }
                Binding { target: ccViewLoader.item; property: "config"; value: ccDelegate.modelData.config || ({}); when: ccViewLoader.item !== null }
                Binding { target: ccViewLoader.item; property: "instanceId"; value: ccDelegate.modelData.id; when: ccViewLoader.item !== null }
                Binding { target: ccViewLoader.item; property: "collapseProgress"; value: pondBar.collapseProgress; when: ccViewLoader.item !== null }
                Binding { target: ccViewLoader.item; property: "editMode"; value: pondBar.sidebarEditMode; when: ccViewLoader.item !== null }

                onTargetHeightChanged: pondBar.scheduleCustomLayout()
            }
        }
    }

    // Custom Widget Manager (all widgets except core PondOS widgets can be toggled ON/OFF)
    readonly property var protectedWidgets: [
        "PondClock",
        "PondMinimap",
        "PondControls",
        "PondNotifications",
        "PondMedia",
        "PondShared",
        "PondCustomComponents"
    ]
    property var disabledWidgets: readDisabledWidgets()
    property var customWidgetsList: []

    function readDisabledWidgets(): var {
        const raw = pondData.read("pond-widgets.json")
        if (raw && raw.trim().length > 0) {
            try {
                const parsed = JSON.parse(raw)
                if (parsed && typeof parsed === "object" && Array.isArray(parsed.disabled))
                    return parsed.disabled.filter(x => typeof x === "string" && x.length > 0 && x.indexOf(",") < 0)
            } catch (e) {}
        }
        return []
    }

    function saveDisabledWidgets() {
        pondData.write("pond-widgets.json", JSON.stringify({ disabled: disabledWidgets }))
    }

    function formatWidgetTitle(rawName: string): string {
        if (!rawName)
            return ""
        let s = rawName.startsWith("Pond") && rawName.length > 4 ? rawName.slice(4) : rawName
        s = s.replace(/([a-z0-9])([A-Z])/g, "$1 $2").replace(/[_-]+/g, " ").trim()
        return s || rawName
    }

    function collectSlotWidgets(): var {
        const map = ({})
        for (let s = 0; s < slots.length; s++) {
            const slot = slots[s]
            if (!slot || !slot.content)
                continue
            const kids = slot.content.children
            for (let i = 0; i < kids.length; i++) {
                const loader = kids[i]
                if (!loader || !("modelData" in loader) || !loader.modelData || !loader.modelData.name)
                    continue
                const wName = String(loader.modelData.name)
                if (protectedWidgets.indexOf(wName) >= 0)
                    continue
                map[wName] = {
                    name: wName,
                    title: formatWidgetTitle(wName),
                    slot: slot.name,
                    inConfig: true,
                    enabled: disabledWidgets.indexOf(wName) < 0
                }
            }
        }
        return map
    }

    function syncSlotWidgetLoaders() {
        for (let s = 0; s < slots.length; s++) {
            const slot = slots[s]
            if (!slot || !slot.content)
                continue
            const kids = slot.content.children
            for (let i = 0; i < kids.length; i++) {
                const loader = kids[i]
                if (!loader || !("modelData" in loader) || !loader.modelData || !loader.modelData.name)
                    continue
                const wName = String(loader.modelData.name)
                const isProtected = protectedWidgets.indexOf(wName) >= 0
                const shouldEnable = isProtected || disabledWidgets.indexOf(wName) < 0
                if (!shouldEnable && loader.active) {
                    loader.active = false
                } else if (shouldEnable && !loader.active) {
                    loader.active = true
                    loader.setSource(loader.modelData.url, { bar: pondBar })
                }
            }
        }
        // Keep customWidgetsList enabled flags up to date immediately
        if (customWidgetsList && customWidgetsList.length > 0) {
            customWidgetsList = customWidgetsList.map(it => ({
                name: it.name,
                title: it.title,
                slot: it.slot,
                inConfig: it.inConfig,
                enabled: disabledWidgets.indexOf(it.name) < 0
            }))
        } else {
            const m = collectSlotWidgets()
            const arr = []
            for (const k in m)
                arr.push(m[k])
            customWidgetsList = arr
        }
    }

    function refreshCustomWidgets() {
        const slotMap = collectSlotWidgets()
        const initial = []
        for (const k in slotMap)
            initial.push(slotMap[k])
        customWidgetsList = initial

        const widgetsDir = FileStore.resolve("widgets")
        if (!widgetsDir)
            return
        const safeDir = widgetsDir.replace(/'/g, "''")
        const ps = `$d='${safeDir}'; $items=@(Get-ChildItem -LiteralPath $d -Directory -ErrorAction SilentlyContinue | Where-Object { Test-Path (Join-Path $_.FullName ($_.Name + '.qml')) } | Sort-Object Name | Select-Object -ExpandProperty Name); @{ folders=$items } | ConvertTo-Json -Compress`
        if (widgetScanProc.running)
            widgetScanProc.kill()
        widgetScanProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        widgetScanProc.run()
    }

    function registerWidgetInConfig(wName: string) {
        const cfgPath = FileStore.resolve("config.yaml")
        if (!cfgPath || !wName)
            return
        const safeCfg = cfgPath.replace(/'/g, "''")
        const safeName = wName.replace(/'/g, "''")
        const ps = `$p='${safeCfg}'; $w='${safeName}'; $c=[IO.File]::ReadAllText($p); if ($c -notmatch ('(?m)^\\s*-\\s*' + [regex]::Escape($w) + '\\s*$')) { $u=[regex]::Replace($c,'(?m)^(\\s*(?:left|top):\\s*\\r?\\n)',('$1        - ' + $w + [Environment]::NewLine)); [IO.File]::WriteAllText($p,$u,(New-Object Text.UTF8Encoding $false)) }`
        if (widgetCfgProc.running)
            widgetCfgProc.kill()
        widgetCfgProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        widgetCfgProc.run()
    }

    function setCustomWidgetEnabled(wName: string, enabled: bool) {
        if (!wName || protectedWidgets.indexOf(wName) >= 0)
            return
        const next = disabledWidgets.filter(x => x !== wName)
        if (!enabled)
            next.push(wName)
        disabledWidgets = next
        saveDisabledWidgets()

        const slotMap = collectSlotWidgets()
        if (enabled && !(wName in slotMap)) {
            registerWidgetInConfig(wName)
        }
        syncSlotWidgetLoaders()
    }

    Process {
        id: widgetCfgProc
    }

    Process {
        id: widgetScanProc
        format: "json"
        onFinished: {
            const res = widgetScanProc.data
            const rawFolders = res && res.folders ? res.folders : null
            const diskNames = []
            if (typeof rawFolders === "string") {
                const parts = rawFolders.split(",")
                for (let j = 0; j < parts.length; j++) {
                    const p = parts[j].trim()
                    if (p) diskNames.push(p)
                }
            } else if (rawFolders && typeof rawFolders.length === "number") {
                for (let j = 0; j < rawFolders.length; j++)
                    diskNames.push(String(rawFolders[j]))
            }
            const slotMap = pondBar.collectSlotWidgets()
            const seen = ({})
            const combined = []
            for (const k in slotMap) {
                seen[k] = true
                combined.push(slotMap[k])
            }
            for (let i = 0; i < diskNames.length; i++) {
                const name = String(diskNames[i] || "")
                if (!name || pondBar.protectedWidgets.indexOf(name) >= 0 || seen[name])
                    continue
                seen[name] = true
                combined.push({
                    name: name,
                    title: pondBar.formatWidgetTitle(name),
                    slot: "not in config",
                    inConfig: false,
                    enabled: false
                })
            }
            pondBar.customWidgetsList = combined
        }
    }

    Connections {
        target: pondBar.leftSlot ? pondBar.leftSlot.content : null
        ignoreUnknownSignals: true
        function onChildrenChanged() { Qt.callLater(pondBar.syncSlotWidgetLoaders) }
    }
    Connections {
        target: pondBar.centerSlot ? pondBar.centerSlot.content : null
        ignoreUnknownSignals: true
        function onChildrenChanged() { Qt.callLater(pondBar.syncSlotWidgetLoaders) }
    }
    Connections {
        target: pondBar.rightSlot ? pondBar.rightSlot.content : null
        ignoreUnknownSignals: true
        function onChildrenChanged() { Qt.callLater(pondBar.syncSlotWidgetLoaders) }
    }

    // Dynamic Daylight Gradient & Custom Wallpaper Manager (single fixed file = 1 Windows Recent slot)
    property bool wallpaperDynamicEnabled: false
    property int wallpaperIntervalMinutes: 5
    property string wallpaperPreviousPath: ""
    property string wallpaperCurrentPath: ""
    property string wallpaperGradientPath: ""
    property var wallpaperFolders: []
    property var wallpaperFiles: []
    property var wallpaperItems: [] // flattened deduplicated [{ path, folder }]
    property bool wallpaperBusy: false
    readonly property var includedWallpaperNames: [
        "ales krivec.jpg",
        "babbling waters_boston public library.jpg",
        "coniston_samuel arkwright.jpg",
        "daniel mirlea.jpg",
        "deserto de huacachina_ze paulo.jpg",
        "grasmere_birmingham museums trust.jpg",
        "moonset at dawn_mohammad alizade.jpg",
        "mount starr king_the cleveland museum of art.jpg",
        "near glarus_birmingham museums trust.jpg",
        "pablo merchán montes.jpg",
        "patrick shaun.jpg",
        "sa from space_planet volumes.jpg",
        "sean pierce.jpg",
        "winter sunset_ales krivec.jpg"
    ]
    readonly property var includedWallpapers: includedWallpaperNames.map(n => FileStore.resolve("widgets/PondShared/assets/wallpapers/" + n)).filter(p => !!p)

    function wallpaperScriptPath(): string {
        return FileStore.resolve("widgets/PondShared/pond_wallpaper.ps1") || ""
    }

    function readWallpaperState() {
        const raw = pondData.read("pond-wallpaper.json")
        if (!raw || raw.trim().length === 0)
            return
        try {
            const st = JSON.parse(raw)
            if (!st || typeof st !== "object")
                return
            wallpaperDynamicEnabled = !!st.dynamicEnabled
            const mins = Number(st.intervalMinutes)
            wallpaperIntervalMinutes = (mins >= 1 && mins <= 720) ? Math.round(mins) : 5
            wallpaperPreviousPath = typeof st.previousWallpaper === "string" ? st.previousWallpaper : ""
            wallpaperCurrentPath = typeof st.currentWallpaper === "string" ? st.currentWallpaper : ""
            wallpaperGradientPath = typeof st.gradientPath === "string" ? st.gradientPath : ""
            wallpaperFolders = Array.isArray(st.folders) ? st.folders : []
            wallpaperFiles = Array.isArray(st.files) ? st.files : []
            wallpaperItems = Array.isArray(st.items) ? st.items : []
        } catch (e) {}
    }

    function saveWallpaperState() {
        pondData.write("pond-wallpaper.json", JSON.stringify({
            dynamicEnabled: wallpaperDynamicEnabled,
            intervalMinutes: wallpaperIntervalMinutes,
            previousWallpaper: wallpaperPreviousPath,
            currentWallpaper: wallpaperCurrentPath,
            gradientPath: wallpaperGradientPath,
            folders: wallpaperFolders,
            files: wallpaperFiles,
            items: wallpaperItems
        }))
    }

    function rebuildWallpaperItems(folderMap: var) {
        const seen = ({})
        const next = []
        for (let i = 0; i < wallpaperFiles.length; i++) {
            const p = wallpaperFiles[i]
            if (!p) continue
            const k = p.toLowerCase()
            if (seen[k]) continue
            seen[k] = true
            next.push({ path: p, folder: "" })
        }
        // Preserve existing folder-sourced items except replaced folders
        for (let i = 0; i < wallpaperItems.length; i++) {
            const it = wallpaperItems[i]
            if (!it || !it.folder) continue
            if (wallpaperFolders.indexOf(it.folder) < 0) continue
            if (folderMap && (it.folder in folderMap)) continue
            const k = it.path.toLowerCase()
            if (seen[k]) continue
            seen[k] = true
            next.push({ path: it.path, folder: it.folder })
        }
        if (folderMap) {
            for (const fld in folderMap) {
                const list = folderMap[fld] || []
                for (let j = 0; j < list.length; j++) {
                    const p = list[j]
                    if (!p) continue
                    const k = p.toLowerCase()
                    if (seen[k]) continue
                    seen[k] = true
                    next.push({ path: p, folder: fld })
                }
            }
        }
        wallpaperItems = next
    }

    function wallpaperDataDir(): string {
        return pondData.file("wallpaper") || ""
    }

    function runWallpaperAction(args: var) {
        const script = wallpaperScriptPath()
        if (!script)
            return
        if (wallpaperActionProc.running)
            wallpaperActionProc.kill()
        wallpaperBusy = true
        const dataDir = wallpaperDataDir()
        const cmd = ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script]
        if (dataDir) {
            cmd.push("-DataDir")
            cmd.push(dataDir)
        }
        wallpaperActionProc.command = cmd.concat(args)
        wallpaperActionProc.run()
    }

    property var wallpaperThumbs: ({})

    function ensureWallpaperThumbs() {
        const script = wallpaperScriptPath()
        const statePath = pondData.file("pond-wallpaper.json")
        const dataDir = wallpaperDataDir()
        if (!script)
            return
        if (wallpaperThumbsProc.running)
            wallpaperThumbsProc.kill()
        const args = ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-Action", "thumbs"]
        if (dataDir) {
            args.push("-DataDir")
            args.push(dataDir)
        }
        if (statePath) {
            args.push("-Path")
            args.push(statePath)
        }
        wallpaperThumbsProc.command = ["powershell.exe"].concat(args)
        wallpaperThumbsProc.run()
    }

    Process {
        id: wallpaperThumbsProc
        format: "json"
        onFinished: {
            if (wallpaperThumbsProc.data && wallpaperThumbsProc.data.thumbs)
                pondBar.wallpaperThumbs = wallpaperThumbsProc.data.thumbs
        }
    }

    function applyDaylightWallpaper(forceApply: bool) {
        const args = ["-Action", "gradient"]
        if (forceApply)
            args.push("-Force")
        runWallpaperAction(args)
    }

    function syncCurrentWallpaper() {
        runWallpaperAction(["-Action", "current"])
    }

    function setDynamicWallpaperEnabled(enabled: bool) {
        const next = !!enabled
        wallpaperDynamicEnabled = next
        if (next) {
            if (wallpaperCurrentPath && wallpaperCurrentPath.toLowerCase() !== wallpaperGradientPath.toLowerCase())
                wallpaperPreviousPath = wallpaperCurrentPath
            saveWallpaperState()
            applyDaylightWallpaper(true)
        } else {
            saveWallpaperState()
            if (wallpaperPreviousPath && (!wallpaperCurrentPath || wallpaperCurrentPath.toLowerCase() === wallpaperGradientPath.toLowerCase())) {
                runWallpaperAction(["-Action", "set", "-Path", wallpaperPreviousPath])
            }
        }
    }

    function setWallpaperInterval(minutes: int) {
        const m = Math.max(1, Math.min(720, Math.round(minutes)))
        wallpaperIntervalMinutes = m
        saveWallpaperState()
        if (wallpaperDynamicEnabled) {
            daylightWallpaperTimer.restart()
            applyDaylightWallpaper(true)
        }
    }

    function setCustomWallpaper(filePath: string) {
        if (!filePath)
            return
        wallpaperDynamicEnabled = false
        wallpaperCurrentPath = filePath
        wallpaperPreviousPath = filePath
        saveWallpaperState()
        runWallpaperAction(["-Action", "set", "-Path", filePath])
    }

    function browseWallpaperFiles() {
        const script = wallpaperScriptPath()
        if (!script)
            return
        if (wallpaperBrowseProc.running)
            wallpaperBrowseProc.kill()
        wallpaperBrowseProc.pendingKind = "browse-file"
        wallpaperBrowseProc.command = ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-Action", "browse-file"]
        wallpaperBrowseProc.run()
    }

    function browseWallpaperFolder() {
        const script = wallpaperScriptPath()
        if (!script)
            return
        if (wallpaperBrowseProc.running)
            wallpaperBrowseProc.kill()
        wallpaperBrowseProc.pendingKind = "browse-folder"
        wallpaperBrowseProc.command = ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-Action", "browse-folder"]
        wallpaperBrowseProc.run()
    }

    function removeWallpaperItem(filePath: string) {
        if (!filePath)
            return
        const target = filePath.toLowerCase()
        wallpaperFiles = wallpaperFiles.filter(p => p.toLowerCase() !== target)
        wallpaperItems = wallpaperItems.filter(it => (it.path || "").toLowerCase() !== target)
        saveWallpaperState()
    }

    function removeWallpaperFolder(folderPath: string) {
        if (!folderPath)
            return
        const target = folderPath.toLowerCase()
        wallpaperFolders = wallpaperFolders.filter(f => f.toLowerCase() !== target)
        wallpaperItems = wallpaperItems.filter(it => (it.folder || "").toLowerCase() !== target)
        saveWallpaperState()
    }

    function syncPowerBlurState() {
        const d = powerMonitor.data
        if (!powerMonitor.available || !d)
            return
        const onAc = !!(d.charging || d.pluggedIn)
        if (!onAc && d.percent <= 20) {
            sawLowBatteryBlurLoss = true
            blurRecoverTimer.stop()
            return
        }
        if (sawLowBatteryBlurLoss && (onAc || d.percent > 20)) {
            sawLowBatteryBlurLoss = false
            if (activePondTheme !== "unthemed")
                blurRecoverTimer.restart()
        }
    }

    BatteryMonitor {
        id: powerMonitor
        updateInterval: 3000
        onDataChanged: pondBar.syncPowerBlurState()
        onAvailableChanged: pondBar.syncPowerBlurState()
    }

    Timer {
        id: blurRecoverTimer
        interval: 1500
        onTriggered: {
            if (pondBar.activePondTheme !== "unthemed" && pondBar.context)
                pondBar.context.reload()
        }
    }

    readonly property real widthProgress: Math.max(0, Math.min(1, collapseProgress / 0.56))
    readonly property real heightProgress: Math.max(0, Math.min(1, (collapseProgress - 0.56) / 0.44))
    readonly property real cardWidth: Math.round(156 + (48 - 156) * widthProgress)

    function writeBarThickness(px: int) {
        const cfg = FileStore.resolve("config.yaml")
        if (!cfg)
            return
        const safeCfg = cfg.replace(/'/g, "''")
        const ps = `$p='${safeCfg}';$c=[IO.File]::ReadAllText($p);$u=[regex]::Replace($c,'(?m)^(\\s*thickness:\\s*)\\d+','\${1}${px}');[IO.File]::WriteAllText($p,$u,(New-Object Text.UTF8Encoding $false))`
        if (thicknessProc.running)
            thicknessProc.kill()
        thicknessProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        thicknessProc.run()
    }

    function toggleCollapse() {
        const nextCollapsed = !collapsed
        if (nextCollapsed) {
            collapsed = true
            commitThicknessTimer.restart()
        } else {
            commitThicknessTimer.stop()
            collapsed = false
            writeBarThickness(172)
        }
    }

    function setPondTheme(themeKey: string) {
        if (!["north", "hazel", "wisteria", "daylight", "unthemed", "wind", "wind-light"].includes(themeKey))
            return
        if (themeKey === "wind") {
            const resolved = effectiveWindTheme(windColorScheme)
            activePondTheme = resolved
            pondData.write("pond-theme.txt", "wind")
            return
        }
        if (themeKey === "wind-light") {
            windColorScheme = "light"
            pondData.write("pond-wind-mode.txt", "light")
            activePondTheme = "wind-light"
            pondData.write("pond-theme.txt", "wind")
            return
        }
        activePondTheme = themeKey
        pondData.write("pond-theme.txt", themeKey)
    }

    function setWindColorScheme(scheme: string) {
        if (scheme !== "auto" && scheme !== "dark" && scheme !== "light")
            return
        windColorScheme = scheme
        pondData.write("pond-wind-mode.txt", scheme)
        if (activePondTheme === "wind" || activePondTheme === "wind-light") {
            activePondTheme = effectiveWindTheme(scheme)
            pondData.write("pond-theme.txt", "wind")
        }
    }

    Component.onCompleted: {
        refreshWindowsAccent()
        essentialConfigMap = _buildEssentialMap(customComponents)
        _wireEssentialWidgets()
        recomputeCustomLayout()
        if (_needsMigrationSave) {
            _needsMigrationSave = false
            saveCustomComponents()
        }
        Qt.callLater(() => {
            animReady = true
            syncSlotWidgetLoaders()
            refreshCustomWidgets()
            _wireEssentialWidgets()
            recomputeCustomLayout()
        })
        readWallpaperState()
        Qt.callLater(() => {
            ensureWallpaperThumbs()
            if (wallpaperDynamicEnabled)
                applyDaylightWallpaper(false)
            else
                syncCurrentWallpaper()
        })
    }

    Process {
        id: thicknessProc
    }

    Process {
        id: wallpaperActionProc
        format: "json"
        onFailed: pondBar.wallpaperBusy = false
        onFinished: {
            pondBar.wallpaperBusy = false
            const res = wallpaperActionProc.data
            if (!res || typeof res !== "object")
                return
            if (res.gradientPath)
                pondBar.wallpaperGradientPath = res.gradientPath
            if (res.status === "PAUSED_EXTERNAL") {
                pondBar.wallpaperDynamicEnabled = false
                if (res.current)
                    pondBar.wallpaperCurrentPath = res.current
                pondBar.saveWallpaperState()
            } else if (res.status === "APPLIED") {
                if (res.prev && (!pondBar.wallpaperPreviousPath || res.prev.toLowerCase() !== (pondBar.wallpaperGradientPath || "").toLowerCase())) {
                    if (!pondBar.wallpaperDynamicEnabled || !pondBar.wallpaperPreviousPath)
                        pondBar.wallpaperPreviousPath = res.prev
                }
                if (res.current)
                    pondBar.wallpaperCurrentPath = res.current
                pondBar.saveWallpaperState()
            } else if (res.current !== undefined) {
                pondBar.wallpaperCurrentPath = res.current || ""
            }
        }
    }

    Process {
        id: wallpaperBrowseProc
        format: "json"
        property string pendingKind: ""
        onFinished: {
            const res = wallpaperBrowseProc.data
            if (!res || typeof res !== "object")
                return
            const rawFiles = Array.isArray(res.files) ? res.files : (res.files ? [res.files] : [])
            if (pendingKind === "browse-file") {
                if (rawFiles.length === 0)
                    return
                const nextFiles = pondBar.wallpaperFiles.slice()
                for (let i = 0; i < rawFiles.length; i++) {
                    const p = rawFiles[i]
                    if (p && !nextFiles.some(x => x.toLowerCase() === p.toLowerCase()))
                        nextFiles.push(p)
                }
                pondBar.wallpaperFiles = nextFiles
                pondBar.rebuildWallpaperItems(null)
                pondBar.saveWallpaperState()
                pondBar.ensureWallpaperThumbs()
            } else if (pendingKind === "browse-folder" || pendingKind === "scan-folder") {
                const fld = res.folder || ""
                if (!fld)
                    return
                const nextFolders = pondBar.wallpaperFolders.slice()
                if (!nextFolders.some(x => x.toLowerCase() === fld.toLowerCase()))
                    nextFolders.push(fld)
                pondBar.wallpaperFolders = nextFolders
                const fmap = ({})
                fmap[fld] = rawFiles
                pondBar.rebuildWallpaperItems(fmap)
                pondBar.saveWallpaperState()
                pondBar.ensureWallpaperThumbs()
            }
        }
    }

    Timer {
        id: daylightWallpaperTimer
        interval: Math.max(1, pondBar.wallpaperIntervalMinutes) * 60000
        repeat: true
        running: pondBar.wallpaperDynamicEnabled
        onTriggered: pondBar.applyDaylightWallpaper(false)
    }

    Timer {
        id: commitThicknessTimer
        interval: 260
        onTriggered: pondBar.writeBarThickness(pondBar.collapsed ? 64 : 172)
    }

    function openPopup(name: string) {
        activePopup = activePopup === name ? "" : name
    }

    function closePopups() {
        activePopup = ""
    }

    // Compute exact rounded-rect blur and click-through mask shapes for every visible Pond card.
    function _collectCardShapes(includeWhenUnthemed: bool): var {
        if (!includeWhenUnthemed && pondBar.activePondTheme === "unthemed")
            return []
        const _tick = pondBar.customShiftTick
        const _pos = pondBar.customItemPositions
        const targetCardW = Math.round(pondBar.cardWidth)
        const shapes = []
        for (let s = 0; s < slots.length; s++) {
            const slot = slots[s]
            if (!slot || !slot.visible)
                continue
            // Read slot/content geometry reactively so moving widgets always recompute blur shapes
            const _sx = slot.x
            const _sy = slot.y
            const _cy = slot.content ? slot.content.y : 0
            const _cl = slot.contentLength
            const list = slot.content ? slot.content.children : []
            for (let i = 0; i < list.length; i++) {
                const loader = list[i]
                if (!loader || !loader.visible)
                    continue
                const _lx = loader.x
                const _ly = loader.y
                const _lh = loader.height
                const widget = loader.item ?? loader
                if (!widget.visible)
                    continue
                const _wx = widget.x
                const _wy = widget.y
                if (!widget.visible || widget.opacity <= 0.001)
                    continue
                if ("cardShapes" in widget) {
                    const multi = widget.cardShapes()
                    for (let k = 0; k < multi.length; k++)
                        shapes.push(multi[k])
                    continue
                }
                const w = Math.round(("cardWidth" in widget) ? widget.cardWidth : targetCardW)
                const h = Math.round(widget.height)
                if (w <= 0 || h <= 0)
                    continue
                const pos = widget.mapToItem(pondBar, 0, 0)
                const r = ("radius" in widget && widget.radius > 0) ? widget.radius : 16
                shapes.push({
                    x: Math.round(pos.x),
                    y: Math.round(pos.y),
                    width: w,
                    height: h,
                    radius: r
                })
            }
        }
        // Include dynamically placed custom sidebar components & native widgets
        for (let c = 0; c < customCompRepeater.count; c++) {
            const item = customCompRepeater.itemAt(c)
            if (!item || !item.visible || item.opacity <= 0.001)
                continue
            if (item.loadedWidget && "cardShapes" in item.loadedWidget) {
                const multi = item.loadedWidget.cardShapes()
                for (let k = 0; k < multi.length; k++)
                    shapes.push(multi[k])
                continue
            }
            const cw = Math.round(item.width)
            const ch = Math.round(item.height)
            if (cw <= 0 || ch <= 0)
                continue
            const cpos = item.mapToItem(pondBar, 0, 0)
            shapes.push({
                x: Math.round(cpos.x),
                y: Math.round(cpos.y),
                width: cw,
                height: ch,
                radius: Math.round(barPondStyle.lerp(barPondStyle.cardExpandedRadius, barPondStyle.cardRadius, barPondStyle.collapseWidth(pondBar.collapseProgress)))
            })
        }
        return shapes
    }

    function cardBounds(): var {
        return _collectCardShapes(true)
    }

    function computeShapes(): var {
        return _collectCardShapes(false)
    }

    // Available vertical space for flexible widgets like PondMinimap between top widgets and bottomSlot.
    readonly property real availableMinimapHeight: {
        const _t = customShiftTick
        const list = customComponents || []
        let used = 0
        for (let i = 0; i < list.length; i++) {
            const it = list[i]
            if (!it || it.id === customDragMovingId || it.type === "widget:PondMinimap")
                continue
            const ch = _liveCustomHeight(it)
            if (ch > 0.5)
                used += ch + spacing
        }
        if (customDragActive && customDragSlot !== "" && customDragIndex >= 0 && customDragHeight > 0.5 && customDragType !== "widget:PondMinimap")
            used += customDragHeight + spacing
        return Math.max(96, height - used - spacing)
    }

    Behavior on collapseProgress {
        enabled: pondBar.animReady
        NumberAnimation {
            duration: 240
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.19, 1, 0.22, 1, 1, 1]
        }
    }

    color: "transparent"
    border.width: 0
    radius: 0
    padding: 0
    leftPadding: 8
    rightPadding: 8
    spacing: 6

    // Keep start/center/end slots sized tightly so bottom controls stay pinned at the bottom.
    leftSlot.stretch: false
    centerSlot.stretch: true
    rightSlot.stretch: false

    component PondMenuItem: Item {
        id: menuItem

        required property PondStyle menuStyle
        required property font iconFont
        required property Window hostMenu
        required property int itemHeight
        required property string glyph
        required property string label
        property int iconSize: 13
        signal triggered()

        height: itemHeight

        Rectangle {
            anchors.fill: parent
            radius: menuItem.menuStyle.radiusLg
            color: itemMouse.containsMouse ? menuItem.menuStyle.drawerRowHover : "transparent"
            Behavior on color { ColorAnimation { duration: menuItem.menuStyle.controlDuration; easing.type: Easing.OutCubic } }
        }

        Text {
            x: 11
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            text: menuItem.glyph
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.family: menuItem.iconFont.family
            font.weight: menuItem.iconFont.weight
            font.variableAxes: menuItem.iconFont.variableAxes
            font.pixelSize: menuItem.iconSize
            color: menuItem.menuStyle.text
            opacity: itemMouse.containsMouse ? 1.0 : 0.82
        }

        Text {
            x: 36
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 46
            text: menuItem.label
            elide: Text.ElideRight
            color: menuItem.menuStyle.text
            font.family: menuItem.menuStyle.bodyFontFamily
            font.weight: Font.Medium
            font.pixelSize: menuItem.menuStyle.fontBody
        }

        MouseArea {
            id: itemMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                menuItem.triggered()
                menuItem.hostMenu.close()
            }
        }
    }

    contextMenu: Component {
        Window {
            id: barMenu

            required property BarBase bar
            required property point position
            required property rect area

            readonly property int menuWidth: 204
            readonly property int menuPadding: 6
            readonly property int itemHeight: 34
            readonly property int separatorBlockHeight: 9
            readonly property int menuHeight: menuPadding * 2 + itemHeight * 6 + separatorBlockHeight

            readonly property real menuX: Math.max(area.x + 8, Math.min(bar.edge === "right" ? position.x - menuWidth : position.x,
                area.x + area.width - menuWidth - 8))
            readonly property real menuY: Math.max(area.y + 8, Math.min(bar.edge === "bottom" ? position.y - menuHeight : position.y,
                area.y + area.height - menuHeight - 8))

            property real reveal: 0

            PondStyle {
                id: menuStyle
                theme: barMenu.bar.theme
                overrideName: ("activePondTheme" in barMenu.bar) ? barMenu.bar.activePondTheme : ""
            }

            flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
            color: "transparent"
            x: Math.round(menuX)
            y: Math.round(menuY)
            width: menuWidth
            height: menuHeight

            Component.onCompleted: {
                show()
                requestActivate()
                revealAnim.start()
            }

            onActiveChanged: {
                if (!active)
                    close()
            }

            onVisibleChanged: {
                if (!visible)
                    destroy()
            }

            NumberAnimation {
                id: revealAnim
                target: barMenu
                property: "reveal"
                from: 0
                to: 1
                duration: 140
                easing.type: Easing.OutCubic
            }

            Process {
                id: taskManager
                command: "taskmgr"
            }

            Rectangle {
                id: menuBackdropMask
                anchors.fill: parent
                radius: menuStyle.cardRadius
                color: "transparent"
                opacity: barMenu.reveal
                visible: menuStyle.translucent
            }

            Backdrop {
                bar: barMenu.bar.Window.window
                item: menuBackdropMask
            }

            Item {
                anchors.fill: parent
                opacity: barMenu.reveal
                scale: 0.96 + 0.04 * barMenu.reveal
                transformOrigin: Item.TopLeft
                focus: true
                Keys.onEscapePressed: barMenu.close()

                PondPanelSurface {
                    anchors.fill: parent
                    style: menuStyle
                    borderRadius: menuStyle.cardRadius
                }

                Column {
                    id: menuCol
                    x: barMenu.menuPadding
                    y: barMenu.menuPadding
                    width: barMenu.menuWidth - barMenu.menuPadding * 2
                    spacing: 0

                    PondMenuItem {
                        width: menuCol.width
                        menuStyle: menuStyle
                        iconFont: barMenu.bar.theme.bar.iconFont
                        hostMenu: barMenu
                        itemHeight: barMenu.itemHeight
                        glyph: "\ue70f"
                        label: "Customize Sidebar"
                        onTriggered: barMenu.bar.requestSettingsPage("customize")
                    }

                    PondMenuItem {
                        width: menuCol.width
                        menuStyle: menuStyle
                        iconFont: barMenu.bar.theme.bar.iconFont
                        hostMenu: barMenu
                        itemHeight: barMenu.itemHeight
                        glyph: "\uf120"
                        label: "Task Manager"
                        onTriggered: taskManager.start()
                    }

                    PondMenuItem {
                        width: menuCol.width
                        menuStyle: menuStyle
                        iconFont: barMenu.bar.theme.bar.iconFont
                        hostMenu: barMenu
                        itemHeight: barMenu.itemHeight
                        glyph: "\ue722"
                        label: "Take Screenshot"
                        onTriggered: barMenu.bar.context.screenshot()
                    }

                    Item {
                        width: menuCol.width
                        height: barMenu.separatorBlockHeight

                        Rectangle {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 16
                            height: 1
                            color: menuStyle.outline
                        }
                    }

                    PondMenuItem {
                        width: menuCol.width
                        menuStyle: menuStyle
                        iconFont: barMenu.bar.theme.bar.iconFont
                        hostMenu: barMenu
                        itemHeight: barMenu.itemHeight
                        glyph: barMenu.bar.context.autoHide ? "\ue718" : "\ue77a"
                        label: barMenu.bar.context.autoHide ? "Disable Auto Hide" : "Enable Auto Hide"
                        onTriggered: barMenu.bar.context.autoHide = !barMenu.bar.context.autoHide
                    }

                    PondMenuItem {
                        width: menuCol.width
                        menuStyle: menuStyle
                        iconFont: barMenu.bar.theme.bar.iconFont
                        hostMenu: barMenu
                        itemHeight: barMenu.itemHeight
                        glyph: "\ue72c"
                        label: "Reload Bar"
                        onTriggered: barMenu.bar.context.reload()
                    }

                    PondMenuItem {
                        width: menuCol.width
                        menuStyle: menuStyle
                        iconFont: barMenu.bar.theme.bar.iconFont
                        hostMenu: barMenu
                        itemHeight: barMenu.itemHeight
                        glyph: "\ue8bb"
                        iconSize: 11
                        label: "Exit"
                        onTriggered: barMenu.bar.context.exit()
                    }
                }
            }
        }
    }

    backdropShapes: computeShapes()
}

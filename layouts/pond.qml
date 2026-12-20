import QtQuick
import Yasb
import Yasb.Bar
import "../widgets/PondShared"

// PondOS floating card-stack sidebar layout for YASB 3.0.
// Supports dynamic expanded (156px) <-> compact (48px) mode backed by config.yaml thickness.
Bar {
    id: pondBar

    function readConfiguredCollapsed(): bool {
        const raw = FileStore.read(FileStore.resolve("config.yaml"))
        const m = raw ? raw.match(/^\s*thickness:\s*(\d+)/m) : null
        return m ? Number(m[1]) <= 64 : false
    }

    function readSavedPondTheme(): string {
        const raw = FileStore.read(FileStore.resolve("pond-theme.txt"))
        const key = raw ? raw.trim().toLowerCase() : ""
        if (["north", "hazel", "wisteria", "daylight", "unthemed"].includes(key))
            return key
        const cfg = FileStore.read(FileStore.resolve("config.yaml"))
        const m = cfg ? cfg.match(/^\s*theme:\s*(\S+)/m) : null
        const cfgTheme = m ? m[1].trim().toLowerCase() : ""
        if (["north", "hazel", "wisteria", "daylight", "unthemed"].includes(cfgTheme))
            return cfgTheme
        return "north"
    }

    signal hotkeyToggleRequested(string actionId)

    property bool animReady: false
    property bool collapsed: readConfiguredCollapsed()
    property real collapseProgress: collapsed ? 1 : 0
    property string activePopup: ""
    property string activePondTheme: readSavedPondTheme()
    property bool sawLowBatteryBlurLoss: false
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
        const raw = FileStore.read(FileStore.resolve("pond-keybinds.json"))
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
        const statePath = FileStore.resolve("pond-keybinds.json")
        if (!statePath)
            return
        const safePath = statePath.replace(/'/g, "''")
        const b64 = Qt.btoa(JSON.stringify(kb))
        const ps = `[IO.File]::WriteAllText('${safePath}',[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('${b64}')),(New-Object Text.UTF8Encoding $false))`
        if (keybindsSaveProc.running)
            keybindsSaveProc.kill()
        keybindsSaveProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        keybindsSaveProc.run()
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
        const raw = FileStore.read(FileStore.resolve("pond-clock.json"))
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
        if (clockHour24 === next)
            return
        clockHour24 = next
        const statePath = FileStore.resolve("pond-clock.json")
        if (!statePath)
            return
        const safePath = statePath.replace(/'/g, "''")
        const b64 = Qt.btoa(JSON.stringify({ hour24: next }))
        const ps = `[IO.File]::WriteAllText('${safePath}',[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('${b64}')),(New-Object Text.UTF8Encoding $false))`
        if (clockSaveProc.running)
            clockSaveProc.kill()
        clockSaveProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        clockSaveProc.run()
    }

    Process {
        id: clockSaveProc
    }

    // Custom Widget Manager (all widgets except core PondOS widgets can be toggled ON/OFF)
    readonly property var protectedWidgets: [
        "PondClock",
        "PondMinimap",
        "PondControls",
        "PondNotifications",
        "PondMedia",
        "PondShared"
    ]
    property var disabledWidgets: readDisabledWidgets()
    property var customWidgetsList: []

    function readDisabledWidgets(): var {
        const raw = FileStore.read(FileStore.resolve("pond-widgets.json"))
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
        const statePath = FileStore.resolve("pond-widgets.json")
        if (!statePath)
            return
        const safePath = statePath.replace(/'/g, "''")
        const safeJson = JSON.stringify({ disabled: disabledWidgets }).replace(/'/g, "''")
        const ps = `[IO.File]::WriteAllText('${safePath}','${safeJson}',(New-Object Text.UTF8Encoding $false))`
        if (widgetSaveProc.running)
            widgetSaveProc.kill()
        widgetSaveProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        widgetSaveProc.run()
    }

    function formatWidgetTitle(rawName: string): string {
        if (!rawName)
            return ""
        if (rawName === "PondSystem")
            return "System Monitor"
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
        const ps = `$p='${safeCfg}'; $w='${safeName}'; $c=[IO.File]::ReadAllText($p); if ($c -notmatch ('(?m)^\\s*-\\s*' + [regex]::Escape($w) + '\\s*$')) { $u=[regex]::Replace($c,'(?m)^(\\s*top:\\s*\\r?\\n)',('$1        - ' + $w + [Environment]::NewLine)); [IO.File]::WriteAllText($p,$u,(New-Object Text.UTF8Encoding $false)) }`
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
        id: widgetSaveProc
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
        target: pondBar.topSlot ? pondBar.topSlot.content : null
        ignoreUnknownSignals: true
        function onChildrenChanged() { Qt.callLater(pondBar.syncSlotWidgetLoaders) }
    }
    Connections {
        target: pondBar.centerSlot ? pondBar.centerSlot.content : null
        ignoreUnknownSignals: true
        function onChildrenChanged() { Qt.callLater(pondBar.syncSlotWidgetLoaders) }
    }
    Connections {
        target: pondBar.bottomSlot ? pondBar.bottomSlot.content : null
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
        const raw = FileStore.read(FileStore.resolve("pond-wallpaper.json"))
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
        const statePath = FileStore.resolve("pond-wallpaper.json")
        if (!statePath)
            return
        const payload = JSON.stringify({
            dynamicEnabled: wallpaperDynamicEnabled,
            intervalMinutes: wallpaperIntervalMinutes,
            previousWallpaper: wallpaperPreviousPath,
            currentWallpaper: wallpaperCurrentPath,
            gradientPath: wallpaperGradientPath,
            folders: wallpaperFolders,
            files: wallpaperFiles,
            items: wallpaperItems
        })
        const safePath = statePath.replace(/'/g, "''")
        const safeJson = payload.replace(/'/g, "''")
        const ps = `[IO.File]::WriteAllText('${safePath}','${safeJson}',(New-Object Text.UTF8Encoding $false))`
        if (wallpaperSaveProc.running)
            wallpaperSaveProc.kill()
        wallpaperSaveProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        wallpaperSaveProc.run()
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

    function runWallpaperAction(args: var) {
        const script = wallpaperScriptPath()
        if (!script)
            return
        if (wallpaperActionProc.running)
            wallpaperActionProc.kill()
        wallpaperBusy = true
        wallpaperActionProc.command = ["powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script].concat(args)
        wallpaperActionProc.run()
    }

    property var wallpaperThumbs: ({})

    function ensureWallpaperThumbs() {
        const script = wallpaperScriptPath()
        const statePath = FileStore.resolve("pond-wallpaper.json")
        if (!script)
            return
        if (wallpaperThumbsProc.running)
            wallpaperThumbsProc.kill()
        const args = ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script, "-Action", "thumbs"]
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
            writeBarThickness(164)
        }
    }

    function setPondTheme(themeKey: string) {
        if (!["north", "hazel", "wisteria", "daylight", "unthemed"].includes(themeKey))
            return
        activePondTheme = themeKey
        const statePath = FileStore.resolve("pond-theme.txt")
        if (!statePath)
            return
        const safePath = statePath.replace(/'/g, "''")
        const ps = `[IO.File]::WriteAllText('${safePath}','${themeKey}',(New-Object Text.UTF8Encoding $false))`
        if (pondThemeSaveProc.running)
            pondThemeSaveProc.kill()
        pondThemeSaveProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        pondThemeSaveProc.run()
    }

    Component.onCompleted: {
        Qt.callLater(() => {
            animReady = true
            syncSlotWidgetLoaders()
            refreshCustomWidgets()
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
        id: pondThemeSaveProc
    }

    Process {
        id: keybindsSaveProc
    }

    Process {
        id: wallpaperSaveProc
        property bool needsThumbRefresh: false
        onFinished: {
            if (needsThumbRefresh) {
                needsThumbRefresh = false
                pondBar.ensureWallpaperThumbs()
            }
        }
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
                wallpaperSaveProc.needsThumbRefresh = true
                pondBar.saveWallpaperState()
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
        onTriggered: pondBar.writeBarThickness(pondBar.collapsed ? 48 : 164)
    }

    function openPopup(name: string) {
        activePopup = activePopup === name ? "" : name
    }

    function closePopups() {
        activePopup = ""
    }

    // Compute exact rounded-rect blur and click-through mask shapes for every visible Pond card.
    function computeShapes(): var {
        if (pondBar.activePondTheme === "unthemed")
            return []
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
        return shapes
    }

    // Available vertical space for flexible widgets like PondMinimap between top widgets and bottomSlot.
    readonly property real availableMinimapHeight: {
        let used = 0
        if (topSlot && topSlot.content) {
            const kids = topSlot.content.children
            for (let i = 0; i < kids.length; i++) {
                const loader = kids[i]
                if (!loader || !loader.visible)
                    continue
                const item = loader.item
                if (!item || !item.visible || item.isPondMinimap)
                    continue
                const h = Math.ceil(item.height)
                if (h > 0)
                    used += h + spacing
            }
        }
        const bottomH = bottomSlot ? Math.ceil(bottomSlot.contentLength) : 0
        return Math.max(96, height - used - bottomH - spacing * 2)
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
    spacing: 6

    // Keep top/center/bottom slots sized tightly so bottom controls stay pinned at the bottom.
    topSlot.stretch: false
    centerSlot.stretch: true
    bottomSlot.stretch: false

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
            readonly property int menuHeight: menuPadding * 2 + itemHeight * 5 + separatorBlockHeight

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

                component PondMenuItem: Item {
                    id: menuItem

                    required property string glyph
                    required property string label
                    property int iconSize: 13
                    signal triggered()

                    width: menuCol.width
                    height: barMenu.itemHeight

                    Rectangle {
                        anchors.fill: parent
                        radius: menuStyle.radiusLg
                        color: itemMouse.containsMouse ? menuStyle.drawerRowHover : "transparent"
                        Behavior on color { ColorAnimation { duration: menuStyle.controlDuration; easing.type: Easing.OutCubic } }
                    }

                    Text {
                        x: 11
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        text: menuItem.glyph
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.family: barMenu.bar.theme.bar.iconFont.family
                        font.weight: barMenu.bar.theme.bar.iconFont.weight
                        font.variableAxes: barMenu.bar.theme.bar.iconFont.variableAxes
                        font.pixelSize: menuItem.iconSize
                        color: menuStyle.text
                        opacity: itemMouse.containsMouse ? 1.0 : 0.82
                    }

                    Text {
                        x: 36
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 46
                        text: menuItem.label
                        elide: Text.ElideRight
                        color: menuStyle.text
                        font.family: menuStyle.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: menuStyle.fontBody
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            menuItem.triggered()
                            barMenu.close()
                        }
                    }
                }

                Column {
                    id: menuCol
                    x: barMenu.menuPadding
                    y: barMenu.menuPadding
                    width: barMenu.menuWidth - barMenu.menuPadding * 2
                    spacing: 0

                    PondMenuItem {
                        glyph: "\uf120"
                        label: "Task Manager"
                        onTriggered: taskManager.start()
                    }

                    PondMenuItem {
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
                        glyph: barMenu.bar.context.autoHide ? "\ue718" : "\ue77a"
                        label: barMenu.bar.context.autoHide ? "Disable Auto Hide" : "Enable Auto Hide"
                        onTriggered: barMenu.bar.context.autoHide = !barMenu.bar.context.autoHide
                    }

                    PondMenuItem {
                        glyph: "\ue72c"
                        label: "Reload Bar"
                        onTriggered: barMenu.bar.context.reload()
                    }

                    PondMenuItem {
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

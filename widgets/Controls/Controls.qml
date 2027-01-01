pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS BottomControls card:
// - 4 buttons: Wi-Fi, Sound, Settings, Collapse/Expand
// - Hovering Wi-Fi expands card height (48 -> 80) and shows live upload/download rates
// - Hovering Sound expands card height (48 -> 80) and reveals inline volume slider
// - Clicking Wi-Fi opens the PondOS CardStack Wi-Fi modal
// - Clicking Sound opens the PondOS Audio/Mixer popup
// - Clicking Settings opens the full-screen PondOS Settings & Power Menu overlay
// - Clicking Collapse toggles compact 48px sidebar mode
Item {
    id: pondControls

    component Settings: QtObject {
        required property Theme theme
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property string settingsHotkey: "alt+s"
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondControls.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondControls.theme
        overrideName: ("activePondTheme" in pondControls.bar) ? pondControls.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    readonly property var essEntry: ("essentialConfigMap" in bar && bar.essentialConfigMap && ("Controls" in bar.essentialConfigMap))
        ? bar.essentialConfigMap.Controls : null
    readonly property var essCfg: essEntry ? essEntry.config : null
    readonly property bool isEnabledOnBar: essEntry ? !!essEntry.present : true
    readonly property bool wifiHoverCfg: (essCfg && ("wifiHoverEnabled" in essCfg)) ? !!essCfg.wifiHoverEnabled : true
    readonly property bool soundHoverCfg: (essCfg && ("soundHoverEnabled" in essCfg)) ? !!essCfg.soundHoverEnabled : true
    readonly property bool osdEnabledCfg: (essCfg && ("osdEnabled" in essCfg)) ? !!essCfg.osdEnabled : true
    readonly property bool showInCompactCfg: (essCfg && ("showInCompact" in essCfg)) ? (essCfg.showInCompact !== false) : true
    readonly property bool beingDragged: ("customDragMovingId" in bar) && bar.customDragMovingId === "ess_Controls"

    property bool wifiHoverRetained: false
    property bool wifiButtonHovered: false
    property bool soundButtonHovered: false
    property bool hoverHeightRetained: false
    property string displayedReveal: ""

    readonly property bool wifiHovered: wifiButtonHovered || (wifiHoverRetained && cardHover.hovered)
    readonly property bool soundHovered: soundButtonHovered || inlineSlider.hovered || inlineSlider.pressed
    readonly property bool wifiOpen: wifiPopup ? wifiPopup.visible : false
    readonly property bool soundOpen: audioPopup ? audioPopup.visible : false
    readonly property bool bluetoothOpen: bluetoothPopup ? bluetoothPopup.visible : false
    readonly property bool settingsOpen: settingsWindow !== null && settingsWindow.visible

    readonly property bool wifiPresentationRequested: isEnabledOnBar && ((wifiHoverCfg && wifiHovered) || wifiOpen)
    readonly property bool soundSliderRequested: isEnabledOnBar && soundHoverCfg && !soundOpen && !wifiPresentationRequested
        && collapseProgress <= 0.001 && soundHovered
    readonly property string requestedReveal: wifiPresentationRequested ? "wifi"
        : soundSliderRequested ? "sound" : ""

    readonly property bool wifiMetricsVisible: wifiMetricsRow.visible
    readonly property bool captivePortal: connections.primary.connectivity === "constrained"
    readonly property bool noInternet: connections.primary.kind === "none"
        || (connections.primary.connectivity !== "internet" && connections.primary.kind !== "none")
    onCaptivePortalChanged: if (captivePortal) Qt.openUrlExternally("http://www.msftconnecttest.com/redirect")
    property real expandedHeight: hoverHeightRetained ? 80 : 48

    property var wifiPopup: null
    property var audioPopup: null
    property var bluetoothPopup: null
    property Window settingsWindow: null
    property Window quickLaunchWindow: null
    property Window keyOverlayWindow: null
    readonly property bool quickLaunchEnabled: ("quickLaunchEnabled" in bar) ? !!bar.quickLaunchEnabled : true
    readonly property bool keyOverlayEnabled: ("keyOverlayEnabled" in bar) ? !!bar.keyOverlayEnabled : false
    readonly property string keyOverlaySize: ("keyOverlaySize" in bar) ? bar.keyOverlaySize : "medium"
    readonly property string keyOverlayShape: ("keyOverlayShape" in bar) ? bar.keyOverlayShape : "rounded"
    readonly property string keyOverlayMode: ("keyOverlayMode" in bar) ? bar.keyOverlayMode : "all"
    readonly property int keyOverlayDuration: ("keyOverlayDuration" in bar) ? bar.keyOverlayDuration : 2000
    readonly property int keyOverlayBottomOffset: ("keyOverlayBottomOffset" in bar) ? bar.keyOverlayBottomOffset : 44
    readonly property bool keyOverlayAccentModifiers: ("keyOverlayAccentModifiers" in bar) ? !!bar.keyOverlayAccentModifiers : true
    readonly property bool keyOverlayShowRepeat: ("keyOverlayShowRepeat" in bar) ? !!bar.keyOverlayShowRepeat : true
    readonly property bool keyOverlayHighContrast: ("keyOverlayHighContrast" in bar) ? !!bar.keyOverlayHighContrast : true
    readonly property bool keyOverlayShowMouse: ("keyOverlayShowMouse" in bar) ? !!bar.keyOverlayShowMouse : true
    onKeyOverlayEnabledChanged: syncKeyOverlayWindow()
    readonly property PondData pondData: PondData {}
    property string settingsHotkey: readSavedSettingsHotkey()

    function readSavedSettingsHotkey(): string {
        const raw = pondData.read("pond-settings-hotkey.txt")
        if (raw === null || raw === undefined || raw === "")
            return settings.settingsHotkey
        return raw.trim().toLowerCase()
    }

    function setSettingsHotkey(hotkeyStr: string) {
        const cleaned = (hotkeyStr || "").trim().toLowerCase()
        settingsHotkey = cleaned
        if (settingsWindow)
            settingsWindow.settingsHotkey = cleaned
        pondData.write("pond-settings-hotkey.txt", cleaned)
    }

    function selectPondTheme(themeKey: string) {
        if ("setPondTheme" in bar)
            bar.setPondTheme(themeKey)
    }

    function ensureWifiPopup() {
        if (wifiPopup)
            return wifiPopup
        const comp = Qt.createComponent(Qt.resolvedUrl("WifiStackPopup.qml?rev=20261208_01"))
        if (comp.status !== Component.Ready) {
            console.warn("WifiStackPopup load error:", comp.errorString())
            return null
        }
        wifiPopup = comp.createObject(pondControls, {
            anchor: pondControls,
            theme: pondControls.theme,
            font: pondControls.theme.popup.font,
            style: pondControls.style,
            wifi: wifi,
            connections: connections,
            edge: pondControls.bar.edge,
            openDuration: pondControls.settings.popupOpenDuration,
            closeDuration: pondControls.settings.popupCloseDuration
        })
        return wifiPopup
    }

    onWifiButtonHoveredChanged: if (wifiButtonHovered) wifiHoverRetained = true
    onSoundButtonHoveredChanged: if (soundButtonHovered) wifiHoverRetained = false
    onCollapsedChanged: {
        wifiHoverRetained = false
        hoverHeightRetained = false
        displayedReveal = ""
        if (collapsed)
            osdOpen = false
    }
    onRequestedRevealChanged: Qt.callLater(syncReveal)

    function syncReveal() {
        if (requestedReveal === "") {
            displayedReveal = ""
            revealExitTimer.restart()
            return
        }
        revealExitTimer.stop()
        hoverHeightRetained = true
        displayedReveal = requestedReveal
    }

    function formatRate(bytesPerSec: real): string {
        const bits = Math.max(0, bytesPerSec) * 8
        if (bits < 1000)
            return "0 Kbps"
        const kbps = bits / 1000
        if (kbps < 1000)
            return `${kbps.toFixed(0)} Kbps`
        const mbps = kbps / 1000
        return `${mbps.toFixed(1)} Mbps`
    }

    function placePopupBottomAligned(pop: var) {
        const start = mapToGlobal(0, 0)
        const screen = pondControls.Screen
        const barWin = pondControls.Window.window
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - pop.width - settings.popupGap
            : start.x + cardWidth + settings.popupGap
        const minTop = screen.virtualY + margin
        const maxBottom = Math.min(
            screen.virtualY + screen.desktopAvailableHeight - margin,
            barWin ? (barWin.y + barWin.height) : (screen.virtualY + screen.desktopAvailableHeight - margin)
        )
        let py = start.y + height - pop.height
        py = Math.max(minTop, Math.min(py, maxBottom - pop.height))
        pop.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - pop.width - margin)))
        pop.y = Math.round(py)
    }

    function ensureAudioPopup() {
        if (audioPopup)
            return audioPopup
        const comp = Qt.createComponent(Qt.resolvedUrl("AudioPopup.qml?rev=20261208_01"))
        if (comp.status !== Component.Ready) {
            console.warn("AudioPopup load error:", comp.errorString())
            return null
        }
        audioPopup = comp.createObject(pondControls, {
            anchor: pondControls,
            theme: pondControls.theme,
            font: pondControls.theme.popup.font,
            style: pondControls.style,
            audio: audio,
            mic: mic,
            openDuration: pondControls.settings.popupOpenDuration,
            closeDuration: pondControls.settings.popupCloseDuration
        })
        return audioPopup
    }

    function ensureBluetoothPopup() {
        if (bluetoothPopup)
            return bluetoothPopup
        const comp = Qt.createComponent(Qt.resolvedUrl("BluetoothPopup.qml?rev=20261208_01"))
        if (comp.status !== Component.Ready) {
            console.warn("BluetoothPopup load error:", comp.errorString())
            return null
        }
        bluetoothPopup = comp.createObject(pondControls, {
            anchor: pondControls,
            theme: pondControls.theme,
            font: pondControls.theme.popup.font,
            style: pondControls.style,
            bt: btMonitor,
            openDuration: pondControls.settings.popupOpenDuration,
            closeDuration: pondControls.settings.popupCloseDuration
        })
        return bluetoothPopup
    }

    function openBluetooth() {
        if (wifiPopup)
            wifiPopup.close()
        if (audioPopup)
            audioPopup.close()
        const bp = ensureBluetoothPopup()
        if (!bp)
            return
        if (bp.visible) {
            bp.close()
            if ("activePopup" in bar && bar.activePopup === "bluetooth")
                bar.activePopup = ""
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "bluetooth"
        bp.openStack()
        placePopupBottomAligned(bp)
        Qt.callLater(() => {
            if (bp.visible)
                placePopupBottomAligned(bp)
        })
    }

    function toggleWifi() {
        if (audioPopup)
            audioPopup.close()
        if (bluetoothPopup)
            bluetoothPopup.close()
        const wp = ensureWifiPopup()
        if (!wp)
            return
        if (wp.visible) {
            wp.close()
            if ("activePopup" in bar && bar.activePopup === "wifi")
                bar.activePopup = ""
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "wifi"
        wp.openStack()
        placePopupBottomAligned(wp)
        Qt.callLater(() => {
            if (wp.visible)
                placePopupBottomAligned(wp)
        })
    }

    function toggleAudio() {
        if (wifiPopup)
            wifiPopup.close()
        if (bluetoothPopup)
            bluetoothPopup.close()
        const ap = ensureAudioPopup()
        if (!ap)
            return
        if (ap.visible) {
            ap.close()
            if ("activePopup" in bar && bar.activePopup === "audio")
                bar.activePopup = ""
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "audio"
        ap.openStack()
        placePopupBottomAligned(ap)
        Qt.callLater(() => {
            if (ap.visible)
                placePopupBottomAligned(ap)
        })
    }

    function ensureSettingsWindow() {
        if (wifiPopup)
            wifiPopup.close()
        if (audioPopup)
            audioPopup.close()
        if (bluetoothPopup)
            bluetoothPopup.close()
        if ("activePopup" in bar)
            bar.activePopup = ""
        if (!settingsWindow) {
            const screen = pondControls.Screen
            const comp = Qt.createComponent(Qt.resolvedUrl("SettingsWindow.qml?rev=20270101_01"))
            if (comp.status !== Component.Ready) {
                console.warn("SettingsWindow load error:", comp.errorString())
                return null
            }
            settingsWindow = comp.createObject(null, {
                style: pondControls.style,
                theme: pondControls.theme,
                barWindow: pondControls.Window.window,
                barController: pondControls.bar,
                area: Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height),
                themeSelectorCallback: key => pondControls.selectPondTheme(key),
                bluetoothCallback: () => pondControls.openBluetooth(),
                keybinds: ("keybinds" in pondControls.bar) ? pondControls.bar.keybinds : ({}),
                defaultKeybinds: ("defaultKeybinds" in pondControls.bar) ? pondControls.bar.defaultKeybinds : ({}),
                keybindChangeCallback: (id, hk) => {
                    if ("setKeybind" in pondControls.bar)
                        pondControls.bar.setKeybind(id, hk)
                },
                keybindResetCallback: () => {
                    if ("resetKeybinds" in pondControls.bar)
                        pondControls.bar.resetKeybinds()
                },
                recordingChangeCallback: rec => {
                    if ("recordingKeybind" in pondControls.bar)
                        pondControls.bar.recordingKeybind = !!rec
                },
                bt: btMonitor
            })
        }
        return settingsWindow
    }

    function toggleSettings() {
        const sw = ensureSettingsWindow()
        if (!sw)
            return
        if (sw.visible && !sw.trayOnlyMode) {
            sw.dismissOverlay("")
        } else {
            const screen = pondControls.Screen
            sw.area = Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
            sw.openOverlay()
        }
    }

    function ensureQuickLaunchWindow() {
        if (!quickLaunchWindow) {
            const screen = pondControls.Screen
            const comp = Qt.createComponent(Qt.resolvedUrl("QuickLaunchWindow.qml?rev=20261229_08"))
            if (comp.status !== Component.Ready) {
                console.warn("QuickLaunchWindow load error:", comp.errorString())
                return null
            }
            quickLaunchWindow = comp.createObject(null, {
                style: pondControls.style,
                theme: pondControls.theme,
                barWindow: pondControls.Window.window,
                barController: pondControls.bar,
                area: Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
            })
        }
        return quickLaunchWindow
    }

    function toggleQuickLaunch() {
        if (!quickLaunchEnabled)
            return
        if (wifiPopup) wifiPopup.close()
        if (audioPopup) audioPopup.close()
        if (bluetoothPopup) bluetoothPopup.close()
        if (settingsWindow && settingsWindow.visible)
            settingsWindow.dismissOverlay("")
        if ("activePopup" in bar)
            bar.activePopup = ""
        const ql = ensureQuickLaunchWindow()
        if (!ql)
            return
        if (ql.visible && ql.opened) {
            ql.closeLauncher()
        } else {
            const screen = pondControls.Screen
            ql.area = Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
            ql.openLauncher()
        }
    }

    function ensureKeyOverlayWindow() {
        if (!keyOverlayWindow) {
            const screen = pondControls.Screen
            const comp = Qt.createComponent(Qt.resolvedUrl("KeyOverlayWindow.qml?rev=20261230_05"))
            if (comp.status !== Component.Ready) {
                console.warn("KeyOverlayWindow load error:", comp.errorString())
                return null
            }
            keyOverlayWindow = comp.createObject(null, {
                style: pondControls.style,
                theme: pondControls.theme,
                area: Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height),
                overlayEnabled: pondControls.keyOverlayEnabled,
                overlaySize: pondControls.keyOverlaySize,
                overlayShape: pondControls.keyOverlayShape,
                overlayMode: pondControls.keyOverlayMode,
                durationMs: pondControls.keyOverlayDuration,
                bottomOffset: pondControls.keyOverlayBottomOffset,
                accentModifiers: pondControls.keyOverlayAccentModifiers,
                showRepeatCount: pondControls.keyOverlayShowRepeat,
                highContrast: pondControls.keyOverlayHighContrast,
                showMouse: pondControls.keyOverlayShowMouse
            })
        }
        return keyOverlayWindow
    }

    function syncKeyOverlayWindow() {
        if (keyOverlayEnabled) {
            const kw = ensureKeyOverlayWindow()
            if (kw) {
                const screen = pondControls.Screen
                kw.area = Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
                kw.overlayEnabled = true
            }
        } else if (keyOverlayWindow) {
            keyOverlayWindow.overlayEnabled = false
        }
    }

    function toggleKeyOverlay() {
        if ("toggleKeyOverlay" in bar)
            bar.toggleKeyOverlay()
    }

    function toggleTrayOnly() {
        const sw = ensureSettingsWindow()
        if (!sw)
            return
        if (sw.visible && sw.trayOnlyMode) {
            sw.dismissOverlay("")
            return
        }
        if (wifiPopup) wifiPopup.close()
        if (audioPopup) audioPopup.close()
        if (bluetoothPopup) bluetoothPopup.close()
        if ("activePopup" in bar)
            bar.activePopup = ""
        const screen = pondControls.Screen
        sw.area = Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
        sw.openTrayOnly()
    }

    function openCustomComponentEditor(instanceId: string) {
        const sw = ensureSettingsWindow()
        if (!sw || !("findCustomComponent" in pondControls.bar))
            return
        const inst = pondControls.bar.findCustomComponent(instanceId)
        if (!inst) {
            openSettingsPage("customize")
            return
        }
        if (!sw.visible) {
            const screen = pondControls.Screen
            sw.area = Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
            sw.openOverlay()
        }
        sw.openCustomEditor(inst.type, inst.id, inst.config)
    }

    function openSettingsPage(page: string) {
        const sw = ensureSettingsWindow()
        if (!sw)
            return
        if (sw.visible && sw.activePage === page) {
            sw.dismissOverlay("")
            return
        }
        if (!sw.visible) {
            const screen = pondControls.Screen
            sw.area = Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
            sw.openOverlay()
        }
        sw.activePage = page
    }

    function toggleCollapse() {
        if ("toggleCollapse" in bar)
            bar.toggleCollapse()
    }

    readonly property real baseTargetHeight: isEnabledOnBar ? style.lerp(expandedHeight, showInCompactCfg ? 168 : 0, heightProgress) : 0
    readonly property var installJobsList: ("installJobs" in bar && Array.isArray(bar.installJobs)) ? bar.installJobs : []
    property var activeDownloadJobs: []
    property var dismissedDownloadIds: ({})
    property bool scriptWinUpdating: false
    readonly property var combinedInstallJobs: {
        const out = []
        const seen = {}
        const base = installJobsList || []
        for (let i = 0; i < base.length; i++) {
            const j = base[i]
            if (!j || !j.jobId)
                continue
            if (dismissedDownloadIds[j.jobId])
                continue
            seen[j.jobId] = true
            out.push(j)
        }
        if (scriptWinUpdating && !seen["system-update"] && !dismissedDownloadIds["system-update"]) {
            seen["system-update"] = true
            out.push({
                jobId: "system-update",
                name: "Updating Windows",
                icon: "",
                status: "installing",
                progress: -1,
                removal: false,
                isDownload: false
            })
        }
        const dls = activeDownloadJobs || []
        for (let i = 0; i < dls.length; i++) {
            const d = dls[i]
            if (!d || !d.jobId || seen[d.jobId] || dismissedDownloadIds[d.jobId])
                continue
            seen[d.jobId] = true
            out.push(d)
        }
        return out
    }
    readonly property int installCount: combinedInstallJobs.length
    readonly property real installsHeight: (isEnabledOnBar && !beingDragged && installCount > 0)
        ? (8 + installsRows.implicitHeight) : 0
    readonly property real installsGap: installsHeight > 0 ? 6 : 0

    property bool kbOsdOpen: false
    readonly property int kbLayoutCount: (kbLang.layouts && kbLang.layouts.length > 0) ? kbLang.layouts.length : 1
    readonly property real kbCardNaturalHeight: 20 + kbLayoutCount * 28
    property real kbOsdHeight: (kbOsdOpen && isEnabledOnBar && osdEnabledCfg && !collapsed) ? kbCardNaturalHeight : 0
    readonly property real kbOsdGap: kbOsdHeight > 0 ? 6 * Math.min(1, kbOsdHeight / Math.max(1, kbCardNaturalHeight)) : 0

    property bool osdOpen: false
    property real osdHeight: (osdOpen && isEnabledOnBar && osdEnabledCfg && !collapsed) ? 38 : 0
    readonly property real osdGap: osdHeight > 0 ? 6 * (osdHeight / 38) : 0
    readonly property real targetHeight: isEnabledOnBar
        ? (installsHeight + installsGap + kbOsdHeight + kbOsdGap + osdHeight + osdGap + baseTargetHeight) : 0

    Behavior on expandedHeight {
        enabled: pondControls.collapseProgress <= 0.001
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }
    Behavior on osdHeight {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }
    Behavior on kbOsdHeight {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }

    implicitWidth: cardWidth
    implicitHeight: targetHeight
    width: implicitWidth
    height: targetHeight

    property bool osdReady: false
    property string osdMode: "volume" // "volume" | "brightness"
    property real osdLevel: 0
    property bool osdMuted: false
    property int lastKnownBrightness: -1
    property string lastKnownKbId: ""
    property bool floatingOsdOpen: false
    property bool floatingKbOsdOpen: false

    function findInstalledAppByName(appName: string): var {
        if (!appName)
            return null
        const low = appName.trim().toLowerCase()
        const list = installsAppLib.apps || []
        for (let i = 0; i < list.length; i++) {
            const a = list[i]
            if (!a || !a.name)
                continue
            const n = a.name.toLowerCase()
            if (n === low || (n.length >= 4 && low.indexOf(n) === 0) || (low.length >= 4 && n.indexOf(low) === 0))
                return a
        }
        return null
    }

    function dlMonitorScriptPath(): string {
        let p = Qt.resolvedUrl("monitor_downloads.py").toString()
        if (p.startsWith("file:///"))
            p = p.slice(8)
        else if (p.startsWith("file://"))
            p = p.slice(7)
        return decodeURIComponent(p).replace(/\//g, "\\")
    }

    function resolveDownloadAppIcon(appName: string): string {
        const apps = installsAppLib.apps || []
        const rev = installsAppLib.iconRevision
        const q = (appName || "").toLowerCase()
        if (!q)
            return ""
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            if (!a || !a.icon)
                continue
            const nm = (a.name || "").toLowerCase()
            if (nm === q || nm.indexOf(q) >= 0 || q.indexOf(nm) >= 0) {
                const raw = String(a.icon)
                return raw.startsWith("image://icon/") ? raw.replace(/\/\d+$/, "/" + rev) : raw
            }
        }
        return ""
    }

    function dismissInstallOrDownloadJob(jobId: string) {
        if (!jobId)
            return
        const nextDismissed = Object.assign({}, dismissedDownloadIds)
        nextDismissed[jobId] = true
        dismissedDownloadIds = nextDismissed
        activeDownloadJobs = (activeDownloadJobs || []).filter(d => d && d.jobId !== jobId)
        if ("dismissInstallJob" in pondControls.bar)
            pondControls.bar.dismissInstallJob(jobId)
    }

    Process {
        id: dlWatchProc
        format: "jsonLines"
        encoding: "utf-8"
        active: pondControls.isEnabledOnBar && !pondControls.beingDragged
        command: ["python", pondControls.dlMonitorScriptPath(), "--watch"]
        onReceived: val => {
            if (!val || typeof val !== "object")
                return
            pondControls.scriptWinUpdating = !!val.windowsUpdating
            const seenIds = {}
            if (pondControls.scriptWinUpdating)
                seenIds["system-update"] = true
            const list = []
            if (val.downloads && val.downloads.length > 0) {
                for (let i = 0; i < val.downloads.length; i++) {
                    const d = val.downloads[i]
                    if (!d)
                        continue
                    const dlId = "dl:" + String(d.id || i)
                    seenIds[dlId] = true
                    if (pondControls.dismissedDownloadIds[dlId])
                        continue
                    list.push({
                        jobId: dlId,
                        isDownload: true,
                        name: String(d.name || d.app || "Download"),
                        appName: String(d.app || "Browser"),
                        path: String(d.path || ""),
                        icon: pondControls.resolveDownloadAppIcon(String(d.app || "Browser")),
                        status: d.done ? "installed" : "installing",
                        progress: (typeof d.progress === "number") ? d.progress : -1,
                        removal: false
                    })
                }
            }
            // Prune dismissed IDs that are no longer emitted by monitor_downloads.py
            const curDismissed = pondControls.dismissedDownloadIds || {}
            let pruned = false
            const nextDismissed = {}
            for (const k in curDismissed) {
                if (seenIds[k])
                    nextDismissed[k] = true
                else
                    pruned = true
            }
            if (pruned)
                pondControls.dismissedDownloadIds = nextDismissed
            pondControls.activeDownloadJobs = list
        }
    }

    Process {
        id: dlRevealProc
    }

    function cardShapes(): var {
        if (!isEnabledOnBar || beingDragged || height <= 0.5)
            return []
        const out = []
        if (installsCard.visible && installsCard.height > 2) {
            const pi = installsCard.mapToItem(pondControls.bar, 0, 0)
            out.push({
                x: Math.round(pi.x),
                y: Math.round(pi.y),
                width: Math.round(installsCard.width),
                height: Math.round(installsCard.height),
                radius: Math.round(installsCard.radius)
            })
        }
        if (kbOsdCard.visible && kbOsdCard.height > 2) {
            const pk = kbOsdCard.mapToItem(pondControls.bar, 0, 0)
            out.push({
                x: Math.round(pk.x),
                y: Math.round(pk.y),
                width: Math.round(kbOsdCard.width),
                height: Math.round(kbOsdCard.height),
                radius: Math.round(kbOsdCard.radius)
            })
        }
        if (osdCard.visible && osdCard.height > 2) {
            const p0 = osdCard.mapToItem(pondControls.bar, 0, 0)
            out.push({
                x: Math.round(p0.x),
                y: Math.round(p0.y),
                width: Math.round(osdCard.width),
                height: Math.round(osdCard.height),
                radius: Math.round(osdCard.radius)
            })
        }
        const p1 = card.mapToItem(pondControls.bar, 0, 0)
        out.push({
            x: Math.round(p1.x),
            y: Math.round(p1.y),
            width: Math.round(card.width),
            height: Math.round(card.height),
            radius: Math.round(card.radius)
        })
        return out
    }

    function placeFloatingOsd(winPop: var) {
        if (!winPop)
            return
        const screen = pondControls.Screen
        const margin = 12
        const px = Math.round(screen.virtualX + (screen.width - winPop.width) / 2)
        const py = Math.round(screen.virtualY + screen.desktopAvailableHeight - winPop.height - margin - 24)
        winPop.x = px
        winPop.y = py
    }

    function showOsd(mode: string, level: real, muted: bool) {
        if (!osdReady || !isEnabledOnBar || !osdEnabledCfg)
            return
        if (mode === "volume" && (soundOpen || inlineSlider.hovered || inlineSlider.pressed))
            return
        if (mode === "brightness" && settingsOpen)
            return
        osdMode = mode
        osdLevel = Math.max(0, Math.min(1, level))
        osdMuted = muted
        if (collapsed || collapseProgress > 0.01) {
            osdOpen = false
            floatingOsdOpen = true
            placeFloatingOsd(floatingOsdWindow)
            floatingOsdWindow.show()
            osdHideTimer.restart()
            return
        }
        floatingOsdOpen = false
        floatingOsdWindow.hide()
        osdOpen = true
        osdHideTimer.restart()
    }

    function showKeyboardOsd() {
        if (!osdReady || !isEnabledOnBar || !osdEnabledCfg)
            return
        if (!kbLang.layouts || kbLang.layouts.length < 2)
            return
        if (collapsed || collapseProgress > 0.01) {
            kbOsdOpen = false
            floatingKbOsdOpen = true
            placeFloatingOsd(floatingKbOsdWindow)
            floatingKbOsdWindow.show()
            kbOsdHideTimer.restart()
            return
        }
        floatingKbOsdOpen = false
        floatingKbOsdWindow.hide()
        kbOsdOpen = true
        kbOsdHideTimer.restart()
    }

    Component.onCompleted: {
        ensureWifiPopup()
        ensureAudioPopup()
        ensureBluetoothPopup()
        osdReadyTimer.restart()
        if (keyOverlayEnabled)
            syncKeyOverlayWindow()
    }
    Component.onDestruction: {
        if (wifiPopup) {
            wifiPopup.hide()
            wifiPopup.destroy()
            wifiPopup = null
        }
        if (audioPopup) {
            audioPopup.hide()
            audioPopup.destroy()
            audioPopup = null
        }
        if (bluetoothPopup) {
            bluetoothPopup.hide()
            bluetoothPopup.destroy()
            bluetoothPopup = null
        }
        if (settingsWindow) {
            settingsWindow.destroy()
            settingsWindow = null
        }
        if (quickLaunchWindow) {
            quickLaunchWindow.hide()
            quickLaunchWindow.destroy()
            quickLaunchWindow = null
        }
        if (keyOverlayWindow) {
            keyOverlayWindow.hide()
            keyOverlayWindow.destroy()
            keyOverlayWindow = null
        }
        floatingOsdWindow.hide()
        floatingKbOsdWindow.hide()
    }

    Binding { target: pondControls.keyOverlayWindow; property: "overlayEnabled"; value: pondControls.keyOverlayEnabled; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "overlaySize"; value: pondControls.keyOverlaySize; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "overlayShape"; value: pondControls.keyOverlayShape; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "overlayMode"; value: pondControls.keyOverlayMode; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "durationMs"; value: pondControls.keyOverlayDuration; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "bottomOffset"; value: pondControls.keyOverlayBottomOffset; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "accentModifiers"; value: pondControls.keyOverlayAccentModifiers; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "showRepeatCount"; value: pondControls.keyOverlayShowRepeat; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "highContrast"; value: pondControls.keyOverlayHighContrast; when: pondControls.keyOverlayWindow !== null }
    Binding { target: pondControls.keyOverlayWindow; property: "showMouse"; value: pondControls.keyOverlayShowMouse; when: pondControls.keyOverlayWindow !== null }

    readonly property var activeKeybinds: ("keybinds" in bar) ? bar.keybinds : ({})
    readonly property bool isRecordingKeybind: ("recordingKeybind" in bar && bar.recordingKeybind)
        || (settingsWindow !== null && settingsWindow.recordingHotkey)

    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.settings || "")
        screen: "active"
        onActivated: pondControls.toggleSettings()
    }
    Hotkey {
        keys: (pondControls.isRecordingKeybind || !pondControls.quickLaunchEnabled) ? "" : (pondControls.activeKeybinds.quicklaunch || "")
        screen: "active"
        onActivated: pondControls.toggleQuickLaunch()
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.keyoverlay || "")
        screen: "active"
        onActivated: pondControls.toggleKeyOverlay()
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.systray || "")
        screen: "active"
        onActivated: pondControls.toggleTrayOnly()
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.appearance || "")
        screen: "active"
        onActivated: pondControls.openSettingsPage("appearance")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.wallpaper || "")
        screen: "active"
        onActivated: pondControls.openSettingsPage("wallpaper")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.keybinds || "")
        screen: "active"
        onActivated: pondControls.openSettingsPage("keybinds")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.information || "")
        screen: "active"
        onActivated: pondControls.openSettingsPage("information")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.audio || "")
        screen: "active"
        onActivated: pondControls.toggleAudio()
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.wifi || "")
        screen: "active"
        onActivated: pondControls.toggleWifi()
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.bluetooth || "")
        screen: "active"
        onActivated: pondControls.openBluetooth()
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.collapse || "")
        screen: "active"
        onActivated: pondControls.toggleCollapse()
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.clock || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("clock")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.battery || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("battery")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.weather || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("weather")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.notifications || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("notifications")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.obs || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("obs")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.obsRecord || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("obsRecord")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.obsStream || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("obsStream")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.gpu || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("gpu")
    }
    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.todo || "")
        screen: "active"
        onActivated: if ("hotkeyToggleRequested" in pondControls.bar) pondControls.bar.hotkeyToggleRequested("todo")
    }

    NetworkConnections { id: connections; signalInterval: 3000 }
    WifiNetworks { id: wifi; watching: pondControls.wifiOpen }
    AudioOutput {
        id: audio
        onVolumeChanged: pondControls.showOsd("volume", audio.volume / 100, audio.muted)
        onMutedChanged: pondControls.showOsd("volume", audio.volume / 100, audio.muted)
    }
    DisplayBrightness {
        id: brightnessOsd
        window: pondControls.Window.window
        onBrightnessChanged: {
            if (!brightnessOsd.available || brightnessOsd.brightness < 0)
                return
            const val = Math.round(brightnessOsd.brightness)
            if (!pondControls.osdReady) {
                pondControls.lastKnownBrightness = val
                return
            }
            if (pondControls.lastKnownBrightness < 0) {
                pondControls.lastKnownBrightness = val
                return
            }
            if (val !== pondControls.lastKnownBrightness) {
                pondControls.lastKnownBrightness = val
                pondControls.showOsd("brightness", val / 100, false)
            }
        }
    }
    AudioInput { id: mic }
    BluetoothMonitor { id: btMonitor; watching: pondControls.bluetoothOpen }
    LaunchpadApps { id: installsAppLib }
    KeyboardLanguage {
        id: kbLang
        updateInterval: 400
        onLanguageChanged: {
            const cur = (kbLang.layouts || []).find(l => l && l.current)
            const idStr = cur ? String(cur.id || "") : String(kbLang.language?.layout_name || "")
            if (!idStr)
                return
            if (!pondControls.osdReady || pondControls.lastKnownKbId === "") {
                pondControls.lastKnownKbId = idStr
                return
            }
            if (idStr !== pondControls.lastKnownKbId) {
                pondControls.lastKnownKbId = idStr
                pondControls.showKeyboardOsd()
            }
        }
    }
    NetworkTrafficMonitor {
        id: netTraffic
        interfaceName: "auto"
        updateInterval: pondControls.wifiMetricsVisible ? 1000 : 10000
    }

    Connections {
        target: pondControls.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in pondControls.bar) {
                if (pondControls.bar.activePopup !== "wifi" && pondControls.wifiPopup && pondControls.wifiPopup.visible)
                    pondControls.wifiPopup.close()
                if (pondControls.bar.activePopup !== "audio" && pondControls.audioPopup && pondControls.audioPopup.visible)
                    pondControls.audioPopup.close()
                if (pondControls.bar.activePopup !== "bluetooth" && pondControls.bluetoothPopup && pondControls.bluetoothPopup.visible)
                    pondControls.bluetoothPopup.close()
            }
        }
        function onKeybindsChanged() {
            if (pondControls.settingsWindow && "keybinds" in pondControls.bar)
                pondControls.settingsWindow.keybinds = pondControls.bar.keybinds
        }
        function onHotkeyToggleRequested(actionId) {
            if (actionId === "settings")
                pondControls.toggleSettings()
            else if (actionId === "audio")
                pondControls.toggleAudio()
            else if (actionId === "wifi")
                pondControls.toggleWifi()
            else if (actionId === "bluetooth")
                pondControls.openBluetooth()
        }
        function onSettingsPageRequested(page) {
            pondControls.openSettingsPage(page)
        }
        function onCustomComponentEditRequested(instanceId) {
            pondControls.openCustomComponentEditor(instanceId)
        }
    }

    Connections {
        target: pondControls.Window.window
        function onVisibleChanged() {
            if (!pondControls.Window.window?.visible) {
                if (pondControls.wifiPopup)
                    pondControls.wifiPopup.hide()
                if (pondControls.audioPopup)
                    pondControls.audioPopup.hide()
                if (pondControls.bluetoothPopup)
                    pondControls.bluetoothPopup.hide()
            }
        }
    }

    Timer {
        id: revealExitTimer
        interval: 80
        onTriggered: if (pondControls.requestedReveal === "") pondControls.hoverHeightRetained = false
    }

    Timer {
        id: osdReadyTimer
        interval: 1000
        onTriggered: {
            brightnessOsd.refresh()
            if (brightnessOsd.available && brightnessOsd.brightness >= 0)
                pondControls.lastKnownBrightness = Math.round(brightnessOsd.brightness)
            pondControls.osdReady = true
        }
    }

    Timer {
        id: brightnessPollTimer
        interval: 400
        repeat: true
        running: pondControls.osdReady && !pondControls.settingsOpen
        onTriggered: brightnessOsd.refresh()
    }

    Timer {
        id: osdHideTimer
        interval: 1500
        onTriggered: {
            pondControls.osdOpen = false
            pondControls.floatingOsdOpen = false
            floatingOsdWindow.hide()
        }
    }

    Timer {
        id: kbOsdHideTimer
        interval: 1400
        onTriggered: {
            pondControls.kbOsdOpen = false
            pondControls.floatingKbOsdOpen = false
            floatingKbOsdWindow.hide()
        }
    }

    // PondOS Installs Sidebar Card (matching shell/installs/SidebarCard.qml)
    PondCard {
        id: installsCard

        x: 0
        y: 0
        width: pondControls.cardWidth
        height: Math.round(pondControls.installsHeight)
        visible: pondControls.isEnabledOnBar && !pondControls.beingDragged && pondControls.installCount > 0 && height > 2
        style: pondControls.style
        collapseWidthProgress: pondControls.widthProgress
        radius: pondControls.style.lerp(12, pondControls.style.cardRadius, pondControls.widthProgress)
        interactiveHover: false

        Column {
            id: installsRows
            y: 4
            width: parent.width

            Repeater {
                model: pondControls.combinedInstallJobs

                delegate: Item {
                    id: jobRow

                    required property var modelData
                    required property int index

                    readonly property string jobId: String(modelData.jobId || "")
                    readonly property string jobName: String(modelData.name || "")
                    readonly property string jobStatus: String(modelData.status || "installing")
                    readonly property real jobProgress: (typeof modelData.progress === "number") ? modelData.progress : -1
                    readonly property string jobIcon: String(modelData.icon || "")
                    readonly property string jobPath: String(modelData.path || "")
                    readonly property bool isDownload: !!modelData.isDownload
                    readonly property bool isRemoval: !!modelData.removal
                    readonly property bool isSysUpdate: jobId === "system-update"
                    readonly property bool isDone: jobStatus === "installed" || jobStatus === "uninstalled" || jobStatus === "failed"
                    readonly property bool canRevealDownload: isDownload && jobStatus === "installed" && jobPath !== ""
                    readonly property var launchTarget: (!isDownload && jobStatus === "installed" && !isSysUpdate)
                        ? pondControls.findInstalledAppByName(jobName) : null
                    readonly property bool canLaunch: launchTarget !== null || canRevealDownload
                    readonly property bool isUninstall: jobStatus === "uninstalling" || jobStatus === "uninstalled"
                    readonly property bool installFailed: jobStatus === "failed" && !isRemoval && !isSysUpdate && !isDownload
                    readonly property bool canDismiss: isDone || isDownload || isSysUpdate
                    readonly property bool showDismiss: canDismiss && (jobHover.hovered || dismissHover.hovered)
                    readonly property string summary: isDownload
                        ? (jobStatus === "installed" ? "Downloaded" : (jobProgress < 0 ? "Downloading" : `Downloading ${Math.round(jobProgress * 100)}%`))
                        : (jobStatus === "installed" ? "Installed"
                            : jobStatus === "uninstalling" ? "Uninstalling"
                            : jobStatus === "uninstalled" ? "Uninstalled"
                            : installFailed ? "Failed to install."
                            : jobStatus === "failed" ? "Failed"
                            : jobProgress < 0 ? "Installing"
                            : `Installing ${Math.round(jobProgress * 100)}%`)

                    width: installsRows.width
                    height: Math.round(pondControls.style.lerp(installFailed ? 56 : isUninstall ? 50 : 40, 40, pondControls.widthProgress))

                    HoverHandler { id: jobHover }

                    // Expanded label + optional icon + click-to-launch
                    Item {
                        id: jobLine
                        x: 4
                        width: Math.max(0, parent.width - 48)
                        height: jobRow.installFailed ? 40 : parent.height
                        opacity: 1 - pondControls.style.ramp(pondControls.collapseProgress, 0, 0.3)
                        visible: opacity > 0.001

                        Rectangle {
                            anchors.fill: parent
                            radius: 8
                            color: (jobRow.canLaunch && launchHover.hovered) ? pondControls.style.workspaceHover : "transparent"
                            Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }

                        Image {
                            id: jobAppIcon
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            visible: status === Image.Ready && jobRow.jobIcon !== ""
                            source: jobRow.jobIcon
                            sourceSize: Qt.size(32, 32)
                            fillMode: Image.PreserveAspectFit
                        }

                        Text {
                            id: jobLabel
                            x: jobAppIcon.visible ? 32 : 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, parent.width - 10 - x)
                            text: jobRow.isUninstall ? `${jobRow.summary}\n${jobRow.jobName}` : jobRow.jobName
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            wrapMode: jobRow.isUninstall ? Text.WordWrap : Text.NoWrap
                            maximumLineCount: jobRow.isUninstall ? 2 : 1
                            color: pondControls.style.text
                            font.family: pondControls.style.bodyFontFamily
                            font.pixelSize: pondControls.style.fontCaption
                            font.weight: Font.Medium
                        }

                        Text {
                            visible: jobRow.installFailed
                            x: jobLabel.x
                            y: 34
                            width: jobLabel.width
                            text: jobRow.summary
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: pondControls.style.text
                            opacity: 0.68
                            font.family: pondControls.style.bodyFontFamily
                            font.pixelSize: pondControls.style.fontSmall
                        }

                        HoverHandler {
                            id: launchHover
                            cursorShape: jobRow.canLaunch ? Qt.PointingHandCursor : Qt.ArrowCursor
                        }

                        TapHandler {
                            enabled: jobRow.canLaunch
                            onTapped: {
                                if (jobRow.canRevealDownload) {
                                    dlRevealProc.command = ["explorer.exe", `/select,"${jobRow.jobPath}"`]
                                    dlRevealProc.start()
                                } else if (jobRow.launchTarget) {
                                    installsAppLib.launch(jobRow.launchTarget.id)
                                }
                                pondControls.dismissInstallOrDownloadJob(jobRow.jobId)
                            }
                        }
                    }

                    // Status indicator (right-aligned, or centered when collapsed)
                    PondUpdatesIndicator {
                        visible: jobRow.isSysUpdate && jobRow.jobStatus === "installing" && !jobRow.showDismiss
                        x: dismissBtn.x + (dismissBtn.width - width) / 2
                        y: (jobLine.height - height) / 2
                    }

                    PondInstallIndicator {
                        visible: !(jobRow.isSysUpdate && jobRow.jobStatus === "installing") && !jobRow.showDismiss
                        style: pondControls.style
                        status: jobRow.jobStatus
                        progress: jobRow.jobProgress
                        x: dismissBtn.x + (dismissBtn.width - width) / 2
                        y: (jobLine.height - height) / 2
                    }

                    // Dismiss button on hover (for finished jobs, downloads, and updates)
                    Item {
                        id: dismissBtn
                        x: parent.width - 40 - 4
                        y: (jobLine.height - height) / 2
                        width: 40
                        height: 40
                        visible: jobRow.canDismiss

                        Rectangle {
                            anchors.centerIn: parent
                            width: 26
                            height: 26
                            radius: 13
                            visible: jobRow.showDismiss
                            color: dismissHover.hovered ? pondControls.style.workspaceHover : "transparent"
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 11
                            height: 11
                            visible: jobRow.showDismiss
                            source: Qt.resolvedUrl("../Shared/assets/close.svg")
                            sourceSize: Qt.size(22, 22)
                            opacity: dismissHover.hovered ? 0.95 : 0.65
                        }

                        HoverHandler {
                            id: dismissHover
                            enabled: jobRow.canDismiss
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            enabled: jobRow.canDismiss
                            onTapped: pondControls.dismissInstallOrDownloadJob(jobRow.jobId)
                        }
                    }
                }
            }
        }
    }

    // Inline Keyboard Layout OSD PondCard above Brightness/Volume OSD (matching shell/KeyboardFeedback.qml)
    PondCard {
        id: kbOsdCard

        x: 0
        y: Math.round(pondControls.installsHeight + pondControls.installsGap)
        width: pondControls.cardWidth
        height: Math.round(pondControls.kbOsdHeight)
        visible: pondControls.isEnabledOnBar && !pondControls.beingDragged && height > 2
        opacity: Math.max(0, Math.min(1, pondControls.kbOsdHeight / Math.max(1, pondControls.kbCardNaturalHeight)))
        style: pondControls.style
        collapseWidthProgress: pondControls.widthProgress
        radius: pondControls.style.cardRadius
        interactiveHover: false

        Column {
            x: 14
            y: 12
            width: parent.width - 28
            spacing: 12

            Repeater {
                model: kbLang.layouts || []
                delegate: Item {
                    id: kbRow
                    required property var modelData
                    width: parent.width
                    height: 16

                    Text {
                        width: parent.width - 22
                        anchors.verticalCenter: parent.verticalCenter
                        text: kbRow.modelData.layout || kbRow.modelData.name || kbRow.modelData.code || ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: pondControls.style.text
                        opacity: kbRow.modelData.current ? 0.95 : 0.55
                        font.family: pondControls.style.bodyFontFamily
                        font.pixelSize: pondControls.style.fontCaption
                        font.weight: Font.Medium
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        radius: 7
                        color: pondControls.style.sidebarInnerOutline

                        Rectangle {
                            anchors.centerIn: parent
                            width: 10
                            height: 10
                            radius: 5
                            color: pondControls.style.text
                            visible: !!kbRow.modelData.current
                        }
                    }
                }
            }
        }
    }

    // Inline OSD PondCard above Controls (pushes widgets above upward cleanly)
    PondCard {
        id: osdCard

        x: 0
        y: Math.round(pondControls.installsHeight + pondControls.installsGap + pondControls.kbOsdHeight + pondControls.kbOsdGap)
        width: pondControls.cardWidth
        height: Math.round(pondControls.osdHeight)
        visible: pondControls.isEnabledOnBar && !pondControls.beingDragged && height > 2
        opacity: Math.max(0, Math.min(1, pondControls.osdHeight / 38))
        style: pondControls.style
        collapseWidthProgress: pondControls.widthProgress
        radius: pondControls.style.translucent ? Math.min(height / 2, 16) : pondControls.style.cardRadius
        interactiveHover: false

        Image {
            id: osdIcon
            x: pondControls.widthProgress > 0.5 ? Math.round((parent.width - width) / 2) : 12
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            source: Qt.resolvedUrl(
                pondControls.osdMode === "brightness"
                    ? "../Shared/assets/brightness.svg"
                    : (pondControls.osdMuted || pondControls.osdLevel <= 0.001
                        ? "../Shared/assets/volume-mute.svg"
                        : "../Shared/assets/sound.svg")
            )
            sourceSize: Qt.size(32, 32)
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            visible: pondControls.widthProgress < 0.35

            Repeater {
                model: 10
                delegate: Rectangle {
                    required property int index
                    readonly property int filledDots: pondControls.osdMuted ? 0 : Math.round(pondControls.osdLevel * 10)
                    width: 6
                    height: 6
                    radius: 3
                    antialiasing: true
                    color: pondControls.style.text
                    opacity: index < filledDots ? 0.95 : 0.25
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                }
            }
        }
    }

    PondCard {
        id: card

        x: 0
        y: Math.round(pondControls.installsHeight + pondControls.installsGap + pondControls.kbOsdHeight + pondControls.kbOsdGap + pondControls.osdHeight + pondControls.osdGap)
        width: pondControls.cardWidth
        height: Math.round(pondControls.baseTargetHeight)
        visible: pondControls.isEnabledOnBar && pondControls.baseTargetHeight > 0.5
        enabled: pondControls.isEnabledOnBar
        opacity: pondControls.beingDragged ? 0 : (pondControls.showInCompactCfg ? 1 : (1 - pondControls.heightProgress))
        style: pondControls.style
        collapseWidthProgress: pondControls.widthProgress
        contentClipped: false

        HoverHandler {
            id: cardHover
            onHoveredChanged: if (!hovered) pondControls.wifiHoverRetained = false
        }

        // Inline Sound Slider revealed on Sound hover
        PondSlider {
            id: inlineSlider
            z: 2
            x: 12
            y: 6
            width: 132
            height: 32
            style: pondControls.style
            trackColor: pondControls.style.sidebarSliderTrack
            externalValue: audio.volume / 100
            muted: audio.muted
            interactive: pondControls.soundSliderRequested
            hoverEnabled: pondControls.displayedReveal === "sound"
            visible: opacity > 0.001
            opacity: pondControls.displayedReveal === "sound" ? 1 : 0
            onMoved: audio.setVolume(Math.round(value * 100))

            Behavior on opacity { NumberAnimation { duration: pondControls.style.controlDuration; easing.type: Easing.OutCubic } }
        }

        // Wi-Fi Speed / Status metrics revealed on Wi-Fi hover
        Text {
            id: wifiStatusLabel
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            text: connections.primary.kind === "none" ? "Disconnected"
                : pondControls.captivePortal ? "Sign in required" : "No internet"
            color: pondControls.captivePortal ? pondControls.style.accent : pondControls.style.text
            opacity: pondControls.noInternet && pondControls.displayedReveal === "wifi"
                && pondControls.collapseProgress <= 0.001 ? (pondControls.captivePortal ? 0.95 : 0.65) : 0
            visible: opacity > 0.001
            font.family: pondControls.style.bodyFontFamily
            font.weight: Font.Medium
            font.pixelSize: pondControls.style.fontCaption

            Behavior on opacity { NumberAnimation { duration: pondControls.style.controlDuration; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                enabled: pondControls.captivePortal && wifiStatusLabel.visible
                cursorShape: Qt.PointingHandCursor
                onClicked: Qt.openUrlExternally("http://www.msftconnecttest.com/redirect")
            }
        }

        Row {
            id: wifiMetricsRow
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            height: 19
            spacing: 7
            opacity: !pondControls.noInternet && pondControls.displayedReveal === "wifi"
                && pondControls.collapseProgress <= 0.001 ? 1 : 0
            visible: opacity > 0.001

            Behavior on opacity { NumberAnimation { duration: pondControls.style.controlDuration; easing.type: Easing.OutCubic } }

            Row {
                spacing: 3
                opacity: 0.7
                Image {
                    width: 13
                    height: 13
                    anchors.verticalCenter: parent.verticalCenter
                    source: Qt.resolvedUrl("../Shared/assets/wifi/upload.svg")
                    sourceSize: Qt.size(26, 26)
                }
                Text {
                    text: pondControls.formatRate(netTraffic.data.uploadRate ?? 0)
                    color: pondControls.style.text
                    font.family: pondControls.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: pondControls.style.fontSmall
                }
            }

            PondDivider {
                style: pondControls.style
                orientation: Qt.Vertical
                height: 13
                anchors.verticalCenter: parent.verticalCenter
                dividerColor: pondControls.style.sidebarForeground
                opacity: 0.24
            }

            Row {
                spacing: 3
                opacity: 0.7
                Image {
                    width: 13
                    height: 13
                    anchors.verticalCenter: parent.verticalCenter
                    source: Qt.resolvedUrl("../Shared/assets/wifi/download.svg")
                    sourceSize: Qt.size(26, 26)
                }
                Text {
                    text: pondControls.formatRate(netTraffic.data.downloadRate ?? 0)
                    color: pondControls.style.text
                    font.family: pondControls.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: pondControls.style.fontSmall
                }
            }
        }

        readonly property string wifiAsset: {
            if (connections.primary.kind === "none")
                return "../Shared/assets/wifi/disconnected.svg"
            if (connections.primary.kind === "ethernet")
                return pondControls.noInternet ? "../Shared/assets/wifi/ethernet-no-internet.svg" : "../Shared/assets/wifi/ethernet.svg"
            if (pondControls.noInternet)
                return "../Shared/assets/wifi/no-internet.svg"
            let sig = Number(connections.primary.signal ?? -1)
            if (sig < 0)
                return "../Shared/assets/wifi/signal-3.svg"
            if (sig >= 66)
                return "../Shared/assets/wifi/signal-3.svg"
            if (sig >= 33)
                return "../Shared/assets/wifi/signal-2.svg"
            return "../Shared/assets/wifi/signal-1.svg"
        }

        readonly property string soundAsset: audio.muted
            ? "../Shared/assets/volume-mute.svg"
            : "../Shared/assets/sound.svg"

        // 4 Horizontal buttons (expanded) + 4 Vertical buttons (collapsed)
        Repeater {
            model: 8

            delegate: Item {
                id: ctrlBtn

                required property int index
                readonly property bool isVert: index >= 4
                readonly property int slot: isVert ? index - 4 : index
                readonly property bool selected: slot === 0 ? pondControls.wifiOpen
                    : slot === 1 ? pondControls.soundOpen
                    : slot === 2 && pondControls.settingsOpen

                opacity: isVert
                    ? (pondControls.style.ramp(pondControls.collapseProgress, 0.56, 0.88) * pondControls.style.clamp01((y + 8) / 12))
                    : (1.0 - pondControls.style.ramp(pondControls.collapseProgress, 0.24, 0.56))
                visible: opacity > 0.001
                enabled: opacity > 0.5

                x: isVert ? 4 : [4, 42, 78, 114][slot] - 110 * pondControls.widthProgress
                y: isVert ? card.height - 44 - (3 - slot) * 40 : card.height - 44
                width: isVert ? 40 : (slot === 0 || slot === 3 ? 38 : 36)
                height: 40

                Rectangle {
                    readonly property real outerCorner: Math.max(pondControls.style.radiusXs, card.radius - 4)
                    anchors.fill: parent
                    topLeftRadius: ctrlBtn.slot === 0 ? outerCorner : pondControls.style.radiusXs
                    topRightRadius: ctrlBtn.isVert ? (ctrlBtn.slot === 0 ? outerCorner : pondControls.style.radiusXs) : (ctrlBtn.slot === 3 ? outerCorner : pondControls.style.radiusXs)
                    bottomLeftRadius: ctrlBtn.isVert ? (ctrlBtn.slot === 3 ? outerCorner : pondControls.style.radiusXs) : (ctrlBtn.slot === 0 ? outerCorner : pondControls.style.radiusXs)
                    bottomRightRadius: ctrlBtn.slot === 3 ? outerCorner : pondControls.style.radiusXs
                    color: ctrlBtn.selected ? pondControls.style.sidebarButtonSelected
                        : ctrlHover.hovered ? pondControls.style.sidebarButtonHover : pondControls.style.sidebarButtonRest
                    Behavior on color { ColorAnimation { duration: pondControls.style.controlDuration; easing.type: Easing.OutCubic } }
                }

                Image {
                    anchors.centerIn: parent
                    readonly property bool isWifiSignal: ctrlBtn.slot === 0 && card.wifiAsset.indexOf("signal-") >= 0
                    width: ctrlBtn.slot === 3 ? 11 : 14
                    height: ctrlBtn.slot === 3 ? 13 : (isWifiSignal ? 10.5 : 14)
                    source: Qt.resolvedUrl(
                        ctrlBtn.slot === 0 ? card.wifiAsset
                        : ctrlBtn.slot === 1 ? card.soundAsset
                        : ctrlBtn.slot === 2 ? "../Shared/assets/settings.svg"
                        : "../Shared/assets/navigation/collapse.svg"
                    )
                    rotation: ctrlBtn.slot === 3 ? (pondControls.collapsed ? -90 : 90) : 0
                    sourceSize: Qt.size(28, 28)
                    fillMode: Image.PreserveAspectFit
                    opacity: ctrlBtn.selected || ctrlHover.hovered || (pondControls.style.translucent && !pondControls.soundSliderRequested) ? 1.0 : 0.6
                    layer.enabled: pondControls.style.isLight
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: pondControls.style.sidebarForeground
                    }
                }

                WheelHandler {
                    enabled: ctrlBtn.slot === 1
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const step = (event.inverted ? -1 : 1) * (event.angleDelta.y > 0 ? 2 : -2)
                        audio.setVolume(Math.max(0, Math.min(100, Math.round(audio.volume + step))))
                    }
                }

                HoverHandler {
                    id: ctrlHover
                    cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: {
                        if (ctrlBtn.slot === 0) pondControls.wifiButtonHovered = hovered
                        else if (ctrlBtn.slot === 1) pondControls.soundButtonHovered = hovered
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (ctrlBtn.slot === 0) {
                            pondControls.toggleWifi()
                        } else if (ctrlBtn.slot === 1) {
                            if (mouse.button === Qt.RightButton)
                                audio.toggleMute()
                            else
                                pondControls.toggleAudio()
                        } else if (ctrlBtn.slot === 2) {
                            pondControls.toggleSettings()
                        } else {
                            pondControls.toggleCollapse()
                        }
                    }
                }
            }
        }
    }

    // Keep Wi-Fi CardStack popup anchored as its height animates when opening or pushing/popping cards
    Connections {
        target: pondControls.wifiPopup
        function onHeightChanged() {
            if (pondControls.wifiPopup && pondControls.wifiPopup.visible)
                pondControls.placePopupBottomAligned(pondControls.wifiPopup)
        }
        function onVisibleChanged() {
            if (pondControls.wifiPopup && pondControls.wifiPopup.visible)
                pondControls.placePopupBottomAligned(pondControls.wifiPopup)
            else if (pondControls.wifiPopup && !pondControls.wifiPopup.visible && "activePopup" in pondControls.bar && pondControls.bar.activePopup === "wifi")
                pondControls.bar.activePopup = ""
        }
    }

    Connections {
        target: pondControls.audioPopup
        function onHeightChanged() {
            if (pondControls.audioPopup && pondControls.audioPopup.visible)
                pondControls.placePopupBottomAligned(pondControls.audioPopup)
        }
        function onVisibleChanged() {
            if (pondControls.audioPopup && pondControls.audioPopup.visible)
                pondControls.placePopupBottomAligned(pondControls.audioPopup)
            else if (pondControls.audioPopup && !pondControls.audioPopup.visible && "activePopup" in pondControls.bar && pondControls.bar.activePopup === "audio")
                pondControls.bar.activePopup = ""
        }
    }

    Connections {
        target: pondControls.bluetoothPopup
        function onHeightChanged() {
            if (pondControls.bluetoothPopup && pondControls.bluetoothPopup.visible)
                pondControls.placePopupBottomAligned(pondControls.bluetoothPopup)
        }
        function onVisibleChanged() {
            if (pondControls.bluetoothPopup && pondControls.bluetoothPopup.visible)
                pondControls.placePopupBottomAligned(pondControls.bluetoothPopup)
            else if (pondControls.bluetoothPopup && !pondControls.bluetoothPopup.visible && "activePopup" in pondControls.bar && pondControls.bar.activePopup === "bluetooth")
                pondControls.bar.activePopup = ""
        }
    }

    // Floating Brightness / Volume OSD popup when sidebar is collapsed (matching shell/BrightnessFeedback.qml)
    PopupWindow {
        id: floatingOsdWindow

        width: pondControls.style.cardExpandedWidth + 24
        height: 60
        color: "transparent"
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput

        PondCard {
            anchors.centerIn: parent
            width: pondControls.style.cardExpandedWidth
            height: 36
            style: pondControls.style
            radius: pondControls.style.cardRadius
            interactiveHover: false

            Image {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                source: Qt.resolvedUrl(
                    pondControls.osdMode === "brightness"
                        ? "../Shared/assets/brightness.svg"
                        : (pondControls.osdMuted || pondControls.osdLevel <= 0.001
                            ? "../Shared/assets/volume-mute.svg"
                            : "../Shared/assets/sound.svg")
                )
                sourceSize: Qt.size(32, 32)
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Repeater {
                    model: 10
                    delegate: Rectangle {
                        required property int index
                        readonly property int filledDots: pondControls.osdMuted ? 0 : Math.round(pondControls.osdLevel * 10)
                        width: 6
                        height: 6
                        radius: 3
                        antialiasing: true
                        color: pondControls.style.text
                        opacity: index < filledDots ? 0.95 : 0.25
                    }
                }
            }
        }
    }

    // Floating Keyboard Layout OSD popup when sidebar is collapsed (matching shell/KeyboardFeedback.qml)
    PopupWindow {
        id: floatingKbOsdWindow

        width: pondControls.style.cardExpandedWidth + 24
        height: pondControls.kbCardNaturalHeight + 24
        color: "transparent"
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput

        PondCard {
            anchors.centerIn: parent
            width: pondControls.style.cardExpandedWidth
            height: pondControls.kbCardNaturalHeight
            style: pondControls.style
            radius: pondControls.style.cardRadius
            interactiveHover: false

            Column {
                x: 14
                y: 12
                width: parent.width - 28
                spacing: 12

                Repeater {
                    model: kbLang.layouts || []
                    delegate: Item {
                        id: fKbRow
                        required property var modelData
                        width: parent.width
                        height: 16

                        Text {
                            width: parent.width - 22
                            anchors.verticalCenter: parent.verticalCenter
                            text: fKbRow.modelData.layout || fKbRow.modelData.name || fKbRow.modelData.code || ""
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: pondControls.style.text
                            opacity: fKbRow.modelData.current ? 0.95 : 0.55
                            font.family: pondControls.style.bodyFontFamily
                            font.pixelSize: pondControls.style.fontCaption
                            font.weight: Font.Medium
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 14
                            radius: 7
                            color: pondControls.style.sidebarInnerOutline

                            Rectangle {
                                anchors.centerIn: parent
                                width: 10
                                height: 10
                                radius: 5
                                color: pondControls.style.text
                                visible: !!fKbRow.modelData.current
                            }
                        }
                    }
                }
            }
        }
    }

    // Keep AvailableUpdates active from startup (unless user opted out) & sync system-update Installs card
    readonly property bool bgUpdatesEnabled: ("backgroundUpdatesEnabled" in bar) ? !!bar.backgroundUpdatesEnabled : true
    readonly property int backgroundUpdateCount: backgroundUpdates.count
    property bool trackedSysUpdateInstalling: false

    AvailableUpdates {
        id: backgroundUpdates
        windowsUpdate: pondControls.bgUpdatesEnabled
        winget: pondControls.bgUpdatesEnabled
        scoop: pondControls.bgUpdatesEnabled
        onSourcesChanged: {
            const srcs = sources || []
            const activeSrc = srcs.find(s => s && s.installing)
            const installingNow = !!activeSrc
            if (installingNow && !pondControls.trackedSysUpdateInstalling) {
                pondControls.trackedSysUpdateInstalling = true
                if ("startInstallJob" in pondControls.bar)
                    pondControls.bar.startInstallJob("system-update", `Updating ${activeSrc.name || "system"}`, "", false)
            } else if (!installingNow && pondControls.trackedSysUpdateInstalling) {
                pondControls.trackedSysUpdateInstalling = false
                if ("finishInstallJob" in pondControls.bar)
                    pondControls.bar.finishInstallJob("system-update", true)
            }
        }
    }
}

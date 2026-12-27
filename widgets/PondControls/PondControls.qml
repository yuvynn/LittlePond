pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../PondShared"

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

    readonly property var essEntry: ("essentialConfigMap" in bar && bar.essentialConfigMap && ("PondControls" in bar.essentialConfigMap))
        ? bar.essentialConfigMap.PondControls : null
    readonly property var essCfg: essEntry ? essEntry.config : null
    readonly property bool isEnabledOnBar: essEntry ? !!essEntry.present : true
    readonly property bool wifiHoverCfg: (essCfg && ("wifiHoverEnabled" in essCfg)) ? !!essCfg.wifiHoverEnabled : true
    readonly property bool soundHoverCfg: (essCfg && ("soundHoverEnabled" in essCfg)) ? !!essCfg.soundHoverEnabled : true
    readonly property bool osdEnabledCfg: (essCfg && ("osdEnabled" in essCfg)) ? !!essCfg.osdEnabled : true
    readonly property bool showInCompactCfg: (essCfg && ("showInCompact" in essCfg)) ? (essCfg.showInCompact !== false) : true
    readonly property bool beingDragged: ("customDragMovingId" in bar) && bar.customDragMovingId === "ess_PondControls"

    property bool wifiHoverRetained: false
    property bool wifiButtonHovered: false
    property bool soundButtonHovered: false
    property bool hoverHeightRetained: false
    property string displayedReveal: ""

    readonly property bool wifiHovered: wifiButtonHovered || (wifiHoverRetained && cardHover.hovered)
    readonly property bool soundHovered: soundButtonHovered || inlineSlider.hovered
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
    readonly property bool noInternet: connections.primary.kind === "none"
        || (connections.primary.connectivity !== "internet" && connections.primary.kind !== "none")
    property real expandedHeight: hoverHeightRetained ? 80 : 48

    property var wifiPopup: null
    property var audioPopup: null
    property var bluetoothPopup: null
    property Window settingsWindow: null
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
            const comp = Qt.createComponent(Qt.resolvedUrl("SettingsWindow.qml?rev=20261225_01"))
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
    property bool osdOpen: false
    property real osdHeight: (osdOpen && isEnabledOnBar && osdEnabledCfg) ? 38 : 0
    readonly property real osdGap: osdHeight > 0 ? 6 * (osdHeight / 38) : 0
    readonly property real targetHeight: isEnabledOnBar ? (baseTargetHeight + osdHeight + osdGap) : 0

    Behavior on expandedHeight {
        enabled: pondControls.collapseProgress <= 0.001
        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
    }
    Behavior on osdHeight {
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

    function cardShapes(): var {
        if (!isEnabledOnBar || beingDragged || height <= 0.5)
            return []
        const out = []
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

    function showOsd(mode: string, level: real, muted: bool) {
        if (!osdReady || !isEnabledOnBar || !osdEnabledCfg || collapsed || collapseProgress > 0.01)
            return
        if (mode === "volume" && (soundOpen || inlineSlider.hovered))
            return
        if (mode === "brightness" && settingsOpen)
            return
        osdMode = mode
        osdLevel = Math.max(0, Math.min(1, level))
        osdMuted = muted
        osdOpen = true
        osdHideTimer.restart()
    }

    Component.onCompleted: {
        ensureWifiPopup()
        ensureAudioPopup()
        ensureBluetoothPopup()
        osdReadyTimer.restart()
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
    }

    readonly property var activeKeybinds: ("keybinds" in bar) ? bar.keybinds : ({})
    readonly property bool isRecordingKeybind: ("recordingKeybind" in bar && bar.recordingKeybind)
        || (settingsWindow !== null && settingsWindow.recordingHotkey)

    Hotkey {
        keys: pondControls.isRecordingKeybind ? "" : (pondControls.activeKeybinds.settings || "")
        screen: "active"
        onActivated: pondControls.toggleSettings()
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

    NetworkConnections { id: connections }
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
        running: pondControls.osdReady && !pondControls.settingsOpen && !pondControls.collapsed
        onTriggered: brightnessOsd.refresh()
    }

    Timer {
        id: osdHideTimer
        interval: 1800
        onTriggered: pondControls.osdOpen = false
    }

    // Inline OSD PondCard above PondControls (pushes widgets above upward cleanly)
    PondCard {
        id: osdCard

        x: 0
        y: 0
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
                    ? "../PondShared/assets/brightness.svg"
                    : (pondControls.osdMuted || pondControls.osdLevel <= 0.001
                        ? "../PondShared/assets/volume-mute.svg"
                        : "../PondShared/assets/sound.svg")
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
        y: Math.round(pondControls.osdHeight + pondControls.osdGap)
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
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            text: connections.primary.kind === "none" ? "Disconnected" : "No internet"
            color: pondControls.style.text
            opacity: pondControls.noInternet && pondControls.displayedReveal === "wifi"
                && pondControls.collapseProgress <= 0.001 ? 0.65 : 0
            visible: opacity > 0.001
            font.family: pondControls.style.bodyFontFamily
            font.weight: Font.Medium
            font.pixelSize: pondControls.style.fontCaption

            Behavior on opacity { NumberAnimation { duration: pondControls.style.controlDuration; easing.type: Easing.OutCubic } }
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
                    source: Qt.resolvedUrl("../PondShared/assets/wifi/upload.svg")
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
                    source: Qt.resolvedUrl("../PondShared/assets/wifi/download.svg")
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
                return "../PondShared/assets/wifi/disconnected.svg"
            if (connections.primary.kind === "ethernet")
                return pondControls.noInternet ? "../PondShared/assets/wifi/ethernet-no-internet.svg" : "../PondShared/assets/wifi/ethernet.svg"
            if (pondControls.noInternet)
                return "../PondShared/assets/wifi/no-internet.svg"
            let sig = Number(connections.primary.signal ?? -1)
            if (sig < 0 && wifi.networks) {
                for (let i = 0; i < wifi.networks.length; i++) {
                    if (wifi.networks[i] && wifi.networks[i].connected) {
                        sig = Number(wifi.networks[i].quality ?? 0)
                        break
                    }
                }
            }
            if (sig >= 66)
                return "../PondShared/assets/wifi/signal-3.svg"
            if (sig >= 33)
                return "../PondShared/assets/wifi/signal-2.svg"
            return "../PondShared/assets/wifi/signal-1.svg"
        }

        readonly property string soundAsset: audio.muted
            ? "../PondShared/assets/volume-mute.svg"
            : "../PondShared/assets/sound.svg"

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

                opacity: isVert ? (pondControls.collapsed ? pondControls.style.clamp01((y + 8) / 12) : 0)
                    : (pondControls.collapsed ? 0 : 1)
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
                    width: ctrlBtn.slot === 3 ? 11 : 14
                    height: ctrlBtn.slot === 3 ? 13 : 14
                    source: Qt.resolvedUrl(
                        ctrlBtn.slot === 0 ? card.wifiAsset
                        : ctrlBtn.slot === 1 ? card.soundAsset
                        : ctrlBtn.slot === 2 ? "../PondShared/assets/settings.svg"
                        : "../PondShared/assets/navigation/collapse.svg"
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

    // Keep AvailableUpdates active from startup so updates are already populated before Settings opens
    readonly property int backgroundUpdateCount: backgroundUpdates.count
    AvailableUpdates {
        id: backgroundUpdates
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Yasb
import Yasb.Common
import Yasb.Themes
import "../Shared"
import "../Shared/WinAccent"
import "../CustomComponents"

// Full-screen PondOS Settings & Power Session Overlay.
// Includes: Top System Tray, 2x2 Category Grid (Appearance, Bluetooth, System, Information),
// 4 Power Menu SessionButtons (Lock screen, Sleep, Restart, Power off),
// Right-edge Vertical Power Profile Selector, and modal subpages.
PopupWindow {
    id: win

    required property PondStyle style
    required property Theme theme
    required property rect area
    required property var barWindow
    property var barController: null
    property var themeSelectorCallback: null
    property var bluetoothCallback: null
    property var bt: null
    property var keybinds: ({})
    property var defaultKeybinds: ({})
    property var keybindChangeCallback: null
    property var keybindResetCallback: null
    property var recordingChangeCallback: null
    property bool keybindsSubPopupOpen: false
    property string recordingActionId: ""
    readonly property bool recordingHotkey: recordingActionId !== "" || keybindsSubPopupOpen
    onRecordingHotkeyChanged: if (recordingChangeCallback) recordingChangeCallback(recordingHotkey)

    property bool opened: false
    property string activePage: "" // "", "appearance", "wallpaper", "system", "keybinds", "pinnedApps", "quickLaunch", "keyOverlay", "idleIndicators", "customize", "customizeEdit", "information", "updates"
    readonly property bool inCustomizeMode: opened && (activePage === "customize" || activePage === "customizeEdit") && !trayOnlyMode
    readonly property bool barIsLeft: !barController || !("edge" in barController) || barController.edge !== "right"
    readonly property real barStripWidth: {
        if (barWindow && barWindow.width > 0) {
            if (barIsLeft)
                return Math.max(barWindow.width, (barWindow.x - win.x) * 2 + barWindow.width)
            return Math.max(barWindow.width, (win.x + win.width - (barWindow.x + barWindow.width)) * 2 + barWindow.width)
        }
        return barController && ("cardWidth" in barController) ? (barController.cardWidth + 16) : 172
    }
    readonly property real barOriginX: win.barWindow ? (win.barWindow.x - win.x) : 0
    readonly property real barOriginY: win.barWindow ? (win.barWindow.y - win.y) : 8
    readonly property real cardOriginX: barOriginX + ((win.barController && "leftPadding" in win.barController) ? win.barController.leftPadding : 8)
    readonly property real cardOriginY: barOriginY + ((win.barController && "topPadding" in win.barController) ? win.barController.topPadding : 0)

    property string editingCustomType: "chronograph"
    property string editingInstanceId: ""
    property var editingCustomConfig: ({})

    property bool dragCardActive: false
    property string dragMovingInstanceId: ""
    property string dragCardType: ""
    property var dragCardConfig: ({})
    property real dragCardX: 0
    property real dragCardY: 0
    property real dragCardW: 156
    property real dragCardH: 156

    onInCustomizeModeChanged: {
        if (barController && "sidebarEditMode" in barController)
            barController.sidebarEditMode = inCustomizeMode
        if (!inCustomizeMode)
            cancelCustomDrag()
    }

    function openCustomEditor(type: string, instanceId: string, cfg: var) {
        editingCustomType = type || "chronograph"
        editingInstanceId = instanceId || ""
        editingCustomConfig = customCatalog.cloneConfig(editingCustomType, cfg)
        activePage = "customizeEdit"
    }

    function updateEditingConfigKey(key: string, val: var) {
        const next = Object.assign({}, editingCustomConfig)
        next[key] = val
        editingCustomConfig = next
        if (editingInstanceId !== "" && barController && "updateCustomComponent" in barController)
            barController.updateCustomComponent(editingInstanceId, next)
    }

    function startCustomDrag(type: string, cfg: var, winX: real, winY: real, movingId: string) {
        const tpl = customCatalog.getTemplate(type)
        dragMovingInstanceId = movingId || ""
        dragCardType = type
        dragCardConfig = customCatalog.cloneConfig(type, cfg)
        dragCardW = 156
        dragCardH = tpl ? tpl.expandedHeight : 96
        dragCardX = winX
        dragCardY = winY
        dragCardActive = true
        if (barController && "updateCustomDragPosition" in barController)
            barController.updateCustomDragPosition(win.x + winX, win.y + winY, dragCardType, dragCardConfig, dragMovingInstanceId)
    }

    function moveCustomDrag(winX: real, winY: real) {
        if (!dragCardActive)
            return
        dragCardX = winX
        dragCardY = winY
        if (barController && "updateCustomDragPosition" in barController)
            barController.updateCustomDragPosition(win.x + winX, win.y + winY, dragCardType, dragCardConfig, dragMovingInstanceId)
    }

    function finishCustomDrag() {
        if (!dragCardActive)
            return
        dragCardActive = false
        dragMovingInstanceId = ""
        if (barController && "commitCustomDrag" in barController) {
            const committedId = barController.commitCustomDrag()
            if (committedId && activePage === "customizeEdit" && editingInstanceId === "")
                editingInstanceId = committedId
        }
    }

    function cancelCustomDrag() {
        if (dragCardActive)
            dragCardActive = false
        dragMovingInstanceId = ""
        if (barController && "endCustomDrag" in barController)
            barController.endCustomDrag()
    }
    property int revealStep: -1
    property string pendingPowerAction: ""
    property bool infoProbedThisSession: false
    property var infoCache: readInfoCache()

    readonly property PondData pondData: PondData {}

    function readInfoCache(): var {
        const defaults = ({
            os: "Windows 11",
            host: "Reading...",
            board: "Reading...",
            cpu: "Reading...",
            gpu: "Reading...",
            memory: "Reading...",
            disk: "Reading..."
        })
        const raw = pondData.read("pond-sysinfo.json")
        if (raw && raw.trim().length > 0) {
            try {
                const parsed = JSON.parse(raw)
                if (parsed && typeof parsed === "object")
                    return Object.assign({}, defaults, parsed)
            } catch (e) {}
        }
        return defaults
    }

    property bool trayOnlyMode: false
    readonly property bool cardsOpen: opened && activePage === "" && !trayOnlyMode
    readonly property bool trayVisible: opened && (cardsOpen || trayOnlyMode)
    readonly property bool modalOpen: opened && activePage !== "" && !trayOnlyMode

    // Keyboard navigation state for Settings Menu (""), System ("system"), and Appearance ("appearance")
    property int menuFocusIndex: -1
    property int lastMenuFocusIndex: 0
    property bool keyboardNavUsed: false

    function focusKeyboardNav() {
        Qt.callLater(() => {
            if (win.visible && win.opened && !win.recordingHotkey
                && (win.cardsOpen || win.activePage === "system" || win.activePage === "appearance")) {
                navKeyHandler.forceActiveFocus()
            }
        })
    }

    function handleMainMenuKey(key: int, modifiers: int): bool {
        if (!win.cardsOpen)
            return false
        const hasUp = updateBar.shown
        const maxIdx = hasUp ? 11 : 10
        const count = maxIdx + 1
        const isBacktab = (key === Qt.Key_Backtab) || (key === Qt.Key_Tab && !!(modifiers & Qt.ShiftModifier))
        const isTab = (key === Qt.Key_Tab) && !(modifiers & Qt.ShiftModifier)

        if (isTab) {
            win.keyboardNavUsed = true
            win.menuFocusIndex = win.menuFocusIndex < 0 ? 0 : ((win.menuFocusIndex + 1) % count)
            return true
        }
        if (isBacktab) {
            win.keyboardNavUsed = true
            win.menuFocusIndex = win.menuFocusIndex < 0 ? maxIdx : ((win.menuFocusIndex - 1 + count) % count)
            return true
        }
        if (key === Qt.Key_Right || key === Qt.Key_Left || key === Qt.Key_Up || key === Qt.Key_Down) {
            win.keyboardNavUsed = true
            if (win.menuFocusIndex < 0 || win.menuFocusIndex > maxIdx) {
                win.menuFocusIndex = (key === Qt.Key_Up) ? maxIdx : 0
                return true
            }
            const cur = win.menuFocusIndex
            const map = {
                0:  { R: 1,  D: 2,             L: 8,  U: hasUp ? 11 : 2 },
                1:  { R: 4,  D: 3,             L: 0,  U: hasUp ? 11 : 3 },
                2:  { R: 3,  D: hasUp ? 11 : 0, L: 10, U: 0 },
                3:  { R: 6,  D: hasUp ? 11 : 1, L: 2,  U: 1 },
                4:  { R: 8,  D: 5,             L: 1,  U: 7 },
                5:  { R: 9,  D: 6,             L: 1,  U: 4 },
                6:  { R: 10, D: 7,             L: 3,  U: 5 },
                7:  { R: 10, D: hasUp ? 11 : 4, L: 3,  U: 6 },
                8:  { R: 0,  D: 9,             L: 4,  U: 10 },
                9:  { R: 0,  D: 10,            L: 5,  U: 8 },
                10: { R: 2,  D: 8,             L: 6,  U: 9 },
                11: { R: 3,  D: 0,             L: 2,  U: 2 }
            }
            const entry = map[cur]
            if (entry) {
                const dir = key === Qt.Key_Right ? "R" : (key === Qt.Key_Left ? "L" : (key === Qt.Key_Down ? "D" : "U"))
                win.menuFocusIndex = Math.min(maxIdx, entry[dir])
            }
            return true
        }
        if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
            if (win.menuFocusIndex < 0 || win.menuFocusIndex > maxIdx)
                return false
            win.keyboardNavUsed = true
            const idx = win.menuFocusIndex
            if (idx >= 0 && idx <= 3) {
                win.lastMenuFocusIndex = idx
                const cat = composition.categories[idx]
                if (cat.page === "bluetooth") {
                    win.dismissOverlay("")
                    if (win.bluetoothCallback)
                        win.bluetoothCallback()
                } else {
                    win.activePage = cat.page
                }
            } else if (idx >= 4 && idx <= 7) {
                const act = composition.sessionActions[idx - 4]
                if (act)
                    win.dismissOverlay(act.action)
            } else if (idx >= 8 && idx <= 10) {
                const prof = profilePill.profiles[idx - 8]
                if (prof)
                    profilePill.selectProfile(prof.id)
            } else if (idx === 11 && hasUp) {
                win.lastMenuFocusIndex = 11
                win.activePage = "updates"
            }
            return true
        }
        return false
    }

    signal closed

    function openOverlay() {
        closeCleanup.stop()
        revealTimer.stop()
        trayOnlyMode = false
        activePage = ""
        pendingPowerAction = ""
        recordingActionId = ""
        menuFocusIndex = -1
        keyboardNavUsed = false
        revealStep = -1
        powerSession.refresh()
        dndCenter.refresh()
        PowerModes.refresh()
        if (!PowerPlans.loading)
            PowerPlans.refresh()
        brightnessControl.refresh()
        x = area.x
        y = area.y
        width = area.width
        height = area.height
        visible = true
        requestActivate()
        opened = true
        Qt.callLater(() => {
            revealStep = 0
            revealTimer.restart()
            win.update()
            win.focusKeyboardNav()
        })
    }

    function openTrayOnly() {
        closeCleanup.stop()
        revealTimer.stop()
        trayOnlyMode = true
        activePage = ""
        pendingPowerAction = ""
        recordingActionId = ""
        revealStep = -1
        x = area.x
        y = area.y
        width = area.width
        height = area.height
        visible = true
        requestActivate()
        opened = true
        Qt.callLater(() => win.update())
    }

    function dismissOverlay(powerAction: string) {
        if (!opened)
            return
        pendingPowerAction = powerAction || ""
        recordingActionId = ""
        revealTimer.stop()
        opened = false
        win.update()
        closeCleanup.restart()
    }

    Process {
        id: themeWriteProc
        onFinished: {
            if (exitCode !== 0)
                console.warn("Could not write theme to config.yaml:", errorOutput)
        }
    }

    function selectPondTheme(themeKey: string) {
        if (themeSelectorCallback) {
            themeSelectorCallback(themeKey)
            return
        }
        if (!["north", "hazel", "wisteria", "daylight", "unthemed", "wind", "wind-light"].includes(themeKey))
            return
        const cfgPath = FileStore.resolve("config.yaml")
        if (!cfgPath)
            return
        const safeCfg = cfgPath.replace(/'/g, "''")
        const ps = `$p='${safeCfg}';$c=[IO.File]::ReadAllText($p);$u=if($c -match '(?m)^theme:\\s*.+$'){[regex]::Replace($c,'(?m)^theme:\\s*.+$','theme: ${themeKey}')}else{'theme: ${themeKey}'+[Environment]::NewLine+$c};[IO.File]::WriteAllText($p,$u,(New-Object Text.UTF8Encoding $false))`
        if (themeWriteProc.running)
            themeWriteProc.kill()
        themeWriteProc.command = ["powershell.exe", "-NoProfile", "-Command", ps]
        themeWriteProc.run()
    }

    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
    color: "transparent"

    onActivePageChanged: {
        if (activePage !== "keybinds") {
            recordingActionId = ""
            keybindsSubPopupOpen = false
        }
        if (activePage === "") {
            const maxIdx = updateBar.shown ? 11 : 10
            menuFocusIndex = keyboardNavUsed ? Math.max(0, Math.min(maxIdx, lastMenuFocusIndex)) : -1
        }
        focusKeyboardNav()
        win.update()
    }

    onActiveChanged: {
        if (active && opened)
            focusKeyboardNav()
        if (!active && opened && activePage !== "appearance" && !trayModel.menuOpen)
            dismissOverlay("")
    }

    PowerSession { id: powerSession }
    // BluetoothMonitor moved to Controls / BluetoothPopup.qml
    DisplayBrightness { id: brightnessControl; window: win }
    NotificationCenter { id: dndCenter }
    DoNotDisturb { id: dndFallback }
    BatteryMonitor { id: batMonitor; updateInterval: 5000 }
    readonly property bool backgroundUpdatesEnabled: (barController && "backgroundUpdatesEnabled" in barController)
        ? !!barController.backgroundUpdatesEnabled : true
    property bool updateCompletedRecently: false
    property bool wasInstallingUpdates: false

    AvailableUpdates {
        id: availableUpdates
        windowsUpdate: win.backgroundUpdatesEnabled
        winget: win.backgroundUpdatesEnabled
        scoop: win.backgroundUpdatesEnabled
        onSourcesChanged: {
            const installingNow = (sources || []).some(s => s && s.installing)
            if (win.wasInstallingUpdates && !installingNow)
                win.updateCompletedRecently = true
            win.wasInstallingUpdates = installingNow
        }
    }
    LaunchpadApps { id: settingsAppLibrary }
    CustomTelemetry { id: fallbackSettingsTelemetry; fastSweep: win.inCustomizeMode }
    readonly property var settingsCustomTelemetry: _loadSettingsTelemetry()

    function _loadSettingsTelemetry() {
        const comp = Qt.createComponent(Qt.resolvedUrl("../CustomComponents/CustomTelemetry.qml?rev=20261229_01"))
        if (comp.status === Component.Ready) {
            const obj = comp.createObject(win)
            if (obj)
                return obj
        }
        return fallbackSettingsTelemetry
    }

    Binding {
        target: win.settingsCustomTelemetry
        property: "fastSweep"
        value: win.inCustomizeMode
        when: win.settingsCustomTelemetry !== null
    }
    CustomCatalog { id: fallbackCatalog }
    readonly property var customCatalog: _loadCatalog()

    function _loadCatalog() {
        const comp = Qt.createComponent(Qt.resolvedUrl("../CustomComponents/CustomCatalog.qml?rev=20261231_03"))
        if (comp.status === Component.Ready)
            return comp.createObject(win)
        return fallbackCatalog
    }

    component LivePreviewView: Loader {
        id: lpv
        required property PondStyle style
        required property var telemetry
        required property string componentType
        property var config: ({})
        property bool previewMode: true
        Component.onCompleted: {
            setSource(Qt.resolvedUrl("../CustomComponents/CustomComponentView.qml?rev=20261231_03"), {
                style: lpv.style,
                telemetry: lpv.telemetry,
                componentType: lpv.componentType,
                config: lpv.config || ({}),
                previewMode: lpv.previewMode
            })
        }
        onLoaded: {
            if (item) {
                item.width = lpv.width
                item.height = lpv.height
            }
        }
        onWidthChanged: if (item) item.width = width
        onHeightChanged: if (item) item.height = height
        Binding { target: lpv.item; property: "style"; value: lpv.style; when: lpv.item !== null }
        Binding { target: lpv.item; property: "telemetry"; value: lpv.telemetry; when: lpv.item !== null }
        Binding { target: lpv.item; property: "componentType"; value: lpv.componentType; when: lpv.item !== null }
        Binding { target: lpv.item; property: "config"; value: lpv.config; when: lpv.item !== null }
        Binding { target: lpv.item; property: "previewMode"; value: lpv.previewMode; when: lpv.item !== null }
    }

    readonly property string updatesCheckedLabel: {
        const at = availableUpdates.checked
        if (!(at instanceof Date) || isNaN(at))
            return ""
        const time = Qt.formatTime(at, Qt.locale().timeFormat(Locale.ShortFormat))
        return at.toDateString() === new Date().toDateString() ? time
            : `${Qt.locale().dayName(at.getDay(), Locale.ShortFormat)} ${time}`
    }

    SystrayModel {
        id: trayModel
        screenName: win.screen ? win.screen.name : ""
    }

    Timer {
        id: revealTimer
        interval: 28
        repeat: true
        onTriggered: {
            if (win.revealStep >= 7) {
                stop()
                return
            }
            win.revealStep += 1
        }
    }

    Timer {
        id: closeCleanup
        interval: 220
        onTriggered: {
            if (!win.opened) {
                win.visible = false
                win.trayOnlyMode = false
                const act = win.pendingPowerAction
                win.pendingPowerAction = ""
                win.closed()
                if (act)
                    powerSession.run(act)
            }
        }
    }

    // Fullscreen dark dim overlay (leaves sidebar clear & sharp in Customize mode)
    Rectangle {
        id: dimBg
        x: (win.inCustomizeMode && win.barIsLeft) ? win.barStripWidth : 0
        y: 0
        width: win.inCustomizeMode ? Math.max(0, parent.width - win.barStripWidth) : parent.width
        height: parent.height
        color: "#090A0C"
        opacity: win.opened && !win.trayOnlyMode
            ? (win.inCustomizeMode ? 0.48 : win.style.overlayOpacity)
            : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }

    // PondOS architectural grid guides: sidebar card blueprint grid + modal tangent lines
    readonly property var sidebarGuideShapes: {
        if (!win.inCustomizeMode || !win.barController || !("cardBounds" in win.barController))
            return []
        const _t = win.barController.customShiftTick
        const _p = win.barController.collapseProgress
        const _cc = win.barController.customComponents
        return win.barController.cardBounds()
    }

    Item {
        id: customizeGrid
        anchors.fill: parent
        z: 1
        visible: win.inCustomizeMode
        opacity: win.inCustomizeMode ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        readonly property real sbX: win.cardOriginX
        readonly property real sbY: win.barOriginY
        readonly property real sbW: (win.barController && "cardWidth" in win.barController) ? win.barController.cardWidth : 156
        readonly property real stripX: win.barIsLeft ? 0 : (parent.width - win.barStripWidth)

        // Sidebar left & right vertical blueprint lines (full screen height, tangent to card edges)
        Rectangle {
            x: Math.round(customizeGrid.sbX)
            y: 0
            width: 1
            height: parent.height
            color: Qt.rgba(1, 1, 1, 0.20)
        }
        Rectangle {
            x: Math.round(customizeGrid.sbX + customizeGrid.sbW - 1)
            y: 0
            width: 1
            height: parent.height
            color: Qt.rgba(1, 1, 1, 0.20)
        }

        // Per-card top & bottom horizontal blueprint lines across the sidebar strip
        Repeater {
            model: win.sidebarGuideShapes

            delegate: Item {
                required property var modelData
                x: customizeGrid.stripX
                y: Math.round(customizeGrid.sbY + modelData.y)
                width: win.barStripWidth
                height: Math.round(modelData.height)

                Rectangle {
                    x: 0
                    y: 0
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.20)
                }
                Rectangle {
                    x: 0
                    y: Math.max(0, parent.height - 1)
                    width: parent.width
                    height: 1
                    color: Qt.rgba(1, 1, 1, 0.20)
                }
            }
        }

        // Modal tangent hairlines on the dimmed canvas
        Rectangle {
            visible: modalBlurTarget.width > 0
            x: win.barIsLeft ? win.barStripWidth : 0
            y: modalBlurTarget.y
            width: parent.width - win.barStripWidth
            height: 1
            color: Qt.rgba(1, 1, 1, 0.20)
            Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: modalBlurTarget.width > 0
            x: win.barIsLeft ? win.barStripWidth : 0
            y: modalBlurTarget.y + modalBlurTarget.height - 1
            width: parent.width - win.barStripWidth
            height: 1
            color: Qt.rgba(1, 1, 1, 0.20)
            Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: modalBlurTarget.width > 0
            x: modalBlurTarget.x
            y: 0
            width: 1
            height: parent.height
            color: Qt.rgba(1, 1, 1, 0.20)
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: modalBlurTarget.width > 0
            x: modalBlurTarget.x + modalBlurTarget.width - 1
            y: 0
            width: 1
            height: parent.height
            color: Qt.rgba(1, 1, 1, 0.20)
            Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: win.opened
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: {
            if (win.dragCardActive) {
                win.finishCustomDrag()
                return
            }
            if (win.activePage === "customizeEdit")
                win.activePage = "customize"
            else if (win.modalOpen)
                win.activePage = ""
            else
                win.dismissOverlay("")
        }
    }

    // Interactive hover/click/drag/delete overlays over placed custom components on the sidebar during Edit Mode
    // Note: Keep Repeater alive while dragging (never clear model on dragCardActive!) so MouseArea keeps receiving move/release events.
    Repeater {
        model: (win.inCustomizeMode && win.barController && ("customComponents" in win.barController))
            ? (win.barController.customComponents || [])
            : []

        delegate: Item {
            id: sbEditTarget
            required property var modelData
            readonly property bool isBeingDragged: win.dragCardActive && win.dragMovingInstanceId === modelData.id
            readonly property real posY: {
                const _t = win.barController ? win.barController.customShiftTick : 0
                if (win.barController && win.barController.customRenderedPositions && (modelData.id in win.barController.customRenderedPositions))
                    return win.barController.customRenderedPositions[modelData.id]
                if (win.barController && win.barController.customItemPositions && (modelData.id in win.barController.customItemPositions))
                    return win.barController.customItemPositions[modelData.id]
                return -999
            }
            readonly property real compH: {
                const _t = win.barController ? win.barController.customShiftTick : 0
                if (win.barController && "_liveCustomHeight" in win.barController)
                    return win.barController._liveCustomHeight(modelData)
                return 96
            }
            readonly property real barX: win.cardOriginX
            readonly property real barY: win.cardOriginY
            readonly property real cardW: (win.barController && "cardWidth" in win.barController) ? win.barController.cardWidth : 156
            readonly property real cardRadius: Math.round(win.style.lerp(win.style.cardExpandedRadius, win.style.cardRadius, win.style.collapseWidth(win.barController && "collapseProgress" in win.barController ? win.barController.collapseProgress : 0)))

            z: 6
            x: barX
            y: barY + posY
            width: cardW
            height: compH
            visible: isBeingDragged || (posY >= -2 && compH > 0.5)
            opacity: isBeingDragged ? 0 : (win.dragCardActive ? 0.3 : 1)

            Rectangle {
                anchors.fill: parent
                radius: sbEditTarget.cardRadius
                color: sbEditMouse.containsMouse ? Qt.alpha(win.style.accent, 0.18) : "transparent"
                border.width: (win.editingInstanceId === sbEditTarget.modelData.id || sbEditMouse.containsMouse) ? 1.5 : 1
                border.color: (win.editingInstanceId === sbEditTarget.modelData.id || sbEditMouse.containsMouse)
                    ? win.style.accent
                    : Qt.alpha(win.style.accent, 0.40)

                MouseArea {
                    id: sbEditMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real pressX: 0
                    property real pressY: 0
                    property bool isDragging: false

                    onPressed: mouse => {
                        pressX = mouse.x
                        pressY = mouse.y
                        isDragging = false
                    }
                    onPositionChanged: mouse => {
                        if (!(pressedButtons & Qt.LeftButton))
                            return
                        const dx = mouse.x - pressX
                        const dy = mouse.y - pressY
                        const pt = sbEditMouse.mapToItem(win.contentItem, mouse.x, mouse.y)
                        if (!isDragging && (dx * dx + dy * dy) >= 25) {
                            isDragging = true
                            win.startCustomDrag(sbEditTarget.modelData.type, sbEditTarget.modelData.config, pt.x, pt.y, sbEditTarget.modelData.id)
                        } else if (isDragging) {
                            win.moveCustomDrag(pt.x, pt.y)
                        }
                    }
                    onReleased: {
                        if (isDragging) {
                            isDragging = false
                            win.finishCustomDrag()
                        } else {
                            win.openCustomEditor(sbEditTarget.modelData.type, sbEditTarget.modelData.id, sbEditTarget.modelData.config)
                        }
                    }
                    onCanceled: {
                        if (isDragging) {
                            isDragging = false
                            win.cancelCustomDrag()
                        }
                    }
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 5
                    anchors.rightMargin: 5
                    width: 22
                    height: 22
                    radius: 11
                    color: sbDelMouse.containsMouse ? "#E05A5A" : Qt.rgba(0, 0, 0, 0.72)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.25)

                    Text {
                        anchors.centerIn: parent
                        text: "\u2715"
                        color: "#FFFFFF"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        id: sbDelMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            mouse.accepted = true
                            const rmId = sbEditTarget.modelData.id
                            if (win.barController && "removeCustomComponent" in win.barController)
                                win.barController.removeCustomComponent(rmId)
                            if (win.editingInstanceId === rmId) {
                                win.editingInstanceId = ""
                                win.activePage = "customize"
                            }
                        }
                    }
                }
            }
        }
    }

    // Floating tilted component card following the cursor during Drag & Drop to sidebar
    Item {
        id: floatingDragCard
        z: 100
        visible: win.dragCardActive
        x: Math.round(win.dragCardX - width / 2)
        y: Math.round(win.dragCardY - height / 2)
        width: win.dragCardW
        height: win.dragCardH
        rotation: -3.5
        scale: 1.03

        PondShadow {
            anchors.fill: parent
            cornerRadius: 16
            shadows: win.style.frontShadows
        }

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: Qt.rgba(0.11, 0.11, 0.12, 0.94)
            border.width: 1
            border.color: Qt.alpha(win.style.text, 0.20)
        }

        LivePreviewView {
            anchors.fill: parent
            visible: win.dragCardActive
            style: win.style
            telemetry: settingsCustomTelemetry
            componentType: win.dragCardType !== "" ? win.dragCardType : "chronograph"
            config: win.dragCardConfig
            previewMode: true
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: win.visible && !win.recordingHotkey
        onActivated: {
            if (win.activePage === "customizeEdit")
                win.activePage = "customize"
            else if (win.activePage === "keybinds" || win.activePage === "pinnedApps" || win.activePage === "quickLaunch" || win.activePage === "keyOverlay" || win.activePage === "idleIndicators" || win.activePage === "customize")
                win.activePage = "system"
            else if (win.activePage === "wallpaper")
                win.activePage = "appearance"
            else if (win.modalOpen)
                win.activePage = ""
            else
                win.dismissOverlay("")
        }
    }

    // Active keyboard focus router for Settings menu, System modal, and Appearance modal
    Item {
        id: navKeyHandler
        focus: win.opened && !win.recordingHotkey && (win.cardsOpen || win.activePage === "system" || win.activePage === "appearance")

        function dispatchKey(key: int, modifiers: int): bool {
            if (!win.opened || win.recordingHotkey || win.trayOnlyMode)
                return false
            if (win.cardsOpen)
                return win.handleMainMenuKey(key, modifiers)
            if ((win.activePage === "system" || win.activePage === "appearance")
                && modalHost.item && ("handleNavKey" in modalHost.item)) {
                return modalHost.item.handleNavKey(key, modifiers)
            }
            return false
        }

        Keys.onTabPressed: event => {
            if (dispatchKey(Qt.Key_Tab, event.modifiers))
                event.accepted = true
        }
        Keys.onBacktabPressed: event => {
            if (dispatchKey(Qt.Key_Backtab, event.modifiers))
                event.accepted = true
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
                return
            if (dispatchKey(event.key, event.modifiers))
                event.accepted = true
        }
    }

    // Top Floating System Tray Bar (PondOS Tray.qml)
    Rectangle {
        id: trayBlurTarget
        x: trayBar.x
        y: trayBar.y
        width: trayBar.width
        height: trayBar.height
        radius: 8
        color: "transparent"
        visible: win.style.translucent && win.trayVisible && trayBar.visible && trayBar.opacity > 0.001
        opacity: trayBar.opacity
    }

    Backdrop {
        bar: win.barWindow
        item: trayBlurTarget
    }

    Rectangle {
        id: trayBar
        z: 3
        anchors.horizontalCenter: parent.horizontalCenter
        y: 15
        width: trayRow.implicitWidth + 6
        height: 42
        radius: 8
        color: win.style.translucent ? "transparent" : win.style.menuControl
        border.width: 1
        border.color: win.style.translucent ? win.style.menuControl : win.style.panelBorder
        visible: (pinnedTrayRep.count + unpinnedTrayRep.count) > 0 && opacity > 0.001
        opacity: win.trayVisible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        component TrayIconChip: Rectangle {
            id: tBtn
            required property int iconId
            required property string tip
            required property string source

            width: 36
            height: 36
            radius: 5
            color: tHover.hovered ? win.style.trayHover : Qt.alpha(win.style.trayHover, 0)

            Behavior on color {
                ColorAnimation { duration: 100; easing.type: Easing.InOutCubic }
            }

            Image {
                anchors.centerIn: parent
                width: 16
                height: 16
                source: tBtn.source
                sourceSize: Qt.size(32, 32)
                opacity: 0.7
            }

            ToolTip.visible: tHover.hovered && tBtn.tip !== ""
            ToolTip.delay: 400
            ToolTip.text: tBtn.tip

            HoverHandler { id: tHover; cursorShape: Qt.PointingHandCursor }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => trayModel.click(tBtn.iconId, mouse.button)
                onDoubleClicked: mouse => {
                    if (mouse.button === Qt.LeftButton)
                        trayModel.doubleClick(tBtn.iconId)
                }
            }
        }

        Row {
            id: trayRow
            anchors.centerIn: parent
            spacing: 2

            Repeater {
                id: pinnedTrayRep
                model: trayModel.pinnedIcons
                delegate: TrayIconChip {}
            }

            Repeater {
                id: unpinnedTrayRep
                model: trayModel.unpinnedIcons
                delegate: TrayIconChip {}
            }
        }
    }

    // Bottom Floating Updates Pill Button (shown in purple only when updates are available)
    Rectangle {
        id: updateBarBlurTarget
        x: updateBar.x
        y: updateBar.y
        width: updateBar.width
        height: updateBar.height
        radius: updateBar.radius
        color: "transparent"
        visible: win.style.translucent && updateBar.shown && updateBar.visible && updateBar.opacity > 0.001
        opacity: updateBar.opacity
    }

    Backdrop {
        bar: win.barWindow
        item: updateBarBlurTarget
    }

    Rectangle {
        id: updateBar

        readonly property bool anyInstalling: (availableUpdates.sources || []).some(s => s && s.installing)
        readonly property string badgeStatus: anyInstalling ? "updating"
            : availableUpdates.restartRequired ? "restart"
            : availableUpdates.count > 0 ? "available"
            : win.updateCompletedRecently ? "complete" : ""
        readonly property bool hasUpdates: badgeStatus !== ""
        readonly property bool shown: win.cardsOpen && hasUpdates
        readonly property bool focused: win.menuFocusIndex === 11
        readonly property bool restartHovered: badgeStatus === "restart" && updateBarHover.hovered
        readonly property bool whatsNewShown: badgeStatus === "available"
            && (updateBarWrapperHover.hovered || focused || whatsNewHover.hovered)
        readonly property color badgeAccent: badgeStatus === "complete" ? "#cef058" : win.style.accent
        readonly property color badgeForeground: restartHovered ? "#3f1d68" : badgeAccent

        function openWhatsNew() {
            win.dismissOverlay("")
            Qt.openUrlExternally("https://github.com/yuvynn/LittlePond/releases")
        }

        function activateBadge() {
            if (badgeStatus === "updating")
                return
            if (badgeStatus === "complete") {
                win.updateCompletedRecently = false
                return
            }
            if (badgeStatus === "restart") {
                win.pendingSessionAction = "restart"
                return
            }
            win.activePage = "updates"
        }

        z: 3
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 15
        width: Math.max(150, updateBarRow.implicitWidth + 24)
        height: 40
        radius: win.style.radiusMd
        color: restartHovered ? badgeAccent
            : Qt.alpha(badgeAccent, (updateBarHover.hovered || focused) ? 0.24 : 0.14)
        border.width: focused ? 1.5 : 0
        border.color: badgeAccent
        enabled: shown
        visible: opacity > 0.001
        opacity: shown ? 1 : 0
        antialiasing: true

        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }

        Row {
            id: updateBarRow
            anchors.centerIn: parent
            spacing: 8

            PondIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: updateBar.badgeStatus === "complete"
                style: win.style
                size: 14
                source: Qt.resolvedUrl("../Shared/assets/updates/complete.svg")
                tintColor: updateBar.badgeForeground
                tinted: true
                forceTint: true
            }

            PondIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: updateBar.badgeStatus === "restart"
                style: win.style
                size: 14
                source: Qt.resolvedUrl("../Shared/assets/updates/restart.svg")
                tintColor: updateBar.badgeForeground
                tinted: true
                forceTint: true
            }

            PondUpdatesIndicator {
                anchors.verticalCenter: parent.verticalCenter
                visible: updateBar.badgeStatus === "updating"
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: updateBar.badgeStatus === "updating" ? "Updating"
                    : updateBar.badgeStatus === "complete" ? "Update complete"
                    : updateBar.badgeStatus === "restart" ? "Restart recommended"
                    : `Update available \u00B7 ${availableUpdates.count}`
                color: updateBar.badgeForeground
                opacity: 0.96
                font.family: win.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: win.style.fontCaption
            }

            PondIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: updateBar.badgeStatus === "available"
                style: win.style
                size: 13
                source: Qt.resolvedUrl("../Shared/assets/updates/available.svg")
                tintColor: updateBar.badgeForeground
                tinted: true
                forceTint: true
                opacity: 0.96
            }
        }

        // "Click to restart" hint above pill on restart hover
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: 8
            visible: updateBar.restartHovered
            text: "Click to restart"
            color: win.style.accent
            font.family: win.style.bodyFontFamily
            font.weight: Font.Medium
            font.pixelSize: win.style.fontCaption
        }

        // Hover wrapper spans the 4px gap between Update available and What's new?
        Item {
            anchors.bottom: parent.bottom
            width: parent.width
            height: updateBar.whatsNewShown ? 84 : parent.height

            HoverHandler { id: updateBarWrapperHover }

            Item {
                anchors.bottom: parent.bottom
                width: parent.width
                height: updateBar.height

                HoverHandler {
                    id: updateBarHover
                    cursorShape: updateBar.badgeStatus !== "updating" ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
                TapHandler {
                    enabled: updateBar.shown && updateBar.badgeStatus !== "updating"
                    onTapped: updateBar.activateBadge()
                }
            }

            Rectangle {
                id: whatsNewBtn
                visible: updateBar.whatsNewShown
                anchors.top: parent.top
                width: parent.width
                height: 40
                radius: win.style.radiusMd
                color: whatsNewHover.hovered ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)
                antialiasing: true

                Behavior on color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }

                Text {
                    anchors.centerIn: parent
                    text: "What\u2019s new?"
                    color: win.style.text
                    font.family: win.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: win.style.fontCaption
                }

                HoverHandler { id: whatsNewHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    enabled: whatsNewBtn.visible
                    onTapped: updateBar.openWhatsNew()
                }
            }
        }
    }

    // Main Composition: 2x2 Category Cards + 4 Power Session Cards
    Item {
        id: composition

        z: 2
        width: 675
        height: 538
        anchors.centerIn: parent
        scale: Math.min(1, (win.width - 140) / 675, (win.height - 140) / 538)
        enabled: win.cardsOpen
        visible: opacity > 0.001
        opacity: win.cardsOpen ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        readonly property var categories: [
            { slot: 0, x: 0, y: 0, name: "Appearance", page: "appearance", icon: "appearance.svg", w: 48, h: 48 },
            { slot: 1, x: 274, y: 0, name: "Bluetooth", page: "bluetooth", icon: "bluetooth.svg", w: 30, h: 48 },
            { slot: 2, x: 0, y: 274, name: "System", page: "system", icon: "system.svg", w: 42, h: 36 },
            { slot: 3, x: 274, y: 274, name: "Information", page: "information", icon: "information.svg", w: 48, h: 48 }
        ]

        readonly property var sessionActions: [
            { slot: 4, y: 0, action: "lock", name: "Lock screen", icon: "../lock.svg", hover: "#FFE51D", control: "#632B0F", dot: false },
            { slot: 5, y: 137, action: "sleep", name: "Sleep", icon: "sleep.svg", hover: "#E99FFF", control: "#681D4F", dot: false },
            { slot: 6, y: 274, action: "restart", name: "Restart", icon: "restart.svg", hover: "#CEF058", control: "#1B322D", dot: false },
            { slot: 7, y: 411, action: "shutdown", name: "Power off", icon: "power.svg", hover: "#FE6146", control: "#632B0F", dot: true }
        ]

        // 2x2 Category Cards (264x264)
        Repeater {
            model: composition.categories

            delegate: Item {
                id: catCard

                required property var modelData
                readonly property bool revealed: win.cardsOpen && win.revealStep >= modelData.slot
                readonly property bool hovered: catMouse.containsMouse
                readonly property bool focused: win.menuFocusIndex === modelData.slot
                readonly property bool highlighted: hovered || focused

                x: modelData.x
                y: modelData.y
                width: 264
                height: 264
                opacity: revealed ? 1 : 0

                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                readonly property bool hasHoverGradient: win.style.cardHoverStops && win.style.cardHoverStops.length > 0
                property color currentBorderColor: catCard.highlighted ? win.style.menuCardHoverBorder : win.style.menuCardBorder

                Behavior on currentBorderColor {
                    ColorAnimation { duration: 100; easing.type: Easing.OutCubic }
                }

                function hoverStopAt(idx: int): var {
                    const s = win.style.cardHoverStops
                    if (!s || s.length === 0)
                        return { position: idx === 0 ? 0.0 : 1.0, color: "transparent" }
                    return s[Math.min(idx, s.length - 1)]
                }

                Gradient {
                    id: catHoverGrad
                    orientation: Gradient.Vertical
                    GradientStop { position: catCard.hoverStopAt(0).position; color: catCard.hoverStopAt(0).color }
                    GradientStop { position: catCard.hoverStopAt(1).position; color: catCard.hoverStopAt(1).color }
                    GradientStop { position: catCard.hoverStopAt(2).position; color: catCard.hoverStopAt(2).color }
                    GradientStop { position: catCard.hoverStopAt(3).position; color: catCard.hoverStopAt(3).color }
                    GradientStop { position: catCard.hoverStopAt(4).position; color: catCard.hoverStopAt(4).color }
                }

                // Permanent Backdrop item: hides cleanly via `visible` without ever setting item to null or scaling per-frame
                Rectangle {
                    id: catBlurTarget
                    anchors.fill: parent
                    radius: 16
                    color: "transparent"
                    visible: win.style.translucent && win.cardsOpen && catCard.opacity > 0.001
                }

                Backdrop {
                    bar: win.barWindow
                    item: catBlurTarget
                }

                Rectangle {
                    id: catBg
                    anchors.fill: parent
                    radius: 16
                    color: catCard.highlighted ? win.style.menuCardHover : win.style.menuCard
                    border.width: catCard.focused ? 1.5 : 0
                    border.color: win.style.accent
                    clip: true

                    Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        visible: catCard.hasHoverGradient
                        gradient: catHoverGrad
                        opacity: catCard.highlighted ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                    }

                    Shape {
                        anchors.fill: parent
                        opacity: 0.4
                        visible: win.style.translucent && catBg.width > 1 && catBg.height > 1
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeWidth: 1
                            fillColor: "transparent"
                            strokeGradient: LinearGradient {
                                y2: catBg.height
                                GradientStop { position: 0; color: catCard.currentBorderColor }
                                GradientStop { position: 1; color: Qt.alpha(catCard.currentBorderColor, 0) }
                            }
                            PathRectangle {
                                x: 0.5
                                y: 0.5
                                width: Math.max(0, catBg.width - 1)
                                height: Math.max(0, catBg.height - 1)
                                radius: 15.5
                            }
                        }
                    }

                    Image {
                        x: 30
                        y: 30
                        width: catCard.modelData.w
                        height: catCard.modelData.h
                        source: Qt.resolvedUrl(`../Shared/assets/settings/${catCard.modelData.icon}`)
                        sourceSize: Qt.size(catCard.modelData.w * 2, catCard.modelData.h * 2)
                        fillMode: Image.PreserveAspectFit
                    }

                    Text {
                        x: 30
                        y: parent.height - 35 - height + 8
                        text: catCard.modelData.name
                        color: win.style.text
                        font.family: win.style.titleFontFamily
                        font.pixelSize: 32
                        font.letterSpacing: -0.64
                    }
                }

                MouseArea {
                    id: catMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (catCard.modelData.page === "bluetooth") {
                            win.dismissOverlay("")
                            if (win.bluetoothCallback)
                                win.bluetoothCallback()
                        } else {
                            win.activePage = catCard.modelData.page
                        }
                    }
                }
            }
        }

        // 4 Power Session Cards (127x127)
        Repeater {
            model: composition.sessionActions

            delegate: Item {
                id: sessCard

                required property var modelData
                readonly property bool revealed: win.cardsOpen && win.revealStep >= modelData.slot
                readonly property bool hovered: sessHover.hovered
                readonly property bool focused: win.menuFocusIndex === modelData.slot
                readonly property bool highlighted: hovered || focused
                property bool labelShown: false

                onHighlightedChanged: {
                    if (highlighted && revealed)
                        sessLabelDelay.restart()
                    else {
                        sessLabelDelay.stop()
                        labelShown = false
                    }
                }

                Timer {
                    id: sessLabelDelay
                    interval: 60
                    onTriggered: if (sessCard.highlighted && sessCard.revealed) sessCard.labelShown = true
                }

                x: 548
                y: modelData.y
                width: 127
                height: 127
                opacity: revealed ? 1 : 0

                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                Rectangle {
                    id: sessBlurTarget
                    anchors.fill: parent
                    radius: 12
                    color: "transparent"
                    visible: win.style.translucent && win.cardsOpen && sessCard.opacity > 0.001
                }

                Backdrop {
                    bar: win.barWindow
                    item: sessBlurTarget
                }

                Rectangle {
                    id: sessBg
                    anchors.fill: parent
                    radius: 12
                    color: sessCard.highlighted ? sessCard.modelData.hover : win.style.menuCard
                    border.width: sessCard.focused ? 1.5 : 0
                    border.color: sessCard.modelData.control
                    clip: true

                    Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.InOutCubic } }

                    Shape {
                        anchors.fill: parent
                        opacity: 0.4
                        visible: win.style.translucent && sessBg.width > 1 && sessBg.height > 1
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeWidth: 1
                            fillColor: "transparent"
                            strokeGradient: LinearGradient {
                                y2: sessBg.height
                                GradientStop { position: 0; color: win.style.menuCardBorder }
                                GradientStop { position: 1; color: Qt.alpha(win.style.menuCardBorder, 0) }
                            }
                            PathRectangle {
                                x: 0.5
                                y: 0.5
                                width: Math.max(0, sessBg.width - 1)
                                height: Math.max(0, sessBg.height - 1)
                                radius: 11.5
                            }
                        }
                    }

                    Rectangle {
                        width: 80
                        height: 80
                        radius: 40
                        anchors.centerIn: parent
                        color: sessCard.highlighted ? sessCard.modelData.control
                            : win.style.translucent ? win.style.sessionControl
                            : Qt.tint(win.style.menuCard, win.style.sessionControl)

                        Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.InOutCubic } }

                        Image {
                            anchors.centerIn: parent
                            width: 32
                            height: 32
                            source: Qt.resolvedUrl(`../Shared/assets/settings/${sessCard.modelData.icon}`)
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectFit
                        }
                    }

                    Image {
                        x: 110
                        y: 11
                        width: 6
                        height: 6
                        visible: sessCard.modelData.dot
                        source: Qt.resolvedUrl("../Shared/assets/settings/power-dot.svg")
                        sourceSize: Qt.size(12, 12)
                    }
                }

                Text {
                    x: 143
                    anchors.verticalCenter: parent.verticalCenter
                    text: sessCard.modelData.name
                    color: sessCard.modelData.hover
                    opacity: sessCard.labelShown && sessCard.revealed ? 0.7 : 0
                    font.family: win.style.titleFontFamily
                    font.pixelSize: 32
                    font.letterSpacing: -0.64
                    Behavior on opacity { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                }

                HoverHandler { id: sessHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: win.dismissOverlay(sessCard.modelData.action) }
            }
        }
    }

    // Right-Edge Vertical Power Profile Selector (PondOS ProfileSelector.qml)
    Item {
        id: profilePill

        z: 2
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 56
        height: 143
        enabled: win.cardsOpen
        visible: opacity > 0.001
        opacity: win.cardsOpen ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        readonly property bool plugged: batMonitor.available ? (batMonitor.data.charging || batMonitor.data.pluggedIn) : true
        readonly property string activePlanName: PowerPlans.plans.find(p => p.id === PowerPlans.activeId)?.name ?? ""
        readonly property string activeMode: {
            if (PowerModes.supported)
                return plugged ? PowerModes.acModeId : PowerModes.dcModeId
            const n = activePlanName.toLowerCase()
            if (n.includes("quiet") || n.includes("saver") || n.includes("eff"))
                return "efficiency"
            if (n.includes("high") || n.includes("perf"))
                return "performance"
            return "balanced"
        }
        property string pendingBalancedSource: ""
        readonly property var profiles: [
            { id: "efficiency", name: "Eco", icon: "eco", accent: win.style.chargeGreen },
            { id: "balanced", name: "Balanced", icon: "balanced", accent: win.style.balancedAccent },
            { id: "performance", name: "Performance", icon: "performance", accent: win.style.lowAmber }
        ]

        function findPlanForProfile(id: string): var {
            const plans = PowerPlans.plans
            if (!plans || plans.length === 0)
                return null
            if (id === "efficiency") {
                return plans.find(p => {
                    const n = p.name.toLowerCase()
                    return n.includes("quiet") || n.includes("saver") || n.includes("eff")
                }) ?? null
            }
            if (id === "performance") {
                return plans.find(p => {
                    const n = p.name.toLowerCase()
                    return n.includes("perf") || n.includes("high")
                }) ?? null
            }
            return plans.find(p => p.name.trim().toLowerCase() === "balanced")
                ?? plans.find(p => p.name.toLowerCase().includes("balance"))
                ?? null
        }

        function selectProfile(id: string) {
            const src = plugged ? "ac" : "dc"
            const targetPlan = findPlanForProfile(id)
            if (id === "balanced") {
                if (targetPlan && PowerPlans.activeId !== targetPlan.id) {
                    pendingBalancedSource = src
                    PowerPlans.selectPlan(targetPlan.id)
                    syncBalancedModeTimer.restart()
                } else if (PowerModes.supported) {
                    PowerModes.setMode("balanced", src)
                }
                return
            }
            if (targetPlan) {
                pendingBalancedSource = ""
                if (PowerPlans.activeId !== targetPlan.id)
                    PowerPlans.selectPlan(targetPlan.id)
                return
            }
            if (PowerModes.supported)
                PowerModes.setMode(id, src)
        }

        Timer {
            id: syncBalancedModeTimer
            interval: 220
            onTriggered: {
                PowerModes.refresh()
                if (PowerModes.supported && profilePill.pendingBalancedSource !== "")
                    PowerModes.setMode("balanced", profilePill.pendingBalancedSource)
                profilePill.pendingBalancedSource = ""
            }
        }

        Connections {
            target: PowerPlans
            function onActiveIdChanged() {
                PowerModes.refresh()
            }
        }

        Rectangle {
            id: profileBlurTarget
            y: 7
            width: parent.width
            height: 136
            radius: 12
            color: "transparent"
            visible: win.style.translucent && win.cardsOpen && profilePill.opacity > 0.001
        }

        Backdrop {
            bar: win.barWindow
            item: profileBlurTarget
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 16
            height: 5
            topLeftRadius: 2
            topRightRadius: 2
            color: win.style.menuControl
        }

        Rectangle {
            id: profileBody
            y: 7
            width: parent.width
            height: 136
            radius: 12
            color: win.style.menuControl

            Column {
                anchors.centerIn: parent

                Repeater {
                    model: profilePill.profiles
                    delegate: Item {
                        id: pItem
                        required property var modelData
                        required property int index
                        readonly property bool selected: profilePill.activeMode === modelData.id
                        readonly property bool focused: win.menuFocusIndex === (8 + index)
                        readonly property bool highlighted: pHover.hovered || focused

                        width: 40
                        height: 40

                        Rectangle {
                            anchors.fill: parent
                            radius: 20
                            color: pItem.selected ? Qt.alpha(pItem.modelData.accent, 0.1)
                                : pItem.highlighted ? win.style.drawerRowHover : "transparent"
                            border.width: pItem.focused ? 1.5 : 0
                            border.color: pItem.modelData.accent
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            source: Qt.resolvedUrl(`../Shared/assets/battery/${pItem.modelData.icon}${pItem.selected || pItem.highlighted ? "-active" : ""}.svg`)
                            sourceSize: Qt.size(40, 40)
                            opacity: pItem.selected || pItem.highlighted ? 1 : 0.5
                        }

                        Text {
                            x: -16 - width
                            anchors.verticalCenter: parent.verticalCenter
                            text: pItem.modelData.name
                            color: pItem.modelData.accent
                            opacity: pItem.highlighted ? 0.85 : 0
                            font.family: win.style.titleFontFamily
                            font.pixelSize: 20
                            Behavior on opacity { NumberAnimation { duration: 100 } }
                        }

                        HoverHandler { id: pHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: profilePill.selectProfile(pItem.modelData.id)
                        }
                    }
                }
            }
        }
    }

    // Active Modal Subpage Host inside the same Window (zero HWND switch flicker)
    Rectangle {
        id: modalBlurTarget
        anchors.centerIn: parent
        width: modalHost.item ? Math.ceil(modalHost.item.implicitWidth * modalHost.item.scale) : 0
        height: modalHost.item ? Math.ceil(modalHost.item.implicitHeight * modalHost.item.scale) : 0
        radius: (win.activePage === "customizeEdit" ? 22 : 32) * (modalHost.item ? modalHost.item.scale : 1)
        color: "transparent"
        visible: win.style.translucent && win.modalOpen && modalHost.opacity > 0.001 && width > 0
        opacity: modalHost.opacity
    }

    Backdrop {
        bar: win.barWindow
        item: modalBlurTarget
    }

    Loader {
        id: modalHost

        z: 4
        anchors.centerIn: parent
        active: win.modalOpen || opacity > 0.001
        opacity: win.modalOpen ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        onLoaded: win.focusKeyboardNav()

        sourceComponent: {
            if (win.activePage === "information") return informationModalComp
            if (win.activePage === "appearance") return appearanceModalComp
            if (win.activePage === "wallpaper") return wallpaperModalComp
            if (win.activePage === "system") return systemModalComp
            if (win.activePage === "keybinds") return keybindsModalComp
            if (win.activePage === "pinnedApps") return pinnedAppsModalComp
            if (win.activePage === "quickLaunch") return quickLaunchModalComp
            if (win.activePage === "keyOverlay") return keyOverlayModalComp
            if (win.activePage === "idleIndicators") return idleIndicatorsModalComp
            if (win.activePage === "customize") return customizeModalComp
            if (win.activePage === "customizeEdit") return customizeEditModalComp
            if (win.activePage === "updates") return updatesModalComp
            return null
        }
    }

    // Modal 1: Information Dialog (cached in-memory + FileStore)
    Component {
        id: informationModalComp

        Loader {
            id: infoModalLoader
            scale: Math.min(1, (win.width - 60) / (item ? item.implicitWidth : 580))

            Component.onCompleted: setSource(Qt.resolvedUrl("InformationModal.qml?rev=20261230_08"), {
                style: win.style,
                availableHeight: Math.max(200, win.height - 70),
                cachedInfo: win.infoCache,
                alreadyProbed: win.infoProbedThisSession
            })

            Binding {
                target: infoModalLoader.item
                property: "style"
                value: win.style
                when: infoModalLoader.item !== null
            }
            Binding {
                target: infoModalLoader.item
                property: "availableHeight"
                value: Math.max(200, win.height - 70)
                when: infoModalLoader.item !== null
            }

            Connections {
                target: infoModalLoader.item
                function onInfoUpdated(data, probed) {
                    win.infoCache = data
                    if (probed)
                        win.infoProbedThisSession = true
                }
                function onBackRequested() { win.activePage = "" }
                function onCloseAllRequested() { win.dismissOverlay("") }
            }
        }
    }

    function computeSkyInfo(d: date): var {
        const h = d.getHours() + d.getMinutes() / 60.0
        const frames = [
            { h: 0.0,   label: "Midnight",  c: [[7,11,25],   [14,26,54],   [27,42,74]] },
            { h: 4.5,   label: "Pre-dawn",  c: [[13,19,38],  [36,41,74],   [76,63,94]] },
            { h: 5.75,  label: "Dawn",      c: [[46,58,89],  [143,106,123],[232,168,137]] },
            { h: 7.5,   label: "Morning",   c: [[73,96,112], [137,159,176],[231,189,167]] },
            { h: 11.5,  label: "Noon",      c: [[58,124,165],[127,179,213],[207,230,242]] },
            { h: 15.5,  label: "Afternoon", c: [[74,123,160],[150,182,206],[232,214,190]] },
            { h: 17.75, label: "Sunset",    c: [[44,62,94],  [158,99,117], [235,156,108]] },
            { h: 19.0,  label: "Dusk",      c: [[23,34,59],  [60,58,99],   [107,76,110]] },
            { h: 21.0,  label: "Night",     c: [[11,17,36],  [22,35,68],   [35,51,87]] },
            { h: 24.0,  label: "Midnight",  c: [[7,11,25],   [14,26,54],   [27,42,74]] }
        ]
        let prev = frames[0]
        let next = frames[frames.length - 1]
        for (let i = 0; i < frames.length - 1; i++) {
            if (h >= frames[i].h && h <= frames[i + 1].h) {
                prev = frames[i]
                next = frames[i + 1]
                break
            }
        }
        const span = Math.max(0.0001, next.h - prev.h)
        const t = Math.max(0.0, Math.min(1.0, (h - prev.h) / span))
        const mix = (a, b) => Qt.rgba(
            (a[0] + (b[0] - a[0]) * t) / 255.0,
            (a[1] + (b[1] - a[1]) * t) / 255.0,
            (a[2] + (b[2] - a[2]) * t) / 255.0,
            1.0
        )
        return {
            label: t < 0.5 ? prev.label : next.label,
            c0: mix(prev.c[0], next.c[0]),
            c1: mix(prev.c[1], next.c[1]),
            c2: mix(prev.c[2], next.c[2])
        }
    }

    // Modal 2: Appearance Modal (Theme Dial + Wallpaper navigation + Brightness)
    Component {
        id: appearanceModalComp

        Item {
            id: appModal
            readonly property string dialThemeKey: (win.style.pondName === "wind-light") ? "wind" : win.style.pondName
            readonly property string windScheme: (win.barController && "windColorScheme" in win.barController)
                ? win.barController.windColorScheme : "auto"
            readonly property bool isWindSelected: dialThemeKey === "wind"
            readonly property int extraRowsH: isWindSelected ? 54 : 0

            implicitWidth: 580
            implicitHeight: Math.min(520 + extraRowsH, Math.max(420, win.height - 40))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            readonly property color windNodeColor: win.style.isLight ? WinAccentState.accentLight : WinAccentState.accentDark
            readonly property color windNodeContrast: WinAccentState.contrastOn(windNodeColor)

            // 6-vertex hexagonal arrangement around center (270, 143) with radius 96, node size 76x76
            readonly property var themeButtons: [
                { key: "north",    label: "North",    x: 232, y: 9,   turn: 0,  hoverFill: Qt.alpha("#B4C7E8", 0.30), hoverGlyph: "#B4C7E8", activeFill: "#B4C7E8", activeGlyph: "#2F465C", labelColor: "#B4C7E8" },
                { key: "hazel",    label: "Hazel",    x: 315, y: 57,  turn: 90, hoverFill: Qt.alpha("#D3A95A", 0.30), hoverGlyph: "#EBC98B", activeFill: "#EBC98B", activeGlyph: "#3C2E24", labelColor: "#EBC98B" },
                { key: "wind",     label: "Wind",     x: 315, y: 153, turn: 45, hoverFill: Qt.alpha(windNodeColor, 0.30), hoverGlyph: windNodeColor, activeFill: windNodeColor, activeGlyph: windNodeContrast, labelColor: windNodeColor },
                { key: "wisteria", label: "Wisteria", x: 232, y: 201, turn: 45, hoverFill: Qt.alpha("#D1C9FF", 0.30), hoverGlyph: "#D1C9FF", activeFill: "#D1C9FF", activeGlyph: "#38224D", labelColor: "#D1C9FF" },
                { key: "unthemed", label: "Unthemed", x: 149, y: 153, turn: 90, hoverFill: "#4C4C4C",                 hoverGlyph: "#FFFFFF", activeFill: Qt.rgba(1, 1, 1, 0.80), activeGlyph: "#282828", labelColor: "" },
                { key: "daylight", label: "Daylight", x: 149, y: 57,  turn: 0,  hoverFill: "transparent",             hoverGlyph: "#F5E4C8", activeFill: "transparent", activeGlyph: "#FFF2DD", labelColor: "" }
            ]
            property string hoveredTheme: ""
            property int focusIdx: -1 // 0..5 theme dial, 6 Wind mode (when Wind active), 7 Wallpaper, 8 Brightness
            readonly property var focusOrder: isWindSelected ? [0, 1, 2, 3, 4, 5, 6, 7, 8] : [0, 1, 2, 3, 4, 5, 7, 8]
            readonly property bool dynamicEnabled: win.barController && ("wallpaperDynamicEnabled" in win.barController) ? !!win.barController.wallpaperDynamicEnabled : false

            function activeThemeIdx(): int {
                for (let i = 0; i < themeButtons.length; i++) {
                    if (themeButtons[i].key === dialThemeKey)
                        return i
                }
                return 0
            }

            onIsWindSelectedChanged: {
                if (!isWindSelected && focusIdx === 6)
                    focusIdx = 7
            }

            Component.onCompleted: {
                if (win.keyboardNavUsed)
                    focusIdx = activeThemeIdx()
            }

            function handleNavKey(key: int, modifiers: int): bool {
                const order = focusOrder
                const isBacktab = (key === Qt.Key_Backtab) || (key === Qt.Key_Tab && !!(modifiers & Qt.ShiftModifier))
                const isTab = (key === Qt.Key_Tab) && !(modifiers & Qt.ShiftModifier)

                if (key === Qt.Key_Backspace) {
                    win.activePage = ""
                    return true
                }
                if (isTab) {
                    win.keyboardNavUsed = true
                    if (focusIdx < 0) {
                        focusIdx = activeThemeIdx()
                    } else {
                        const pos = order.indexOf(focusIdx)
                        focusIdx = order[(pos >= 0 ? pos + 1 : 0) % order.length]
                    }
                    return true
                }
                if (isBacktab) {
                    win.keyboardNavUsed = true
                    if (focusIdx < 0) {
                        focusIdx = order[order.length - 1]
                    } else {
                        const pos = order.indexOf(focusIdx)
                        focusIdx = order[((pos >= 0 ? pos : 0) - 1 + order.length) % order.length]
                    }
                    return true
                }
                if (key === Qt.Key_Up || key === Qt.Key_Down || key === Qt.Key_Left || key === Qt.Key_Right) {
                    win.keyboardNavUsed = true
                    if (focusIdx < 0) {
                        focusIdx = (key === Qt.Key_Up) ? 8 : activeThemeIdx()
                        return true
                    }
                    const firstRow = isWindSelected ? 6 : 7
                    if (focusIdx >= 0 && focusIdx <= 5) {
                        const hexMap = {
                            0: { R: 1, L: 5, D: 3,        U: 8 },
                            1: { R: 2, L: 5, D: 2,        U: 0 },
                            2: { R: 3, L: 4, D: 3,        U: 1 },
                            3: { R: 2, L: 4, D: firstRow, U: 0 },
                            4: { R: 2, L: 5, D: firstRow, U: 5 },
                            5: { R: 1, L: 4, D: 4,        U: 0 }
                        }
                        const dir = key === Qt.Key_Right ? "R" : (key === Qt.Key_Left ? "L" : (key === Qt.Key_Down ? "D" : "U"))
                        focusIdx = hexMap[focusIdx][dir]
                        return true
                    }
                    if (focusIdx === 6) {
                        if (key === Qt.Key_Up) {
                            focusIdx = 3
                        } else if (key === Qt.Key_Down) {
                            focusIdx = 7
                        } else if (key === Qt.Key_Left || key === Qt.Key_Right) {
                            const modes = ["auto", "dark", "light"]
                            const curI = Math.max(0, modes.indexOf(windScheme))
                            const nextI = (curI + (key === Qt.Key_Right ? 1 : -1) + modes.length) % modes.length
                            if (win.barController && "setWindColorScheme" in win.barController)
                                win.barController.setWindColorScheme(modes[nextI])
                        }
                        return true
                    }
                    if (focusIdx === 7) {
                        if (key === Qt.Key_Up)
                            focusIdx = isWindSelected ? 6 : 3
                        else if (key === Qt.Key_Down)
                            focusIdx = 8
                        else if (key === Qt.Key_Right)
                            win.activePage = "wallpaper"
                        return true
                    }
                    if (focusIdx === 8) {
                        if (key === Qt.Key_Up) {
                            focusIdx = 7
                        } else if (key === Qt.Key_Down) {
                            focusIdx = 0
                        } else if ((key === Qt.Key_Left || key === Qt.Key_Right) && brightnessControl.available) {
                            const step = (modifiers & Qt.ShiftModifier) ? 10 : 5
                            const curB = Math.round(Math.max(0, brightnessControl.brightness))
                            const nextB = Math.max(0, Math.min(100, curB + (key === Qt.Key_Right ? step : -step)))
                            brightnessControl.setBrightness(nextB)
                        }
                        return true
                    }
                    return true
                }
                if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
                    if (focusIdx < 0)
                        return false
                    win.keyboardNavUsed = true
                    if (focusIdx >= 0 && focusIdx <= 5) {
                        win.selectPondTheme(themeButtons[focusIdx].key)
                    } else if (focusIdx === 6 && isWindSelected) {
                        const modes = ["auto", "dark", "light"]
                        const nextI = (Math.max(0, modes.indexOf(windScheme)) + 1) % modes.length
                        if (win.barController && "setWindColorScheme" in win.barController)
                            win.barController.setWindColorScheme(modes[nextI])
                    } else if (focusIdx === 7) {
                        win.activePage = "wallpaper"
                    }
                    return true
                }
                return false
            }

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "Appearance"
            }

            // 1. Hexagonal 6-Dot Theme Dial (clean dots without connecting lines)
            Item {
                x: 20
                y: 66
                width: 540
                height: 286

                Text {
                    x: 22
                    y: 133
                    text: "Theme:"
                    color: win.style.text
                    opacity: 0.7
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: 15
                }

                Text {
                    x: 432
                    y: 133
                    text: appModal.themeButtons.find(t => t.key === appModal.dialThemeKey)?.label ?? "Daylight"
                    color: {
                        const lc = appModal.themeButtons.find(t => t.key === appModal.dialThemeKey)?.labelColor ?? ""
                        return lc !== "" ? lc : Qt.alpha(win.style.accent, 0.75)
                    }
                    font.family: win.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: 15
                }

                Text {
                    x: 432
                    y: 157
                    readonly property string previewKey: appModal.hoveredTheme !== ""
                        ? appModal.hoveredTheme
                        : ((appModal.focusIdx >= 0 && appModal.focusIdx < appModal.themeButtons.length)
                            ? appModal.themeButtons[appModal.focusIdx].key
                            : "")
                    text: previewKey && previewKey !== appModal.dialThemeKey
                        ? (appModal.themeButtons.find(t => t.key === previewKey)?.label ?? "")
                        : ""
                    color: Qt.alpha(win.style.text, 0.65)
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: 14
                }

                Repeater {
                    model: appModal.themeButtons
                    delegate: Item {
                        id: tNode
                        required property var modelData
                        required property int index
                        readonly property bool selected: appModal.dialThemeKey === modelData.key
                        readonly property bool hovered: tnArea.containsMouse
                        readonly property bool focused: appModal.focusIdx === index
                        readonly property bool highlighted: hovered || focused
                        readonly property bool isDaylight: modelData.key === "daylight"
                        readonly property real emphasis: highlighted || selected ? 1 : 0
                        readonly property color glyphTint: selected ? modelData.activeGlyph
                            : highlighted ? modelData.hoverGlyph : win.style.text

                        x: modelData.x
                        y: modelData.y
                        width: 76
                        height: 76

                        // Keyboard focus halo ring
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -4
                            radius: width / 2
                            visible: tNode.focused
                            color: "transparent"
                            border.width: 2
                            border.color: win.style.accent
                            antialiasing: true
                        }

                        Gradient {
                            id: daylightGrad
                            GradientStop { position: 0.0; color: "#496070" }
                            GradientStop { position: 1.0; color: "#E7BDA7" }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: win.style.isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.11)
                            border.width: 1
                            border.color: win.style.isLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.14)
                            opacity: 1 - tNode.emphasis
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.InOutCubic } }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: tNode.isDaylight ? "transparent" : tNode.modelData.hoverFill
                            gradient: tNode.isDaylight ? daylightGrad : null
                            opacity: tNode.highlighted && !tNode.selected ? (tNode.isDaylight ? 0.50 : 1) : 0
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.InOutCubic } }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: tNode.isDaylight ? "transparent" : tNode.modelData.activeFill
                            gradient: tNode.isDaylight ? daylightGrad : null
                            opacity: tNode.selected ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.InOutCubic } }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 44
                            height: 44
                            source: Qt.resolvedUrl(`../Shared/assets/appearance/${tNode.modelData.key}-symbol.svg`)
                            sourceSize: Qt.size(88, 88)
                            rotation: tNode.modelData.turn * (1 - tNode.emphasis)
                            scale: (34 + 10 * tNode.emphasis) / 44
                            opacity: 0.65 + 0.35 * tNode.emphasis
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: tNode.glyphTint
                            }
                            Behavior on rotation { NumberAnimation { duration: 250; easing.type: Easing.InOutCubic } }
                            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.InOutCubic } }
                        }

                        MouseArea {
                            id: tnArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: appModal.hoveredTheme = tNode.modelData.key
                            onExited: if (appModal.hoveredTheme === tNode.modelData.key) appModal.hoveredTheme = ""
                            onClicked: win.selectPondTheme(tNode.modelData.key)
                        }
                    }
                }
            }

            Column {
                x: win.style.modalContentPadding
                y: 364
                width: appModal.width - win.style.modalContentPadding * 2
                spacing: win.style.spaceSm

                // Wind Dark / Light / Auto mode selector (shown when Wind theme is active)
                PondListRow {
                    visible: appModal.isWindSelected
                    width: parent.width
                    style: win.style
                    rowHeight: 56
                    bordered: true
                    clickable: false
                    restFill: appModal.focusIdx === 6 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: appModal.focusIdx === 6 ? win.style.accent : win.style.outline
                    border.width: appModal.focusIdx === 6 ? 1.5 : 1

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Wind mode"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    PondSegmentedControl {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        variant: "subtle"
                        segmentWidth: 50
                        model: [
                            { id: "auto", label: "Auto" },
                            { id: "dark", label: "Dark" },
                            { id: "light", label: "Light" }
                        ]
                        currentIndex: appModal.windScheme === "dark" ? 1 : (appModal.windScheme === "light" ? 2 : 0)
                        onSelected: (index, item) => {
                            if (win.barController && "setWindColorScheme" in win.barController && item && item.id)
                                win.barController.setWindColorScheme(item.id)
                        }
                    }
                }

                // Wallpaper navigation row (opens Wallpaper subpage)
                PondListRow {
                    width: parent.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
                    restFill: appModal.focusIdx === 7 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: appModal.focusIdx === 7 ? win.style.accent : win.style.outline
                    border.width: appModal.focusIdx === 7 ? 1.5 : 1
                    onClicked: win.activePage = "wallpaper"

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Wallpaper"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: appModal.dynamicEnabled ? "Dynamic" : "Custom"
                            color: win.style.text
                            opacity: 0.65
                            font.family: win.style.bodyFontFamily
                            font.pixelSize: win.style.fontSubhead
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u203A"
                            color: win.style.text
                            opacity: 0.65
                            font.family: win.style.bodyFontFamily
                            font.pixelSize: 18
                        }
                    }
                }

                // Screen brightness slider row
                PondListRow {
                    width: parent.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    clickable: false
                    restFill: appModal.focusIdx === 8 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: appModal.focusIdx === 8 ? win.style.accent : win.style.outline
                    border.width: appModal.focusIdx === 8 ? 1.5 : 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: win.style.modalRowPadding
                        anchors.rightMargin: win.style.modalRowPadding
                        spacing: win.style.spaceMd

                        PondIcon {
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                            style: win.style
                            size: 18
                            source: Qt.resolvedUrl("../Shared/assets/brightness.svg")
                        }

                        Text {
                            text: "Screen brightness"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondSlider {
                            Layout.fillWidth: true
                            style: win.style
                            externalValue: Math.max(0, brightnessControl.brightness) / 100
                            interactive: brightnessControl.available
                            onMoved: brightnessControl.setBrightness(Math.round(value * 100))
                        }

                        Text {
                            text: brightnessControl.available ? `${Math.round(Math.max(0, brightnessControl.brightness))}%` : "N/A"
                            color: win.style.text
                            opacity: 0.65
                            font.family: win.style.bodyFontFamily
                            font.pixelSize: win.style.fontBody
                            Layout.minimumWidth: 34
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 5
                accessibleLabel: "Back to settings"
                onClicked: win.activePage = ""
            }
        }
    }

    // Modal 2b: Wallpaper Picker Subpage (PondOS WallpaperPicker + Figma interval-selector)
    Component {
        id: wallpaperModalComp

        Item {
            id: wpModal

            property date nowTime: new Date()
            readonly property var skyInfo: win.computeSkyInfo(nowTime)
            readonly property bool dynamicEnabled: win.barController && ("wallpaperDynamicEnabled" in win.barController) ? !!win.barController.wallpaperDynamicEnabled : false
            readonly property int intervalMinutes: win.barController && ("wallpaperIntervalMinutes" in win.barController) ? Number(win.barController.wallpaperIntervalMinutes) : 5
            readonly property string currentWallpaper: win.barController && ("wallpaperCurrentPath" in win.barController) ? (win.barController.wallpaperCurrentPath || "") : ""
            readonly property var customItems: win.barController && ("wallpaperItems" in win.barController) ? (win.barController.wallpaperItems || []) : []
            readonly property var includedItems: win.barController && ("includedWallpapers" in win.barController) ? (win.barController.includedWallpapers || []) : []
            readonly property var thumbMap: win.barController && ("wallpaperThumbs" in win.barController) ? (win.barController.wallpaperThumbs || ({})) : ({})
            readonly property bool wallpaperBusy: win.barController && ("wallpaperBusy" in win.barController) ? !!win.barController.wallpaperBusy : false

            readonly property var tileModel: {
                const list = [
                    { isAdd: true, isIncluded: false, path: "" }
                ]
                const seen = ({})
                for (let i = 0; i < customItems.length; i++) {
                    const it = customItems[i]
                    if (it && it.path) {
                        const k = it.path.toLowerCase()
                        if (!seen[k]) {
                            seen[k] = true
                            list.push({ isAdd: false, isIncluded: false, path: it.path })
                        }
                    }
                }
                for (let j = 0; j < includedItems.length; j++) {
                    const p = includedItems[j]
                    if (p) {
                        const k = p.toLowerCase()
                        if (!seen[k]) {
                            seen[k] = true
                            list.push({ isAdd: false, isIncluded: true, path: p })
                        }
                    }
                }
                return list
            }

            function wpTitle(p: string, included: bool): string {
                const name = baseName(p).replace(/\.[^/.]+$/, "")
                const idx = name.indexOf("_")
                const raw = idx >= 0 ? name.slice(0, idx) : name
                return raw.replace(/\b\w/g, c => c.toUpperCase())
            }

            function wpSubtitle(p: string, included: bool): string {
                const name = baseName(p).replace(/\.[^/.]+$/, "")
                const idx = name.indexOf("_")
                if (idx >= 0)
                    return name.slice(idx + 1).replace(/\b\w/g, c => c.toUpperCase())
                return included ? "Included" : "Custom"
            }

            function toFileUrl(p: string): string {
                if (!p) return ""
                return encodeURI("file:///" + p.replace(/\\/g, "/")).replace(/#/g, "%23")
            }

            function toThumbUrl(p: string): string {
                if (!p) return ""
                const k = p.toLowerCase()
                if (thumbMap && (k in thumbMap) && thumbMap[k])
                    return toFileUrl(thumbMap[k])
                return toFileUrl(p)
            }

            function baseName(p: string): string {
                if (!p) return ""
                const parts = p.split(/[\\/]/)
                return parts[parts.length - 1] || p
            }

            implicitWidth: 624
            implicitHeight: Math.min(640, Math.max(400, win.height - 70))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            Timer {
                interval: 60000
                repeat: true
                running: wpModal.visible
                onTriggered: wpModal.nowTime = new Date()
            }

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "Wallpaper"
            }

            // Dedicated Dynamic Wallpaper row (preview + status + Figma interval-selector)
            Item {
                id: dynamicBannerWrap
                x: 30
                y: 78
                width: wpModal.width - 60
                height: 72

                // Outer selection ring when Dynamic is active
                Rectangle {
                    anchors.fill: dynamicBanner
                    anchors.margins: -4
                    visible: wpModal.dynamicEnabled
                    radius: 16
                    color: "transparent"
                    border.width: 1
                    border.color: win.style.accent
                    antialiasing: true
                }

                Rectangle {
                    id: dynamicBanner
                    anchors.fill: parent
                    radius: win.style.rowRadius
                    color: dynamicHover.hovered ? win.style.controlHover : win.style.drawerFill
                    antialiasing: true

                    Behavior on color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }

                    // Clickable left/background area selects Dynamic Wallpaper
                    MouseArea {
                        id: dynamicArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (win.barController && "setDynamicWallpaperEnabled" in win.barController)
                                win.barController.setDynamicWallpaperEnabled(true)
                        }
                    }

                    HoverHandler { id: dynamicHover; cursorShape: Qt.PointingHandCursor }

                    // Live Sky Preview thumbnail
                    Item {
                        id: dynPreviewWrap
                        x: 12
                        y: 12
                        width: 76
                        height: 48

                        Rectangle {
                            id: dynMask
                            anchors.fill: parent
                            radius: 8
                            visible: false
                            layer.enabled: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: dynMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: wpModal.skyInfo.c0 }
                                GradientStop { position: 0.55; color: wpModal.skyInfo.c1 }
                                GradientStop { position: 1.0; color: wpModal.skyInfo.c2 }
                            }
                        }

                        // Small white checkmark badge when Dynamic is selected
                        Rectangle {
                            visible: wpModal.dynamicEnabled
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 4
                            width: 18
                            height: 18
                            radius: 9
                            color: "#FFFFFF"
                            z: 2

                            Image {
                                anchors.centerIn: parent
                                width: 11
                                height: 11
                                source: Qt.resolvedUrl("../Shared/assets/check.svg")
                                sourceSize: Qt.size(22, 22)
                            }
                        }
                    }

                    // Title & sky status
                    Column {
                        x: dynPreviewWrap.x + dynPreviewWrap.width + 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, intervalSelector.x - x - 12)
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: "Dynamic Sky"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 14
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: wpModal.wallpaperBusy
                                ? "Updating..."
                                : `${wpModal.skyInfo.label} · Auto refresh`
                            color: win.style.text
                            opacity: 0.58
                            font.family: win.style.bodyFontFamily
                            font.pixelSize: 12
                        }
                    }

                    // Dynamic Interval Selector (shared PondSegmentedControl)
                    PondSegmentedControl {
                        id: intervalSelector
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.spaceMd
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        segmentWidth: 40
                        model: [
                            { label: "1m", val: 1 },
                            { label: "3m", val: 3 },
                            { label: "5m", val: 5 },
                            { label: "15m", val: 15 },
                            { label: "30m", val: 30 },
                            { label: "60m", val: 60 }
                        ]
                        currentIndex: Math.max(0, [1, 3, 5, 15, 30, 60].indexOf(wpModal.intervalMinutes))
                        onSelected: (index, item) => {
                            if (win.barController && "setWallpaperInterval" in win.barController)
                                win.barController.setWallpaperInterval(item.val)
                        }
                    }
                }
            }

            // 2-Column Virtualized Custom Wallpaper Grid (Choose an image + added custom wallpapers)
            GridView {
                id: wpGrid
                x: 24
                y: 164
                width: 576
                height: Math.max(180, wpModal.height - 178)
                cellWidth: 288
                cellHeight: 167
                clip: true
                cacheBuffer: 1000
                boundsBehavior: Flickable.StopAtBounds
                model: wpModal.tileModel

                delegate: Item {
                    id: wpTile
                    required property var modelData
                    readonly property bool isAdd: !!modelData.isAdd
                    readonly property bool isIncluded: !!modelData.isIncluded
                    readonly property string filePath: modelData.path || ""
                    readonly property bool selected: !isAdd && !wpModal.dynamicEnabled
                        && wpModal.currentWallpaper.toLowerCase() === filePath.toLowerCase()
                    readonly property bool highlighted: tileHover.hovered

                    width: 288
                    height: 167

                    // Outer selection ring (1px accent, 4px outside tile)
                    Rectangle {
                        anchors.fill: tileBody
                        anchors.margins: -4
                        visible: wpTile.selected
                        radius: 16
                        color: "transparent"
                        border.width: 1
                        border.color: win.style.accent
                        antialiasing: true
                    }

                    // Tile surface (276x155, radius 12)
                    Item {
                        id: tileBody
                        x: 6
                        y: 6
                        width: 276
                        height: 155

                        Rectangle {
                            id: tileMask
                            anchors.fill: parent
                            radius: 12
                            visible: false
                            layer.enabled: true
                        }

                        // Tile 0: Choose an image
                        Rectangle {
                            anchors.fill: parent
                            visible: wpTile.isAdd
                            radius: 12
                            color: wpTile.highlighted ? win.style.controlHover : win.style.drawerFill
                            antialiasing: true

                            Behavior on color { ColorAnimation { duration: 100 } }

                            Image {
                                id: addWpIcon
                                x: 16
                                y: 16
                                width: 32
                                height: 32
                                source: Qt.resolvedUrl("../Shared/assets/appearance/add-wallpaper.svg")
                                sourceSize: Qt.size(64, 64)
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: addWpIcon
                                source: addWpIcon
                                colorization: 1.0
                                colorizationColor: win.style.text
                                opacity: 0.7
                            }

                            Text {
                                x: 24
                                y: 110
                                text: "Choose an image"
                                color: win.style.text
                                font.family: win.style.titleFontFamily
                                font.pixelSize: 20
                            }
                        }

                        // Tile 1+: Custom Image clipped cleanly to radius 12
                        Item {
                            anchors.fill: parent
                            visible: !wpTile.isAdd
                            layer.enabled: visible
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: tileMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: win.style.backSurface

                                // Custom Wallpaper Thumbnail (uses pre-generated 368x207 JPEG cache for instant load)
                                Image {
                                    anchors.fill: parent
                                    asynchronous: true
                                    cache: true
                                    autoTransform: true
                                    fillMode: Image.PreserveAspectCrop
                                    source: wpTile.isAdd ? "" : wpModal.toThumbUrl(wpTile.filePath)
                                    sourceSize: Qt.size(368, 207)
                                }
                            }

                            // Hover bottom gradient + title/subtitle
                            Item {
                                anchors.fill: parent
                                visible: wpTile.highlighted

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 55
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.6) }
                                    }
                                }

                                Text {
                                    x: 12
                                    y: 112
                                    width: parent.width - 58
                                    text: wpModal.wpTitle(wpTile.filePath, wpTile.isIncluded)
                                    elide: Text.ElideRight
                                    color: "#FFFFFF"
                                    font.family: win.style.bodyFontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: 13
                                }

                                Text {
                                    x: 12
                                    y: 129
                                    width: parent.width - 58
                                    text: wpModal.wpSubtitle(wpTile.filePath, wpTile.isIncluded)
                                    elide: Text.ElideRight
                                    color: Qt.rgba(1, 1, 1, 0.55)
                                    font.family: win.style.bodyFontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: 13
                                }
                            }

                            // Hover-only remove button on user-added custom images
                            Rectangle {
                                visible: !wpTile.isAdd && !wpTile.isIncluded && (tileHover.hovered || delTileMouse.containsMouse)
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 8
                                width: 22
                                height: 22
                                radius: 11
                                color: delTileMouse.containsMouse ? Qt.rgba(0, 0, 0, 0.78) : Qt.rgba(0, 0, 0, 0.55)
                                z: 3

                                Text {
                                    anchors.centerIn: parent
                                    text: "\u00D7"
                                    color: "#FFFFFF"
                                    font.pixelSize: 13
                                }

                                MouseArea {
                                    id: delTileMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        mouse.accepted = true
                                        if (win.barController && "removeWallpaperItem" in win.barController)
                                            win.barController.removeWallpaperItem(wpTile.filePath)
                                    }
                                }
                            }

                            // Bottom-right white checkmark badge when selected
                            Rectangle {
                                visible: wpTile.selected
                                x: parent.width - 38
                                y: parent.height - 38
                                width: 26
                                height: 26
                                radius: 13
                                color: "#FFFFFF"
                                z: 2

                                Image {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    source: Qt.resolvedUrl("../Shared/assets/check.svg")
                                    sourceSize: Qt.size(32, 32)
                                }
                            }
                        }

                        HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            enabled: !delTileMouse.containsMouse
                            onTapped: {
                                if (!win.barController)
                                    return
                                if (wpTile.isAdd) {
                                    if ("browseWallpaperFiles" in win.barController)
                                        win.barController.browseWallpaperFiles()
                                } else {
                                    if ("setCustomWallpaper" in win.barController)
                                        win.barController.setCustomWallpaper(wpTile.filePath)
                                }
                            }
                        }
                    }
                }
            }

            // Outer modal-edge scrollbar (shared PondScrollBar)
            PondScrollBar {
                style: win.style
                flickable: wpGrid
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 5
                accessibleLabel: "Back to appearance"
                onClicked: win.activePage = "appearance"
            }
        }
    }

    // Modal 3: System Modal (standardized 30px modalContentPadding, shared PondListRow & PondSegmentedControl)
    Component {
        id: systemModalComp

        Item {
            id: sysModal
            readonly property real maxTenItemsHeight: {
                const kids = sysCol.children
                let h = 0
                let count = 0
                for (let i = 0; i < kids.length; i++) {
                    const ch = kids[i]
                    if (!ch || !ch.visible || ch.height <= 0)
                        continue
                    if (count > 0)
                        h += sysCol.spacing
                    h += ch.height
                    count++
                    if (count >= 10)
                        break
                }
                return h > 0 ? h : (10 * win.style.modalRowHeight + 9 * win.style.spaceSm)
            }

            implicitWidth: win.style.modalWidth
            implicitHeight: Math.min(
                82 + Math.min(sysCol.implicitHeight, maxTenItemsHeight) + win.style.modalContentPadding,
                Math.max(240, win.height - 70)
            )
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            property int focusIdx: -1 // 0..12 rows
            readonly property int rowCount: 8 + shortcuts.length

            readonly property var shortcuts: [
                { title: "Display Settings", uri: "ms-settings:display" },
                { title: "Sound Settings", uri: "ms-settings:sound" },
                { title: "Network & Internet", uri: "ms-settings:network" },
                { title: "Time & Language", uri: "ms-settings:dateandtime" },
                { title: "Windows Update", uri: "ms-settings:windowsupdate" }
            ]

            Component.onCompleted: {
                if (win.keyboardNavUsed)
                    focusIdx = 0
            }

            function setDndState(nextState: bool) {
                if (dndCenter.doNotDisturbAvailable) {
                    dndCenter.setDoNotDisturb(nextState)
                } else if (dndFallback.available) {
                    const isOn = (dndFallback.status === "priority" || dndFallback.status === "alarms")
                    if (isOn !== nextState)
                        dndFallback.toggle("priority")
                }
            }

            function handleNavKey(key: int, modifiers: int): bool {
                const isBacktab = (key === Qt.Key_Backtab) || (key === Qt.Key_Tab && !!(modifiers & Qt.ShiftModifier))
                const isTab = (key === Qt.Key_Tab) && !(modifiers & Qt.ShiftModifier)

                if (key === Qt.Key_Backspace) {
                    win.activePage = ""
                    return true
                }
                if (isTab || key === Qt.Key_Down) {
                    win.keyboardNavUsed = true
                    focusIdx = focusIdx < 0 ? 0 : ((focusIdx + 1) % rowCount)
                    return true
                }
                if (isBacktab || key === Qt.Key_Up) {
                    win.keyboardNavUsed = true
                    focusIdx = focusIdx < 0 ? (rowCount - 1) : ((focusIdx - 1 + rowCount) % rowCount)
                    return true
                }
                if (key === Qt.Key_Left || key === Qt.Key_Right) {
                    win.keyboardNavUsed = true
                    if (focusIdx < 0) {
                        focusIdx = 0
                        return true
                    }
                    if (focusIdx === 0) {
                        setDndState(key === Qt.Key_Right)
                        return true
                    }
                    if (focusIdx === 1) {
                        if (win.barController && "setClockHour24" in win.barController)
                            win.barController.setClockHour24(key === Qt.Key_Right)
                        return true
                    }
                    if (key === Qt.Key_Right) {
                        if (focusIdx === 2) win.activePage = "keybinds"
                        else if (focusIdx === 3) win.activePage = "pinnedApps"
                        else if (focusIdx === 4) win.activePage = "quickLaunch"
                        else if (focusIdx === 5) win.activePage = "keyOverlay"
                        else if (focusIdx === 6) win.activePage = "customize"
                        else if (focusIdx === 7) win.activePage = "idleIndicators"
                    }
                    return true
                }
                if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
                    if (focusIdx < 0)
                        return false
                    win.keyboardNavUsed = true
                    if (focusIdx === 0) {
                        const isOn = dndCenter.doNotDisturbAvailable
                            ? dndCenter.doNotDisturb
                            : (dndFallback.status === "priority" || dndFallback.status === "alarms")
                        setDndState(!isOn)
                    } else if (focusIdx === 1) {
                        const is24 = win.barController && ("clockHour24" in win.barController) ? !!win.barController.clockHour24 : false
                        if (win.barController && "setClockHour24" in win.barController)
                            win.barController.setClockHour24(!is24)
                    } else if (focusIdx === 2) {
                        win.activePage = "keybinds"
                    } else if (focusIdx === 3) {
                        win.activePage = "pinnedApps"
                    } else if (focusIdx === 4) {
                        win.activePage = "quickLaunch"
                    } else if (focusIdx === 5) {
                        win.activePage = "keyOverlay"
                    } else if (focusIdx === 6) {
                        win.activePage = "customize"
                    } else if (focusIdx === 7) {
                        win.activePage = "idleIndicators"
                    } else if (focusIdx >= 8 && focusIdx < rowCount) {
                        Qt.openUrlExternally(shortcuts[focusIdx - 8].uri)
                        win.dismissOverlay("")
                    }
                    return true
                }
                return false
            }

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "System"
            }

            Flickable {
                id: sysFlick
                x: win.style.modalContentPadding
                y: 82
                width: sysModal.implicitWidth - win.style.modalContentPadding * 2
                height: sysModal.implicitHeight - 82 - win.style.modalContentPadding
                contentWidth: width
                contentHeight: sysCol.implicitHeight
                interactive: contentHeight > height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: sysCol
                    width: sysFlick.width
                    spacing: win.style.spaceSm

                // Do Not Disturb row
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    clickable: false
                    restFill: sysModal.focusIdx === 0 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: sysModal.focusIdx === 0 ? win.style.accent : win.style.outline
                    border.width: sysModal.focusIdx === 0 ? 1.5 : 1

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Do Not Disturb"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    PondToggle {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        checked: dndCenter.doNotDisturbAvailable
                            ? dndCenter.doNotDisturb
                            : (dndFallback.status === "priority" || dndFallback.status === "alarms")
                        enabled: dndCenter.doNotDisturbAvailable || dndFallback.available
                        onToggled: nextState => {
                            if (dndCenter.doNotDisturbAvailable)
                                dndCenter.setDoNotDisturb(nextState)
                            else
                                dndFallback.toggle("priority")
                        }
                    }
                }

                // Time Format row (12h / 24h shared segmented control)
                PondListRow {
                    id: timeFormatRow
                    readonly property bool is24h: win.barController && ("clockHour24" in win.barController)
                        ? !!win.barController.clockHour24
                        : false

                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    clickable: false
                    restFill: sysModal.focusIdx === 1 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: sysModal.focusIdx === 1 ? win.style.accent : win.style.outline
                    border.width: sysModal.focusIdx === 1 ? 1.5 : 1

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Time Format"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    PondSegmentedControl {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.spaceMd
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        segmentWidth: 48
                        model: [
                            { label: "12h", val: false },
                            { label: "24h", val: true }
                        ]
                        currentIndex: timeFormatRow.is24h ? 1 : 0
                        onSelected: (index, item) => {
                            if (win.barController && "setClockHour24" in win.barController)
                                win.barController.setClockHour24(item.val)
                        }
                    }
                }

                // Keybinds subpage navigation row
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
                    restFill: sysModal.focusIdx === 2 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: sysModal.focusIdx === 2 ? win.style.accent : win.style.outline
                    border.width: sysModal.focusIdx === 2 ? 1.5 : 1
                    onClicked: win.activePage = "keybinds"

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Keybinds"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u203A"
                        color: win.style.text
                        opacity: 0.65
                        font.family: win.style.bodyFontFamily
                        font.pixelSize: 18
                    }
                }

                // Pinned apps subpage navigation row
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
                    restFill: sysModal.focusIdx === 3 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: sysModal.focusIdx === 3 ? win.style.accent : win.style.outline
                    border.width: sysModal.focusIdx === 3 ? 1.5 : 1
                    onClicked: win.activePage = "pinnedApps"

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Pinned apps"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u203A"
                        color: win.style.text
                        opacity: 0.65
                        font.family: win.style.bodyFontFamily
                        font.pixelSize: 18
                    }
                }

                // Quick launch subpage navigation row
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
                    restFill: sysModal.focusIdx === 4 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: sysModal.focusIdx === 4 ? win.style.accent : win.style.outline
                    border.width: sysModal.focusIdx === 4 ? 1.5 : 1
                    onClicked: win.activePage = "quickLaunch"

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Quick launch"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u203A"
                        color: win.style.text
                        opacity: 0.65
                        font.family: win.style.bodyFontFamily
                        font.pixelSize: 18
                    }
                }

                // Key overlay subpage navigation row
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
                    restFill: sysModal.focusIdx === 5 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: sysModal.focusIdx === 5 ? win.style.accent : win.style.outline
                    border.width: sysModal.focusIdx === 5 ? 1.5 : 1
                    onClicked: win.activePage = "keyOverlay"

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Key overlay"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u203A"
                        color: win.style.text
                        opacity: 0.65
                        font.family: win.style.bodyFontFamily
                        font.pixelSize: 18
                    }
                }

                // Customize sidebar components subpage navigation row
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
                    restFill: sysModal.focusIdx === 6 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: sysModal.focusIdx === 6 ? win.style.accent : win.style.outline
                    border.width: sysModal.focusIdx === 6 ? 1.5 : 1
                    onClicked: win.activePage = "customize"

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Customize sidebar"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u203A"
                        color: win.style.text
                        opacity: 0.65
                        font.family: win.style.bodyFontFamily
                        font.pixelSize: 18
                    }
                }

                // Idle & Indicators subpage navigation row (combines Fade sidebar, Screen idle fade, Terminal indicator style)
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
                    restFill: sysModal.focusIdx === 7 ? win.style.drawerRowHover : win.style.drawerFill
                    borderColor: sysModal.focusIdx === 7 ? win.style.accent : win.style.outline
                    border.width: sysModal.focusIdx === 7 ? 1.5 : 1
                    onClicked: win.activePage = "idleIndicators"

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Idle & Indicators"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u203A"
                        color: win.style.text
                        opacity: 0.65
                        font.family: win.style.bodyFontFamily
                        font.pixelSize: 18
                    }
                }

                Repeater {
                    model: sysModal.shortcuts
                    delegate: PondListRow {
                        id: scRow
                        required property var modelData
                        required property int index
                        width: sysCol.width
                        style: win.style
                        rowHeight: win.style.modalCompactRowHeight
                        bordered: true
                        hoverFill: win.style.drawerRowHover
                        restFill: sysModal.focusIdx === (8 + index) ? win.style.drawerRowHover : win.style.drawerFill
                        borderColor: sysModal.focusIdx === (8 + index) ? win.style.accent : win.style.outline
                        border.width: sysModal.focusIdx === (8 + index) ? 1.5 : 1
                        onClicked: {
                            Qt.openUrlExternally(scRow.modelData.uri)
                            win.dismissOverlay("")
                        }

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: scRow.modelData.title
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }
                    }
                }
                }
            }

            PondScrollBar {
                style: win.style
                flickable: sysFlick
                verticalInset: 24
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 5
                accessibleLabel: "Back to settings"
                onClicked: win.activePage = ""
            }
        }
    }

    // Modal 3b: Idle & Indicators Subpage (combines Fade sidebar, Screen idle fade, Terminal indicator style)
    Component {
        id: idleIndicatorsModalComp

        Item {
            id: idleModal
            implicitWidth: win.style.modalWidth
            implicitHeight: 82 + idleCol.implicitHeight + win.style.modalContentPadding
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "Idle & Indicators"
            }

            Column {
                id: idleCol
                x: win.style.modalContentPadding
                y: 82
                width: idleModal.implicitWidth - win.style.modalContentPadding * 2
                spacing: win.style.spaceSm

                // 1. Fade sidebar when idle
                PondListRow {
                    width: idleCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    clickable: false

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Fade sidebar when idle"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    PondToggle {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        checked: (win.barController && "sidebarIdleFadeEnabled" in win.barController)
                            ? !!win.barController.sidebarIdleFadeEnabled : false
                        onToggled: checked => {
                            if (win.barController && "setSidebarIdleFadeEnabled" in win.barController)
                                win.barController.setSidebarIdleFadeEnabled(checked)
                        }
                    }
                }

                // 2. Screen idle fade timeout
                PondListRow {
                    id: screenIdleSubRow
                    readonly property var presets: [
                        { label: "Off", val: 0 },
                        { label: "1m", val: 60 },
                        { label: "5m", val: 300 },
                        { label: "10m", val: 600 },
                        { label: "15m", val: 900 }
                    ]
                    readonly property int curSec: (win.barController && "screenIdleTimeoutSec" in win.barController)
                        ? Number(win.barController.screenIdleTimeoutSec || 0) : 0
                    readonly property int curIdx: {
                        const i = presets.findIndex(p => p.val === curSec)
                        return i >= 0 ? i : 0
                    }

                    width: idleCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    clickable: false

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Screen idle fade"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    PondSegmentedControl {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.spaceMd
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        segmentWidth: 42
                        model: screenIdleSubRow.presets
                        currentIndex: screenIdleSubRow.curIdx
                        onSelected: (index, item) => {
                            if (win.barController && "setScreenIdleTimeoutSec" in win.barController)
                                win.barController.setScreenIdleTimeoutSec(item.val)
                        }
                    }
                }

                // 3. Minimap terminal indicator style
                PondListRow {
                    id: termLoaderSubRow
                    readonly property var stylesModel: [
                        { label: "Square", val: 1 },
                        { label: "Hourglass", val: 2 },
                        { label: "Sprout", val: 3 },
                        { label: "Flower", val: 4 }
                    ]
                    readonly property int curVar: (win.barController && "terminalLoaderVariant" in win.barController)
                        ? Math.max(1, Math.min(4, Number(win.barController.terminalLoaderVariant || 1))) : 1

                    width: idleCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    clickable: false

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Terminal indicator"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    PondSegmentedControl {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.spaceMd
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        segmentWidth: 66
                        model: termLoaderSubRow.stylesModel
                        currentIndex: termLoaderSubRow.curVar - 1
                        onSelected: (index, item) => {
                            if (win.barController && "setTerminalLoaderVariant" in win.barController)
                                win.barController.setTerminalLoaderVariant(item.val)
                        }
                    }
                }
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 5
                accessibleLabel: "Back to system"
                onClicked: win.activePage = "system"
            }
        }
    }

    // Modal 5: Keybinds Modal (matches PondOS Keybinds dialog)
    Component {
        id: keybindsModalComp

        Item {
            id: kbModal

            property string searchQuery: ""
            property string targetLabel: ""
            property var pendingTokens: []
            property bool comboComplete: false
            property string conflictActionId: ""
            property string conflictActionLabel: ""
            property bool resetting: false

            readonly property bool recordingPopupOpen: win.recordingActionId !== "" && kbModal.conflictActionId === ""
            readonly property bool popupOpen: win.recordingActionId !== "" || kbModal.conflictActionId !== "" || kbModal.resetting
            onPopupOpenChanged: win.keybindsSubPopupOpen = popupOpen
            Component.onDestruction: win.keybindsSubPopupOpen = false

            implicitWidth: 580
            implicitHeight: Math.min(676, Math.max(360, win.height - 70))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            readonly property var categories: [
                {
                    title: "Controls & System",
                    items: [
                        { id: "settings", label: "Open Settings" },
                        { id: "quicklaunch", label: "Open Quick Launch" },
                        { id: "keyoverlay", label: "Toggle Key Overlay" },
                        { id: "systray", label: "Show System Tray" },
                        { id: "audio", label: "Open Volume & Mixer" },
                        { id: "wifi", label: "Open Wi-Fi" },
                        { id: "bluetooth", label: "Open Bluetooth" },
                        { id: "collapse", label: "Toggle Compact Sidebar" }
                    ]
                },
                {
                    title: "Settings Pages",
                    items: [
                        { id: "appearance", label: "Open Appearance" },
                        { id: "wallpaper", label: "Open Wallpaper" },
                        { id: "keybinds", label: "Open Keybinds" },
                        { id: "information", label: "Open Information" }
                    ]
                },
                {
                    title: "Widgets & Dialogs",
                    items: [
                        { id: "clock", label: "Open Clock & Calendar" },
                        { id: "battery", label: "Open Battery & Power" },
                        { id: "weather", label: "Open Weather" },
                        { id: "notifications", label: "Open Notifications" },
                        { id: "obs", label: "Open OBS Studio" },
                        { id: "obsRecord", label: "Toggle OBS Recording" },
                        { id: "obsStream", label: "Toggle OBS Streaming" },
                        { id: "gpu", label: "Open GPU Monitor" },
                        { id: "todo", label: "Open Todo List" }
                    ]
                }
            ]

            readonly property var flatRows: {
                const q = kbModal.searchQuery.trim().toLowerCase()
                const out = []
                for (let i = 0; i < kbModal.categories.length; i++) {
                    const cat = kbModal.categories[i]
                    const matched = []
                    for (let j = 0; j < cat.items.length; j++) {
                        const it = cat.items[j]
                        const combo = (win.keybinds && it.id in win.keybinds) ? (win.keybinds[it.id] || "") : ""
                        if (q.length === 0 || it.label.toLowerCase().indexOf(q) >= 0 || combo.toLowerCase().indexOf(q) >= 0)
                            matched.push({ header: false, id: it.id, label: it.label })
                    }
                    if (matched.length > 0) {
                        out.push({ header: true, title: cat.title })
                        for (let k = 0; k < matched.length; k++)
                            out.push(matched[k])
                    }
                }
                return out
            }

            function isModifierToken(tok: string): bool {
                return ["ctrl", "alt", "shift", "win", "spr"].indexOf(tok) >= 0
            }

            function tokensFor(combo: string): var {
                if (!combo || combo.trim().length === 0)
                    return []
                return combo.split("+").map(part => {
                    const p = part.trim().toLowerCase()
                    if (p === "win" || p === "meta" || p === "super") return "spr"
                    return p
                }).filter(p => p.length > 0)
            }

            function tokensToCombo(tokens: var): string {
                return tokens.map(t => t === "spr" ? "win" : t).join("+")
            }

            function labelForAction(actionId: string): string {
                for (let i = 0; i < categories.length; i++) {
                    const items = categories[i].items
                    for (let j = 0; j < items.length; j++) {
                        if (items[j].id === actionId)
                            return items[j].label
                    }
                }
                return actionId
            }

            function findConflict(actionId: string, combo: string): string {
                if (!win.keybinds || !combo)
                    return ""
                for (const k in win.keybinds) {
                    if (k !== actionId && (win.keybinds[k] || "").toLowerCase() === combo.toLowerCase())
                        return k
                }
                return ""
            }

            function openRecorder(actionId: string, label: string) {
                kbModal.targetLabel = label
                kbModal.pendingTokens = []
                kbModal.comboComplete = false
                kbModal.conflictActionId = ""
                kbModal.conflictActionLabel = ""
                kbModal.resetting = false
                win.recordingActionId = actionId
                keyCaptureTarget.forceActiveFocus(Qt.MouseFocusReason)
            }

            function openResetConfirm() {
                win.recordingActionId = ""
                kbModal.conflictActionId = ""
                kbModal.resetting = true
                keyCaptureTarget.forceActiveFocus(Qt.MouseFocusReason)
            }

            function dismissPopups() {
                win.recordingActionId = ""
                kbModal.pendingTokens = []
                kbModal.comboComplete = false
                kbModal.conflictActionId = ""
                kbModal.conflictActionLabel = ""
                kbModal.resetting = false
                kbModal.forceActiveFocus()
            }

            function commitPendingBind(forceReassign: bool) {
                if (!kbModal.comboComplete || win.recordingActionId === "") {
                    kbModal.dismissPopups()
                    return
                }
                const combo = kbModal.tokensToCombo(kbModal.pendingTokens)
                if (!forceReassign) {
                    const conflictId = kbModal.findConflict(win.recordingActionId, combo)
                    if (conflictId !== "") {
                        kbModal.conflictActionId = conflictId
                        kbModal.conflictActionLabel = kbModal.labelForAction(conflictId)
                        return
                    }
                }
                if (forceReassign && kbModal.conflictActionId !== "" && win.keybindChangeCallback)
                    win.keybindChangeCallback(kbModal.conflictActionId, "")
                if (win.keybindChangeCallback)
                    win.keybindChangeCallback(win.recordingActionId, combo)
                kbModal.dismissPopups()
            }

            function handleRecordKeyPress(event) {
                const k = event.key
                if (k === Qt.Key_Escape) {
                    kbModal.dismissPopups()
                    return
                }
                const modOnlyMap = ({})
                modOnlyMap[Qt.Key_Control] = "ctrl"
                modOnlyMap[Qt.Key_Alt] = "alt"
                modOnlyMap[Qt.Key_AltGr] = "alt"
                modOnlyMap[Qt.Key_Shift] = "shift"
                modOnlyMap[Qt.Key_Meta] = "spr"

                if (k in modOnlyMap) {
                    const modTok = modOnlyMap[k]
                    if (kbModal.comboComplete) {
                        kbModal.pendingTokens = [modTok]
                        kbModal.comboComplete = false
                    } else if (kbModal.pendingTokens.indexOf(modTok) < 0 && kbModal.pendingTokens.length < 3) {
                        kbModal.pendingTokens = kbModal.pendingTokens.concat([modTok])
                    }
                    return
                }

                let keyName = ""
                if (k >= Qt.Key_A && k <= Qt.Key_Z)
                    keyName = String.fromCharCode(97 + (k - Qt.Key_A))
                else if (k >= Qt.Key_0 && k <= Qt.Key_9)
                    keyName = String.fromCharCode(48 + (k - Qt.Key_0))
                else if (k >= Qt.Key_F1 && k <= Qt.Key_F12)
                    keyName = "f" + (1 + (k - Qt.Key_F1))
                else if (k === Qt.Key_Space) keyName = "space"
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) keyName = "enter"
                else if (k === Qt.Key_Tab) keyName = "tab"
                else if (k === Qt.Key_Home) keyName = "home"
                else if (k === Qt.Key_End) keyName = "end"
                else if (k === Qt.Key_Delete) keyName = "delete"
                else if (k === Qt.Key_Backspace) keyName = "backspace"
                else if (k === Qt.Key_Comma) keyName = ","
                else if (k === Qt.Key_Period) keyName = "."
                else if (k === Qt.Key_Slash) keyName = "/"
                else if (k === Qt.Key_Semicolon) keyName = ";"
                else if (k === Qt.Key_Apostrophe) keyName = "'"
                else if (k === Qt.Key_BracketLeft) keyName = "["
                else if (k === Qt.Key_BracketRight) keyName = "]"
                else if (k === Qt.Key_Backslash) keyName = "\\"
                else if (k === Qt.Key_Minus) keyName = "-"
                else if (k === Qt.Key_Equal || k === Qt.Key_Plus) keyName = "+"
                else if (k === Qt.Key_QuoteLeft) keyName = "`"

                if (!keyName)
                    return

                const mods = []
                if (event.modifiers & Qt.MetaModifier) mods.push("spr")
                if (event.modifiers & Qt.ControlModifier) mods.push("ctrl")
                if (event.modifiers & Qt.AltModifier) mods.push("alt")
                if (event.modifiers & Qt.ShiftModifier) mods.push("shift")

                const isFuncKey = (k >= Qt.Key_F1 && k <= Qt.Key_F12)
                if (mods.length === 0 && !isFuncKey)
                    return

                const nextTokens = mods.slice(0, 3)
                nextTokens.push(keyName)
                kbModal.pendingTokens = nextTokens
                kbModal.comboComplete = true
            }

            component PondKeycap: Rectangle {
                id: cap
                property string name: ""
                property bool large: false
                property bool active: false
                property bool empty: false

                readonly property string keyLower: name.toLowerCase()
                readonly property var displayMap: ({
                    win: "spr", meta: "spr", super: "spr", mod: "spr",
                    escape: "esc", delete: "del", backspace: "bksp", caps_lock: "caps"
                })
                readonly property string iconName: ({
                    "=": "plus", plus: "plus", "+": "plus",
                    "-": "minus", minus: "minus",
                    enter: "enter", return: "enter",
                    space: "space"
                })[keyLower] ?? ""
                readonly property color lineColor: active ? win.style.accent : Qt.alpha(win.style.text, 0.2)

                width: large ? 80 : 40
                height: width
                radius: large ? 8 : 4
                color: "transparent"
                border.width: 1
                border.color: lineColor
                opacity: empty ? 0.3 : 1.0
                antialiasing: true

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width * 0.8
                    height: width
                    radius: width / 2
                    visible: !cap.empty
                    color: "transparent"
                    border.width: 1
                    border.color: cap.active ? Qt.alpha(cap.lineColor, 0.2) : cap.lineColor
                    antialiasing: true
                }

                Image {
                    id: capIconImg
                    anchors.centerIn: parent
                    visible: false
                    width: cap.large ? 24 : 16
                    height: width
                    source: cap.iconName !== "" ? Qt.resolvedUrl("../Shared/assets/keys/" + cap.iconName + ".svg") : ""
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectFit
                }

                MultiEffect {
                    anchors.fill: capIconImg
                    source: capIconImg
                    visible: cap.iconName !== ""
                    colorization: 1.0
                    colorizationColor: win.style.text
                }

                Text {
                    readonly property real capHeight: font.pixelSize * 0.707
                    visible: cap.iconName === "" && cap.keyLower !== ""
                    x: (cap.width - width) / 2
                    y: cap.height / 2 - Math.ceil(capHeight / 2) + capHeight - baselineOffset
                    text: cap.displayMap[cap.keyLower] ?? cap.keyLower
                    color: win.style.text
                    font.family: win.style.bodyFontFamily
                    font.weight: cap.large ? Font.Medium : Font.DemiBold
                    font.pixelSize: cap.large ? 15 : 10
                    font.letterSpacing: cap.large ? 0 : 0.1
                }
            }

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            Keys.onEscapePressed: event => {
                if (kbModal.popupOpen) {
                    kbModal.dismissPopups()
                    event.accepted = true
                } else if (kbSearchField.text.length > 0) {
                    kbSearchField.text = ""
                    event.accepted = true
                }
            }

            PondModalHeader {
                style: win.style
                title: "Keybinds"

                PondButton {
                    style: win.style
                    variant: "compact"
                    text: "Reset"
                    enabled: !kbModal.popupOpen
                    onClicked: kbModal.openResetConfirm()
                }

                PondButton {
                    style: win.style
                    variant: "compactAccent"
                    text: "Save"
                    enabled: !kbModal.popupOpen
                    onClicked: {
                        const ctrl = win.barController
                        win.dismissOverlay("")
                        if (ctrl && "context" in ctrl && ctrl.context)
                            Qt.callLater(() => ctrl.context.reload())
                    }
                }
            }

            // Shared PondField search bar (standardized 44px height, 12px radius, 13px font)
            PondField {
                id: kbSearchField
                x: win.style.modalContentPadding
                y: 82
                width: kbModal.width - win.style.modalContentPadding * 2
                style: win.style
                showSearchIcon: true
                clearable: true
                enabled: !kbModal.popupOpen
                placeholderText: "Search keybinds"
                onTextChanged: kbModal.searchQuery = text
                onCleared: kbSearchField.focusEditor()
            }

            ListView {
                id: kbList
                x: win.style.modalRowPadding
                y: 138
                width: kbModal.width - win.style.modalRowPadding * 2
                height: kbModal.height - 150
                bottomMargin: win.style.spaceMd
                clip: true
                enabled: !kbModal.popupOpen
                boundsBehavior: Flickable.StopAtBounds
                model: kbModal.flatRows

                delegate: Item {
                    id: kbListRow
                    required property var modelData
                    required property int index

                    width: kbList.width
                    height: modelData.header ? (index > 0 ? 58 : 48) : win.style.modalRowHeight

                    Text {
                        visible: !!kbListRow.modelData.header
                        x: win.style.modalContentPadding - win.style.modalRowPadding
                        anchors.baseline: parent.bottom
                        anchors.baselineOffset: -14
                        text: kbListRow.modelData.title || ""
                        color: win.style.text
                        font.family: win.style.titleFontFamily
                        font.pixelSize: win.style.fontSectionTitle
                    }

                    PondListRow {
                        id: kbRowCard
                        visible: !kbListRow.modelData.header
                        anchors.fill: parent
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        rowRadius: win.style.rowRadius
                        onClicked: kbModal.openRecorder(kbRowCard.actionId, kbListRow.modelData.label || "")

                        readonly property string actionId: kbListRow.modelData.id || ""
                        readonly property string currentCombo: (win.keybinds && actionId in win.keybinds) ? (win.keybinds[actionId] || "") : ""
                        readonly property var tokens: kbModal.tokensFor(currentCombo)

                        Text {
                            x: win.style.modalContentPadding - win.style.modalRowPadding
                            width: Math.max(0, (kbRowCard.tokens.length > 0 ? kbKeysRow.x : unassignedText.x) - x - win.style.spaceMd)
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: kbListRow.modelData.label || ""
                            color: win.style.text
                            opacity: 0.78
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        Text {
                            id: unassignedText
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            visible: kbRowCard.tokens.length === 0
                            text: "Unassigned"
                            color: win.style.text
                            opacity: 0.35
                            font.family: win.style.bodyFontFamily
                            font.pixelSize: win.style.fontBody
                        }

                        Row {
                            id: kbKeysRow
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.spaceSm
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Repeater {
                                model: kbRowCard.tokens
                                delegate: PondKeycap {
                                    required property string modelData
                                    name: modelData
                                }
                            }
                        }
                    }
                }
            }

            // Outer modal-edge scrollbar (shared PondScrollBar)
            PondScrollBar {
                style: win.style
                flickable: kbList
                enabled: !kbModal.popupOpen
            }

            // Dimmed overlay when recorder, conflict, or reset popup is open
            Rectangle {
                anchors.fill: parent
                radius: win.style.modalRadius
                z: 10
                visible: kbModal.popupOpen
                color: Qt.alpha(win.style.modalSurface, 0.8)

                MouseArea {
                    anchors.fill: parent
                    onClicked: kbModal.dismissPopups()
                }
            }

            // Hidden key-capture target for Recorder / Conflict / Reset popups
            Item {
                id: keyCaptureTarget
                focus: kbModal.popupOpen
                Keys.onPressed: event => {
                    if (!kbModal.popupOpen)
                        return
                    event.accepted = true
                    if (event.isAutoRepeat)
                        return
                    if (kbModal.recordingPopupOpen)
                        kbModal.handleRecordKeyPress(event)
                    else if (event.key === Qt.Key_Escape)
                        kbModal.dismissPopups()
                }
                Keys.onReleased: event => {
                    if (kbModal.popupOpen)
                        event.accepted = true
                }
            }

            // Keybind Recorder Card (Rec dot + 4 Keycap slots + Close / Remove / Done)
            Rectangle {
                id: recorderCard
                anchors.centerIn: parent
                z: 11
                visible: kbModal.recordingPopupOpen
                width: 400
                height: 269
                radius: win.style.panelRadius
                color: Qt.tint(win.style.modalSurface, Qt.rgba(0, 0, 0, 0.25))
                border.width: 1
                border.color: win.style.subtleBorder
                antialiasing: true

                MouseArea {
                    anchors.fill: parent
                    onClicked: {}
                }

                Rectangle {
                    id: recDot
                    x: 25
                    y: 25
                    width: 9
                    height: 9
                    radius: 4.5
                    color: recBlink.lit ? border.color : "transparent"
                    border.width: 1
                    border.color: win.style.recRed

                    Timer {
                        id: recBlink
                        property bool lit: true
                        running: kbModal.recordingPopupOpen
                        repeat: true
                        interval: 500
                        onRunningChanged: lit = true
                        onTriggered: lit = !lit
                    }
                }

                Text {
                    x: 40
                    anchors.baseline: recDot.bottom
                    text: "Rec"
                    color: recDot.border.color
                    font.family: win.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: win.style.fontBody
                }

                Text {
                    id: recPromptPrefix
                    x: 25
                    anchors.baseline: parent.top
                    anchors.baselineOffset: 61
                    text: "Press keys for"
                    color: win.style.text
                    opacity: 0.7
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: win.style.fontButton
                }

                Text {
                    anchors.left: recPromptPrefix.right
                    anchors.leftMargin: 5
                    anchors.baseline: recPromptPrefix.baseline
                    width: Math.max(0, parent.width - x - 25)
                    text: kbModal.targetLabel
                    elide: Text.ElideRight
                    color: win.style.text
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: win.style.fontButton
                }

                Row {
                    x: 25
                    y: 86
                    spacing: 10

                    Repeater {
                        model: 4
                        delegate: PondKeycap {
                            id: recSlot
                            required property int index
                            large: true
                            name: index < kbModal.pendingTokens.length ? kbModal.pendingTokens[index] : ""
                            active: !kbModal.comboComplete && index === kbModal.pendingTokens.length
                            empty: index >= kbModal.pendingTokens.length && !recSlot.active
                        }
                    }
                }

                // Close button (X)
                PondButton {
                    x: 25
                    y: 196
                    width: 48
                    height: win.style.buttonPrimaryHeight
                    style: win.style
                    variant: "secondary"
                    buttonRadius: win.style.radiusPill
                    hoverFill: win.style.controlHover
                    iconSource: Qt.resolvedUrl("../Shared/assets/wifi/close.svg")
                    iconSize: 20
                    onClicked: kbModal.dismissPopups()
                }

                // Remove button
                PondButton {
                    readonly property string currentCombo: (win.keybinds && win.recordingActionId in win.keybinds) ? (win.keybinds[win.recordingActionId] || "") : ""
                    x: 81
                    y: 196
                    width: 96
                    height: win.style.buttonPrimaryHeight
                    style: win.style
                    variant: "secondary"
                    buttonRadius: win.style.radiusPill
                    labelPixelSize: win.style.fontButton
                    labelOpacity: 1.0
                    hoverFill: win.style.controlHover
                    text: "Remove"
                    enabled: currentCombo.length > 0 || kbModal.pendingTokens.length > 0
                    onClicked: {
                        if (win.keybindChangeCallback && win.recordingActionId !== "")
                            win.keybindChangeCallback(win.recordingActionId, "")
                        kbModal.dismissPopups()
                    }
                }

                // Done primary button
                PondButton {
                    x: 185
                    y: 196
                    width: 190
                    style: win.style
                    variant: "primary"
                    text: "Done"
                    onClicked: kbModal.commitPendingBind(false)
                }
            }

            // Conflict Reassign Card
            Rectangle {
                anchors.centerIn: parent
                z: 11
                visible: kbModal.conflictActionId !== ""
                width: 400
                height: 292
                radius: win.style.panelRadius
                color: Qt.tint(win.style.modalSurface, Qt.rgba(0, 0, 0, 0.25))
                border.width: 1
                border.color: win.style.subtleBorder
                antialiasing: true

                MouseArea { anchors.fill: parent; onClicked: {} }

                Row {
                    x: 25
                    y: 25
                    spacing: 10
                    Repeater {
                        model: kbModal.pendingTokens
                        delegate: PondKeycap {
                            required property string modelData
                            large: true
                            name: modelData
                        }
                    }
                }

                Text {
                    x: 25
                    y: 122
                    width: 350
                    wrapMode: Text.WordWrap
                    lineHeight: 26
                    lineHeightMode: Text.FixedHeight
                    textFormat: Text.StyledText
                    color: Qt.alpha(win.style.text, 0.65)
                    font.family: win.style.titleFontFamily
                    font.pixelSize: win.style.fontSectionTitle
                    text: `This shortcut is being used for <font color="${win.style.text}">${kbModal.conflictActionLabel}</font>. Reassign it to <font color="${win.style.text}">${kbModal.targetLabel}</font>?`
                }

                PondButton {
                    x: 25
                    y: 219
                    width: 171
                    height: win.style.buttonPrimaryHeight
                    style: win.style
                    variant: "secondary"
                    buttonRadius: win.style.radiusPill
                    labelPixelSize: win.style.fontButton
                    labelOpacity: 1.0
                    hoverFill: win.style.controlHover
                    text: "Cancel"
                    onClicked: kbModal.dismissPopups()
                }

                PondButton {
                    x: 204
                    y: 219
                    width: 171
                    style: win.style
                    variant: "primary"
                    text: "Reassign"
                    onClicked: kbModal.commitPendingBind(true)
                }
            }

            // Reset Confirmation Card
            Rectangle {
                anchors.centerIn: parent
                z: 11
                visible: kbModal.resetting
                width: 344
                height: 190
                radius: win.style.panelRadius
                color: Qt.tint(win.style.modalSurface, Qt.rgba(0, 0, 0, 0.25))
                border.width: 1
                border.color: win.style.subtleBorder
                antialiasing: true

                MouseArea { anchors.fill: parent; onClicked: {} }

                Text {
                    x: 25
                    y: 24
                    width: 240
                    wrapMode: Text.WordWrap
                    lineHeight: 28
                    lineHeightMode: Text.FixedHeight
                    color: win.style.text
                    font.family: win.style.titleFontFamily
                    font.pixelSize: win.style.fontSectionTitle
                    text: "Reset all keybinds to their defaults?"
                }

                PondButton {
                    x: 25
                    y: 117
                    width: 143
                    height: win.style.buttonPrimaryHeight
                    style: win.style
                    variant: "secondary"
                    buttonRadius: win.style.radiusPill
                    labelPixelSize: win.style.fontButton
                    labelOpacity: 1.0
                    hoverFill: win.style.controlHover
                    text: "Cancel"
                    onClicked: kbModal.dismissPopups()
                }

                PondButton {
                    x: 176
                    y: 117
                    width: 143
                    style: win.style
                    variant: "primary"
                    text: "Yes, reset"
                    onClicked: {
                        if (win.keybindResetCallback)
                            win.keybindResetCallback()
                        kbModal.dismissPopups()
                    }
                }
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 15
                accessibleLabel: "Back to system settings"
                onClicked: win.activePage = "system"
            }
        }
    }


    // Modal 5b: Minimap Pinned Apps Modal (toggle ON/OFF + live preview + Launchpad app picker)
    Component {
        id: pinnedAppsModalComp

        Item {
            id: paModal

            readonly property bool pinnedEnabled: win.barController && ("pinnedAppsEnabled" in win.barController)
                ? !!win.barController.pinnedAppsEnabled
                : true
            readonly property var rawPinnedApps: win.barController && ("pinnedApps" in win.barController)
                ? (win.barController.pinnedApps || [])
                : []
            property var initialPinnedIds: ({})
            property int previewScrollStart: 0
            property string searchQuery: ""

            Component.onCompleted: {
                const map = ({})
                const cur = rawPinnedApps || []
                for (let i = 0; i < cur.length; i++) {
                    if (cur[i] && cur[i].id)
                        map[cur[i].id] = i + 1
                }
                initialPinnedIds = map
            }

            readonly property var previewItems: {
                const cur = rawPinnedApps || []
                const lib = settingsAppLibrary.apps || []
                const rev = settingsAppLibrary.iconRevision
                const out = []
                for (let i = 0; i < cur.length; i++) {
                    const p = cur[i]
                    if (!p || !p.id) continue
                    const pLow = String(p.id).toLowerCase()
                    let match = null
                    for (let j = 0; j < lib.length; j++) {
                        if (lib[j] && (lib[j].id === p.id || (lib[j].id && lib[j].id.toLowerCase() === pLow))) {
                            match = lib[j]
                            break
                        }
                    }
                    out.push({
                        id: match ? match.id : p.id,
                        name: (match && match.name) ? match.name : (p.name || p.id),
                        icon: (match && match.icon) ? match.icon.replace(/\/\d+$/, "/" + rev) : ""
                    })
                }
                return out
            }

            readonly property var orderedApps: {
                const all = settingsAppLibrary.apps || []
                const snap = initialPinnedIds || ({})
                const pinnedFirst = []
                const rest = []
                for (let i = 0; i < all.length; i++) {
                    const a = all[i]
                    if (!a || !a.id) continue
                    if (snap[a.id])
                        pinnedFirst.push({ app: a, order: snap[a.id] })
                    else
                        rest.push(a)
                }
                pinnedFirst.sort((a, b) => a.order - b.order)
                const merged = []
                for (let i = 0; i < pinnedFirst.length; i++)
                    merged.push(pinnedFirst[i].app)
                for (let i = 0; i < rest.length; i++)
                    merged.push(rest[i])
                return merged
            }

            readonly property var filteredApps: {
                const q = searchQuery.trim().toLowerCase()
                if (q.length === 0)
                    return orderedApps
                return orderedApps.filter(a => (a.name || "").toLowerCase().indexOf(q) >= 0)
            }

            onPreviewItemsChanged: {
                const maxStart = Math.max(0, previewItems.length + 1 - 3)
                if (previewScrollStart > maxStart)
                    previewScrollStart = maxStart
            }

            implicitWidth: win.style.modalWidth
            implicitHeight: Math.min(760, Math.max(480, win.height - 70))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "Pinned apps"

                PondToggle {
                    style: win.style
                    checked: paModal.pinnedEnabled
                    onToggled: nextState => {
                        if (win.barController && "setPinnedAppsEnabled" in win.barController)
                            win.barController.setPinnedAppsEnabled(nextState)
                    }
                }
            }

            Text {
                x: win.style.modalContentPadding
                y: 68
                width: paModal.width - win.style.modalContentPadding * 2
                text: "Pin apps to the minimap for quick access"
                color: win.style.text
                opacity: 0.62
                font.family: win.style.bodyFontFamily
                font.pixelSize: win.style.fontBody
            }

            // Live miniature minimap preview box
            Rectangle {
                id: previewFrame

                x: win.style.modalContentPadding
                y: 98
                width: paModal.width - win.style.modalContentPadding * 2
                height: 242
                radius: win.style.radiusLg + 6
                color: win.style.translucent ? Qt.rgba(0, 0, 0, 0.24) : win.style.inlineFill
                border.width: 1
                border.color: win.style.outline
                clip: true

                readonly property int previewMaxScroll: Math.max(0, paModal.previewItems.length + 1 - 3)
                readonly property int currentScroll: Math.min(previewMaxScroll, paModal.previewScrollStart)

                WheelHandler {
                    enabled: previewFrame.previewMaxScroll > 0
                    acceptedDevices: PointerDevice.AllDevices
                    onWheel: event => {
                        event.accepted = true
                        const dy = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y
                        const dx = event.angleDelta.x !== 0 ? event.angleDelta.x : event.pixelDelta.x
                        const delta = dx !== 0 ? dx : dy
                        if (delta < 0)
                            paModal.previewScrollStart = Math.min(previewFrame.previewMaxScroll, previewFrame.currentScroll + 1)
                        else if (delta > 0)
                            paModal.previewScrollStart = Math.max(0, previewFrame.currentScroll - 1)
                    }
                }

                // Enlarged miniature Minimap card cropped at top edge
                Rectangle {
                    id: miniCard

                    width: 206
                    height: 254
                    x: (parent.width - width) / 2
                    y: -36
                    radius: 22
                    color: win.style.translucent ? Qt.rgba(1, 1, 1, 0.025) : win.style.sidebarBackground
                    border.width: 1
                    border.color: win.style.sidebarBorder
                    antialiasing: true

                    // Workspace Row 1 dots (near top clip edge)
                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            x: 16 + index * 59 + 25.5
                            y: 52
                            width: 5
                            height: 5
                            radius: 2.5
                            color: win.style.workspacePlaceholder
                        }
                    }

                    // Workspace Row 2 dots
                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            x: 16 + index * 59 + 25.5
                            y: 122
                            width: 5
                            height: 5
                            radius: 2.5
                            color: win.style.workspacePlaceholder
                        }
                    }

                    // Divider between workspaces & pinned row
                    Rectangle {
                        x: 16
                        y: 169
                        width: 174
                        height: 1
                        color: win.style.sidebarDivider
                        opacity: paModal.pinnedEnabled ? 1.0 : 0.3
                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }

                    // Pinned apps preview viewport (3 columns, 56px circles, 3px gap)
                    Item {
                        x: 16
                        y: 184
                        width: 174
                        height: 56
                        clip: true
                        opacity: paModal.pinnedEnabled ? 1.0 : 0.25

                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Item {
                            x: -previewFrame.currentScroll * 59
                            width: Math.max(174, (paModal.previewItems.length + 1) * 59 - 3)
                            height: 56

                            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                            Repeater {
                                model: paModal.previewItems

                                delegate: Item {
                                    id: pvApp

                                    required property var modelData
                                    required property int index

                                    x: index * 59
                                    width: 56
                                    height: 56

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 28
                                        antialiasing: true
                                        color: pvMouse.containsMouse ? win.style.workspaceHover : "transparent"
                                        border.width: (pvApp.index === 0 || pvMouse.containsMouse) ? 1.4 : 1
                                        border.color: (pvApp.index === 0 || pvMouse.containsMouse)
                                            ? Qt.alpha(win.style.text, 0.78)
                                            : win.style.workspaceOutline
                                    }

                                    Image {
                                        anchors.centerIn: parent
                                        width: 24
                                        height: 24
                                        source: pvApp.modelData.icon || ""
                                        sourceSize: Qt.size(48, 48)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                    }

                                    ToolTip.visible: pvMouse.containsMouse
                                    ToolTip.delay: 400
                                    ToolTip.text: `Unpin ${pvApp.modelData.name}`

                                    MouseArea {
                                        id: pvMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (win.barController && "unpinPinnedApp" in win.barController)
                                                win.barController.unpinPinnedApp(pvApp.modelData.id)
                                        }
                                    }
                                }
                            }

                            // Trailing dashed pin slot
                            Item {
                                x: paModal.previewItems.length * 59
                                width: 56
                                height: 56

                                Shape {
                                    anchors.fill: parent
                                    preferredRendererType: Shape.CurveRenderer

                                    ShapePath {
                                        strokeWidth: 1.3
                                        strokeColor: Qt.alpha(win.style.text, 0.34)
                                        strokeStyle: ShapePath.DashLine
                                        dashPattern: [3, 3]
                                        fillColor: "transparent"

                                        PathAngleArc {
                                            centerX: 28
                                            centerY: 28
                                            radiusX: 27
                                            radiusY: 27
                                            startAngle: 0
                                            sweepAngle: 360
                                        }
                                    }
                                }

                                Image {
                                    id: pvPinGlyph
                                    anchors.centerIn: parent
                                    width: 22
                                    height: 22
                                    source: Qt.resolvedUrl("../Shared/assets/navigation/pin.svg")
                                    sourceSize: Qt.size(44, 44)
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: pvPinGlyph
                                    source: pvPinGlyph
                                    colorization: 1.0
                                    colorizationColor: win.style.text
                                    opacity: 0.62
                                }
                            }
                        }
                    }
                }
            }

            // Search installed apps between preview & list
            PondField {
                id: paSearchField
                x: win.style.modalContentPadding
                y: 354
                width: paModal.width - win.style.modalContentPadding * 2
                style: win.style
                showSearchIcon: true
                clearable: true
                placeholderText: "Search apps..."
                onTextChanged: paModal.searchQuery = text
                onCleared: paSearchField.focusEditor()
            }

            // Installed apps picker list
            ListView {
                id: paList
                x: win.style.modalContentPadding
                y: 410
                width: paModal.width - win.style.modalContentPadding * 2
                height: paModal.height - 430
                clip: true
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                model: paModal.filteredApps
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                delegate: PondListRow {
                    id: paRow
                    required property var modelData
                    readonly property bool isPinned: {
                        const cur = paModal.rawPinnedApps || []
                        for (let i = 0; i < cur.length; i++) {
                            if (cur[i] && cur[i].id === paRow.modelData.id)
                                return true
                        }
                        return false
                    }

                    width: paList.width
                    style: win.style
                    rowHeight: 46
                    rowRadius: win.style.radiusMd + 4
                    selected: isPinned
                    restFill: "transparent"
                    hoverFill: win.style.drawerRowHover
                    selectedFill: win.style.drawerFill
                    onClicked: {
                        if (win.barController && "togglePinnedApp" in win.barController)
                            win.barController.togglePinnedApp(paRow.modelData)
                    }

                    Image {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        source: paRow.modelData.icon
                            ? paRow.modelData.icon.replace(/\/\d+$/, "/" + settingsAppLibrary.iconRevision)
                            : ""
                        sourceSize: Qt.size(44, 44)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        smooth: true
                    }

                    Text {
                        x: 46
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(40, parent.width - 88)
                        elide: Text.ElideRight
                        text: paRow.modelData.name || ""
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontSubhead
                    }

                    Image {
                        id: paPinIcon
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18
                        source: Qt.resolvedUrl("../Shared/assets/navigation/pin.svg")
                        sourceSize: Qt.size(36, 36)
                        visible: false
                    }

                    MultiEffect {
                        anchors.fill: paPinIcon
                        source: paPinIcon
                        colorization: 1.0
                        colorizationColor: win.style.text
                        opacity: paRow.isPinned ? 1.0 : (paRow.hovered ? 0.35 : 0)
                        visible: opacity > 0.001

                        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }
                }
            }

            PondScrollBar {
                style: win.style
                flickable: paList
                verticalInset: 30
            }

            Text {
                anchors.centerIn: paList
                visible: paModal.filteredApps.length === 0
                text: settingsAppLibrary.loading
                    ? "Loading installed apps..."
                    : (paModal.orderedApps.length === 0 ? "No installed apps found." : "No matching apps.")
                color: win.style.text
                opacity: 0.55
                font.family: win.style.bodyFontFamily
                font.pixelSize: win.style.fontBody
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 15
                accessibleLabel: "Back to system settings"
                onClicked: win.activePage = "system"
            }
        }
    }


    // Modal 5b-2: Quick Launch Modal (title, description, toggle switch & live preview)
    Component {
        id: quickLaunchModalComp

        Item {
            id: qlModal

            readonly property bool qlEnabled: win.barController && ("quickLaunchEnabled" in win.barController)
                ? !!win.barController.quickLaunchEnabled
                : true
            readonly property var rawTopApps: win.barController && ("quickLaunchTopApps" in win.barController)
                ? (win.barController.quickLaunchTopApps || [])
                : []
            readonly property var usageMap: win.barController && ("quickLaunchUsage" in win.barController)
                ? (win.barController.quickLaunchUsage || ({}))
                : ({})
            readonly property var miniPinned: win.barController && ("pinnedApps" in win.barController)
                ? (win.barController.pinnedApps || [])
                : []
            readonly property var scopesList: win.barController && ("quickLaunchScopes" in win.barController)
                ? (win.barController.quickLaunchScopes || [])
                : []
            readonly property string qlScriptPath: FileStore.resolve("widgets/Controls/winget_ql.ps1") || ""
            readonly property string shortcutText: {
                const raw = (win.keybinds && ("quicklaunch" in win.keybinds)) ? (win.keybinds.quicklaunch || "") : "alt+space"
                if (!raw)
                    return "Unassigned"
                return raw.split("+").map(p => p.trim()).filter(p => p.length > 0)
                    .map(p => p.charAt(0).toUpperCase() + p.slice(1)).join(" + ")
            }

            // Resolves the 3 Top Search preview cards (usage-ranked commands & apps -> Install apps -> Uninstall apps -> Minimap pinned -> installed apps)
            readonly property var previewTopThree: {
                const lib = settingsAppLibrary.apps || []
                const rev = settingsAppLibrary.iconRevision
                const out = []
                const seen = ({})

                function findMatch(idOrName) {
                    if (!idOrName) return null
                    const low = String(idOrName).toLowerCase()
                    for (let i = 0; i < lib.length; i++) {
                        const a = lib[i]
                        if (a && ((a.id && a.id.toLowerCase() === low) || (a.name && a.name.toLowerCase() === low)))
                            return a
                    }
                    return null
                }

                function pushCommand(cmdId) {
                    if (out.length >= 3 || seen[cmdId]) return
                    seen[cmdId] = true
                    if (cmdId === "cmd:install") {
                        out.push({
                            id: "cmd:install",
                            name: "Install apps",
                            icon: Qt.resolvedUrl("../Shared/assets/quicklaunch/install.svg").toString(),
                            isSvgIcon: true
                        })
                    } else if (cmdId === "cmd:uninstall") {
                        out.push({
                            id: "cmd:uninstall",
                            name: "Uninstall apps",
                            icon: Qt.resolvedUrl("../Shared/assets/quicklaunch/uninstall.svg").toString(),
                            isSvgIcon: true
                        })
                    }
                }

                function pushSlot(id, name, iconUrl) {
                    if (out.length >= 3 || !id) return
                    const k = String(id).toLowerCase()
                    if (seen[k]) return
                    seen[k] = true
                    out.push({
                        id: String(id),
                        name: String(name || id),
                        icon: iconUrl ? String(iconUrl).replace(/\/\d+$/, "/" + rev) : "",
                        isSvgIcon: false
                    })
                }

                const uList = []
                for (const k in usageMap) {
                    if (usageMap[k] && typeof usageMap[k] === "object" && Number(usageMap[k].count || 0) > 0)
                        uList.push(usageMap[k])
                }
                uList.sort((a, b) => (Number(b.count || 0) - Number(a.count || 0)) || (Number(b.lastUsed || 0) - Number(a.lastUsed || 0)))
                for (let i = 0; i < uList.length && out.length < 3; i++) {
                    const uid = String(uList[i].id || "").toLowerCase()
                    if (uid === "cmd:install" || uid === "cmd:uninstall") {
                        pushCommand(uid)
                    } else {
                        const m = findMatch(uList[i].id) || findMatch(uList[i].name)
                        if (m) pushSlot(m.id, m.name, m.icon)
                    }
                }

                pushCommand("cmd:install")
                pushCommand("cmd:uninstall")

                for (let i = 0; i < miniPinned.length && out.length < 3; i++) {
                    const m = findMatch(miniPinned[i].id) || findMatch(miniPinned[i].name)
                    if (m) pushSlot(m.id, m.name, m.icon)
                }

                for (let i = 0; i < lib.length && out.length < 3; i++) {
                    if (lib[i] && lib[i].id)
                        pushSlot(lib[i].id, lib[i].name, lib[i].icon)
                }

                return out
            }

            implicitWidth: win.style.modalWidth
            implicitHeight: Math.min(680, Math.max(480, win.height - 70))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            Process {
                id: qlScopeBrowseProc
                format: "json"
                onFinished: {
                    const res = qlScopeBrowseProc.data
                    if (res && res.folder && String(res.folder).trim() !== "") {
                        if (win.barController && "addQuickLaunchScope" in win.barController)
                            win.barController.addQuickLaunchScope(String(res.folder).trim())
                    }
                }
            }

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "Quick launch"

                PondToggle {
                    style: win.style
                    checked: qlModal.qlEnabled
                    onToggled: nextState => {
                        if (win.barController && "setQuickLaunchEnabled" in win.barController)
                            win.barController.setQuickLaunchEnabled(nextState)
                    }
                }
            }

            Text {
                x: win.style.modalContentPadding
                y: 68
                width: qlModal.width - win.style.modalContentPadding * 2
                elide: Text.ElideRight
                text: `Search and launch installed Windows apps (${qlModal.shortcutText})`
                color: win.style.text
                opacity: 0.62
                font.family: win.style.bodyFontFamily
                font.pixelSize: win.style.fontBody
            }

            // Live miniature Quick Launch preview box
            Rectangle {
                id: qlPreviewFrame

                x: win.style.modalContentPadding
                y: 98
                width: qlModal.width - win.style.modalContentPadding * 2
                height: 242
                radius: win.style.radiusLg + 6
                color: win.style.translucent ? Qt.rgba(0, 0, 0, 0.24) : win.style.inlineFill
                border.width: 1
                border.color: win.style.outline
                clip: true

                Rectangle {
                    anchors.centerIn: parent
                    width: 416
                    height: 174
                    radius: 16
                    color: win.style.translucent ? Qt.rgba(1, 1, 1, 0.04) : win.style.panelSurface
                    border.width: 1
                    border.color: win.style.sidebarBorder
                    opacity: qlModal.qlEnabled ? 1.0 : 0.26
                    antialiasing: true

                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Text {
                        x: 16
                        y: 12
                        text: "Start typing to search"
                        color: win.style.text
                        opacity: 0.36
                        font.family: win.style.titleFontFamily
                        font.pixelSize: 16
                    }

                    PondIcon {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        y: 14
                        style: win.style
                        size: 15
                        source: Qt.resolvedUrl("../Shared/assets/search.svg")
                        tintColor: win.style.text
                        forceTint: true
                        opacity: 0.42
                    }

                    Rectangle {
                        x: 14
                        y: 44
                        width: parent.width - 28
                        height: 1
                        color: win.style.outline
                    }

                    Row {
                        id: qlPreviewTopRow
                        x: 14
                        y: 55
                        width: parent.width - 28
                        height: 105
                        spacing: 10

                        readonly property real boxW: Math.floor((width - spacing * 2) / 3)

                        Repeater {
                            model: qlModal.previewTopThree

                            delegate: Rectangle {
                                id: pvTopBox
                                required property var modelData
                                required property int index

                                width: qlPreviewTopRow.boxW
                                height: qlPreviewTopRow.height
                                radius: 10
                                color: index === 0
                                    ? (win.style.isLight ? Qt.rgba(0, 0, 0, 0.085) : Qt.rgba(1, 1, 1, 0.11))
                                    : (win.style.isLight ? Qt.rgba(0, 0, 0, 0.035) : Qt.rgba(1, 1, 1, 0.045))
                                border.width: 1
                                border.color: win.style.isLight ? Qt.rgba(0, 0, 0, 0.07) : Qt.rgba(1, 1, 1, 0.07)
                                antialiasing: true

                                PondIcon {
                                    visible: !!pvTopBox.modelData.isSvgIcon
                                    x: 10
                                    y: 10
                                    style: win.style
                                    size: 16
                                    source: pvTopBox.modelData.isSvgIcon ? (pvTopBox.modelData.icon || "") : ""
                                    tintColor: win.style.text
                                    forceTint: true
                                    opacity: index === 0 ? 0.92 : 0.72
                                }

                                Image {
                                    visible: !pvTopBox.modelData.isSvgIcon
                                    x: 10
                                    y: 10
                                    width: 18
                                    height: 18
                                    source: !pvTopBox.modelData.isSvgIcon ? (pvTopBox.modelData.icon || "") : ""
                                    sourceSize: Qt.size(36, 36)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    smooth: true
                                }

                                Text {
                                    x: 10
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 9
                                    width: parent.width - 20
                                    elide: Text.ElideRight
                                    text: pvTopBox.modelData.name || ""
                                    color: win.style.text
                                    opacity: 0.88
                                    font.family: win.style.titleFontFamily
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }
            }

            // Search Scopes header + "+" add folder button (Pond design)
            Item {
                id: scopesHeader
                x: win.style.modalContentPadding
                y: 356
                width: qlModal.width - win.style.modalContentPadding * 2
                height: 44

                Column {
                    anchors.left: parent.left
                    anchors.right: addScopeBtn.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Search Scopes"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.DemiBold
                        font.pixelSize: win.style.fontSubhead
                    }

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: "Pick additional directories to be included when searching for Applications"
                        color: win.style.text
                        opacity: 0.56
                        font.family: win.style.bodyFontFamily
                        font.pixelSize: win.style.fontCaption
                    }
                }

                Rectangle {
                    id: addScopeBtn
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    radius: win.style.radiusMd
                    color: addScopeMouse.containsMouse ? win.style.controlHover : win.style.drawerFill
                    border.width: 1
                    border.color: addScopeMouse.containsMouse ? Qt.alpha(win.style.accent, 0.55) : win.style.outline
                    antialiasing: true

                    Behavior on color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }

                    PondIcon {
                        anchors.centerIn: parent
                        style: win.style
                        size: 14
                        source: Qt.resolvedUrl("../Shared/assets/navigation/plus.svg")
                        tintColor: win.style.text
                        forceTint: true
                        opacity: addScopeMouse.containsMouse ? 0.95 : 0.72
                    }

                    MouseArea {
                        id: addScopeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (qlScopeBrowseProc.running || qlModal.qlScriptPath === "")
                                return
                            qlScopeBrowseProc.command = [
                                "powershell.exe", "-NoProfile", "-ExecutionPolicy", "Bypass",
                                "-File", qlModal.qlScriptPath, "-Action", "browseFolder"
                            ]
                            qlScopeBrowseProc.run()
                        }
                    }

                    ToolTip.visible: addScopeMouse.containsMouse
                    ToolTip.delay: 400
                    ToolTip.text: "Add folder to search scopes"
                }
            }

            // Search Scopes directory list
            ListView {
                id: qlScopesList
                x: win.style.modalContentPadding
                y: 410
                width: qlModal.width - win.style.modalContentPadding * 2
                height: Math.max(80, qlModal.height - 434)
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                model: qlModal.scopesList
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                delegate: PondListRow {
                    id: scopeRow
                    required property string modelData

                    width: qlScopesList.width
                    style: win.style
                    rowHeight: 42
                    rowRadius: win.style.radiusMd + 2
                    bordered: true
                    clickable: false
                    restFill: (scopeRowHover.hovered || scopeDelMouse.containsMouse) ? win.style.drawerHover : win.style.drawerFill

                    HoverHandler { id: scopeRowHover }

                    PondIcon {
                        x: 13
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        size: 16
                        source: Qt.resolvedUrl("../Shared/assets/quicklaunch/folder.svg")
                        tintColor: win.style.text
                        forceTint: true
                        opacity: 0.74
                    }

                    Text {
                        x: 40
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(40, parent.width - (scopeDelBtn.visible ? 78 : 54))
                        elide: Text.ElideMiddle
                        text: scopeRow.modelData
                        color: win.style.text
                        opacity: 0.88
                        font.family: win.style.bodyFontFamily
                        font.pixelSize: win.style.fontBody
                    }

                    Rectangle {
                        id: scopeDelBtn
                        visible: scopeRowHover.hovered || scopeDelMouse.containsMouse
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        height: 24
                        radius: 12
                        color: scopeDelMouse.containsMouse ? Qt.alpha(win.style.errorText, 0.22) : win.style.drawerHover
                        antialiasing: true

                        Text {
                            anchors.centerIn: parent
                            text: "\u00D7"
                            color: scopeDelMouse.containsMouse ? win.style.errorText : win.style.text
                            font.pixelSize: 14
                        }

                        MouseArea {
                            id: scopeDelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (win.barController && "removeQuickLaunchScope" in win.barController)
                                    win.barController.removeQuickLaunchScope(scopeRow.modelData)
                            }
                        }

                        ToolTip.visible: scopeDelMouse.containsMouse
                        ToolTip.delay: 400
                        ToolTip.text: "Remove folder"
                    }
                }
            }

            PondScrollBar {
                style: win.style
                flickable: qlScopesList
                verticalInset: 30
            }

            Text {
                anchors.centerIn: qlScopesList
                visible: qlModal.scopesList.length === 0
                text: "No search scopes added. Click + to add a folder."
                color: win.style.text
                opacity: 0.48
                font.family: win.style.bodyFontFamily
                font.pixelSize: win.style.fontBody
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 15
                accessibleLabel: "Back to system settings"
                onClicked: win.activePage = "system"
            }
        }
    }

    // Modal 5b-3: Key Overlay Settings (toggle ON/OFF, live interactive preview, size, shape, mode, duration, offset & style)
    Component {
        id: keyOverlayModalComp

        Item {
            id: koModal

            readonly property bool koEnabled: win.barController && ("keyOverlayEnabled" in win.barController)
                ? !!win.barController.keyOverlayEnabled : false
            readonly property string koSize: win.barController && ("keyOverlaySize" in win.barController)
                ? win.barController.keyOverlaySize : "medium"
            readonly property string koShape: win.barController && ("keyOverlayShape" in win.barController)
                ? win.barController.keyOverlayShape : "rounded"
            readonly property string koMode: win.barController && ("keyOverlayMode" in win.barController)
                ? win.barController.keyOverlayMode : "all"
            readonly property int koDuration: win.barController && ("keyOverlayDuration" in win.barController)
                ? win.barController.keyOverlayDuration : 2000
            readonly property int koBottomOffset: win.barController && ("keyOverlayBottomOffset" in win.barController)
                ? win.barController.keyOverlayBottomOffset : 44
            readonly property bool koAccentMods: win.barController && ("keyOverlayAccentModifiers" in win.barController)
                ? !!win.barController.keyOverlayAccentModifiers : true
            readonly property bool koShowRepeat: win.barController && ("keyOverlayShowRepeat" in win.barController)
                ? !!win.barController.keyOverlayShowRepeat : true
            readonly property bool koHighContrast: win.barController && ("keyOverlayHighContrast" in win.barController)
                ? !!win.barController.keyOverlayHighContrast : true
            readonly property bool koShowMouse: win.barController && ("keyOverlayShowMouse" in win.barController)
                ? !!win.barController.keyOverlayShowMouse : true

            readonly property string shortcutText: {
                const raw = (win.keybinds && ("keyoverlay" in win.keybinds)) ? (win.keybinds.keyoverlay || "") : ""
                return raw !== "" ? ` \u00B7 ${win.formatHotkey(raw)}` : ""
            }

            property int previewIdx: 0
            property int previewPulse: 0
            readonly property var previewSamples: [
                {
                    keys: [
                        { label: "Ctrl", isModifier: true },
                        { label: "Shift", isModifier: true },
                        { label: "P", isModifier: false }
                    ],
                    isCombo: true,
                    repeat: 1
                },
                {
                    keys: [
                        { label: "Ctrl", isModifier: true },
                        { label: "Left", isModifier: false, mouseId: "lmb" }
                    ],
                    isCombo: true,
                    repeat: 1
                },
                {
                    keys: [
                        { label: "Scroll \u2191", isModifier: false, mouseId: "scroll_up" }
                    ],
                    isCombo: false,
                    repeat: 4
                },
                {
                    keys: [
                        { label: "Mouse 4", isModifier: false, mouseId: "xb1" }
                    ],
                    isCombo: false,
                    repeat: 1
                },
                {
                    keys: [
                        { label: "Mouse 5", isModifier: false, mouseId: "xb2" }
                    ],
                    isCombo: false,
                    repeat: 1
                },
                {
                    keys: [
                        { label: "Middle", isModifier: false, mouseId: "mmb" }
                    ],
                    isCombo: false,
                    repeat: 1
                },
                {
                    keys: [
                        { label: "Right", isModifier: false, mouseId: "rmb" }
                    ],
                    isCombo: false,
                    repeat: 1
                },
                {
                    keys: [
                        { label: "Win", isModifier: true },
                        { label: "Shift", isModifier: true },
                        { label: "S", isModifier: false }
                    ],
                    isCombo: true,
                    repeat: 1
                },
                {
                    keys: [
                        { label: "Ctrl", isModifier: true },
                        { label: "Z", isModifier: false }
                    ],
                    isCombo: true,
                    repeat: 3
                }
            ]
            readonly property var currentSample: previewSamples[previewIdx % previewSamples.length]

            function patchOverlay(obj: var) {
                if (win.barController && "updateKeyOverlay" in win.barController)
                    win.barController.updateKeyOverlay(obj)
            }

            implicitWidth: win.style.modalWidth
            implicitHeight: Math.min(694, Math.max(480, win.height - 70))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "Key overlay"

                PondToggle {
                    style: win.style
                    checked: koModal.koEnabled
                    onToggled: nextState => koModal.patchOverlay({ enabled: nextState })
                }
            }

            Text {
                x: win.style.modalContentPadding
                y: 68
                width: koModal.width - win.style.modalContentPadding * 2
                elide: Text.ElideRight
                text: `Show pressed keys, shortcuts & mouse inputs at bottom-center${koModal.shortcutText}`
                color: win.style.text
                opacity: 0.62
                font.family: win.style.bodyFontFamily
                font.pixelSize: win.style.fontBody
            }

            // Live miniature desktop preview box (bottom-center placement)
            Rectangle {
                id: koPreviewFrame

                x: win.style.modalContentPadding
                y: 98
                width: koModal.width - win.style.modalContentPadding * 2
                height: 148
                radius: win.style.radiusLg + 6
                border.width: 1
                border.color: win.style.outline
                clip: true
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop {
                        position: 0.0
                        color: win.style.isLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(0, 0, 0, 0.34)
                    }
                    GradientStop {
                        position: 1.0
                        color: win.style.isLight ? Qt.rgba(0, 0, 0, 0.11) : Qt.rgba(0, 0, 0, 0.52)
                    }
                }

                // Subtle mock desktop window hints to verify contrast over content
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 16
                    spacing: 10
                    opacity: 0.35

                    Rectangle {
                        width: 112
                        height: 44
                        radius: 8
                        color: win.style.isLight ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: win.style.outline
                    }
                    Rectangle {
                        width: 168
                        height: 44
                        radius: 8
                        color: win.style.isLight ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: win.style.outline
                    }
                    Rectangle {
                        width: 96
                        height: 44
                        radius: 8
                        color: win.style.isLight ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: win.style.outline
                    }
                }

                // Top-right cycle sample hint
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    y: 10
                    text: "Click to cycle sample"
                    color: win.style.text
                    opacity: koPreviewHover.hovered ? 0.72 : 0.38
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: win.style.fontMicro
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }

                // Live Pond KeyOverlayView anchored at bottom-center with scaled bottom offset
                KeyOverlayView {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: koModal.koBottomOffset <= 24 ? 12 : (koModal.koBottomOffset >= 68 ? 34 : 22)

                    style: win.style
                    keys: koModal.currentSample.keys
                    isCombo: koModal.currentSample.isCombo
                    repeatCount: koModal.currentSample.repeat
                    overlaySize: koModal.koSize
                    overlayShape: koModal.koShape
                    accentModifiers: koModal.koAccentMods
                    showRepeatCount: koModal.koShowRepeat
                    highContrast: koModal.koHighContrast
                    pulseSeq: koModal.previewPulse
                    opacity: koModal.koEnabled ? 1.0 : 0.38

                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    Behavior on anchors.bottomMargin { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                HoverHandler {
                    id: koPreviewHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: {
                        koModal.previewIdx = (koModal.previewIdx + 1) % koModal.previewSamples.length
                        koModal.previewPulse += 1
                    }
                }
            }

            // Scrollable Key Overlay Settings Rows
            Flickable {
                id: koFlick
                x: win.style.modalContentPadding
                y: 260
                width: koModal.width - win.style.modalContentPadding * 2
                height: koModal.implicitHeight - 260 - win.style.modalContentPadding
                contentWidth: width
                contentHeight: koCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: koCol
                    width: koFlick.width
                    spacing: win.style.spaceSm

                    // Size (Small / Medium / Large)
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Size"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondSegmentedControl {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.spaceMd
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            segmentWidth: 66
                            model: [
                                { label: "Small", val: "small" },
                                { label: "Medium", val: "medium" },
                                { label: "Large", val: "large" }
                            ]
                            currentIndex: koModal.koSize === "small" ? 0 : (koModal.koSize === "large" ? 2 : 1)
                            onSelected: (index, item) => koModal.patchOverlay({ size: item.val })
                        }
                    }

                    // Shape (Rounded / Pill / Keycap / Sharp)
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Shape"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondSegmentedControl {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.spaceMd
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            segmentWidth: 64
                            model: [
                                { label: "Rounded", val: "rounded" },
                                { label: "Pill", val: "pill" },
                                { label: "Keycap", val: "keycap" },
                                { label: "Sharp", val: "sharp" }
                            ]
                            currentIndex: {
                                if (koModal.koShape === "pill") return 1
                                if (koModal.koShape === "keycap") return 2
                                if (koModal.koShape === "sharp") return 3
                                return 0
                            }
                            onSelected: (index, item) => koModal.patchOverlay({ shape: item.val })
                        }
                    }

                    // Filter Mode (All Keys / Shortcuts)
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Capture Mode"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondSegmentedControl {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.spaceMd
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            segmentWidth: 82
                            model: [
                                { label: "All Keys", val: "all" },
                                { label: "Shortcuts", val: "shortcuts" }
                            ]
                            currentIndex: koModal.koMode === "shortcuts" ? 1 : 0
                            onSelected: (index, item) => koModal.patchOverlay({ mode: item.val })
                        }
                    }

                    // Display Duration (1.2s / 2s / 3.5s)
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Fade Delay"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondSegmentedControl {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.spaceMd
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            segmentWidth: 56
                            model: [
                                { label: "1.2s", val: 1200 },
                                { label: "2.0s", val: 2000 },
                                { label: "3.5s", val: 3500 }
                            ]
                            currentIndex: koModal.koDuration <= 1400 ? 0 : (koModal.koDuration >= 3000 ? 2 : 1)
                            onSelected: (index, item) => koModal.patchOverlay({ duration: item.val })
                        }
                    }

                    // Bottom Margin / Offset (Low / Normal / High)
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Bottom Margin"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondSegmentedControl {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.spaceMd
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            segmentWidth: 66
                            model: [
                                { label: "Low", val: 20 },
                                { label: "Normal", val: 44 },
                                { label: "High", val: 76 }
                            ]
                            currentIndex: koModal.koBottomOffset <= 24 ? 0 : (koModal.koBottomOffset >= 68 ? 2 : 1)
                            onSelected: (index, item) => koModal.patchOverlay({ bottomOffset: item.val })
                        }
                    }

                    // Accent Modifiers toggle
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Accent Modifiers"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondToggle {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            checked: koModal.koAccentMods
                            onToggled: nextState => koModal.patchOverlay({ accentModifiers: nextState })
                        }
                    }

                    // Show Repeat Counter toggle
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Repeat Counter"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondToggle {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            checked: koModal.koShowRepeat
                            onToggled: nextState => koModal.patchOverlay({ showRepeat: nextState })
                        }
                    }

                    // Mouse Clicks & Scroll toggle
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Mouse Inputs"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondToggle {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            checked: koModal.koShowMouse
                            onToggled: nextState => koModal.patchOverlay({ showMouse: nextState })
                        }
                    }

                    // High Contrast backdrop toggle
                    PondListRow {
                        width: koCol.width
                        style: win.style
                        rowHeight: win.style.modalRowHeight
                        bordered: true
                        clickable: false
                        restFill: win.style.drawerFill
                        borderColor: win.style.outline

                        Text {
                            x: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            text: "High Contrast"
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        PondToggle {
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            checked: koModal.koHighContrast
                            onToggled: nextState => koModal.patchOverlay({ highContrast: nextState })
                        }
                    }
                }
            }

            PondScrollBar {
                style: win.style
                flickable: koFlick
                verticalInset: 24
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 15
                accessibleLabel: "Back to system settings"
                onClicked: win.activePage = "system"
            }
        }
    }

    // Modal 5c: Customize Sidebar Component Picker (Clocks & Utility templates, click to edit or drag directly to sidebar)
    Component {
        id: customizeModalComp

        Item {
            id: custModal

            readonly property var essentialTemplates: customCatalog.getTemplatesByCategory("essentials")
            readonly property var clockTemplates: customCatalog.getTemplatesByCategory("clocks")
            readonly property var mediaTemplates: customCatalog.getTemplatesByCategory("media")
            readonly property var focusTemplates: customCatalog.getTemplatesByCategory("focus")
            readonly property var weatherTemplates: customCatalog.getTemplatesByCategory("weather")
            readonly property var utilityTemplates: customCatalog.getTemplatesByCategory("utility")

            function placedInstanceForType(type: string): var {
                const list = (win.barController && "customComponents" in win.barController)
                    ? (win.barController.customComponents || [])
                    : []
                for (let i = 0; i < list.length; i++) {
                    if (list[i] && list[i].type === type)
                        return list[i]
                }
                return null
            }

            implicitWidth: 604
            implicitHeight: Math.min(680, Math.max(460, win.height - 70))
            scale: Math.min(1, (win.width - win.barStripWidth - 60) / implicitWidth)

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "Customize sidebar"
            }

            Text {
                x: win.style.modalContentPadding
                y: 66
                width: custModal.width - win.style.modalContentPadding * 2
                text: "Click a component to customize it, or drag it directly to sidebar"
                color: win.style.text
                opacity: 0.62
                font.family: win.style.bodyFontFamily
                font.pixelSize: win.style.fontBody
            }

            component CustomizeTile: Column {
                id: tile
                required property var modelData
                property bool showOptionCount: true

                readonly property bool isNative: modelData.type.indexOf("widget:") === 0
                readonly property bool trackPlaced: modelData.category === "essentials" || isNative
                readonly property var placedInst: trackPlaced ? custModal.placedInstanceForType(modelData.type) : null
                readonly property var activeCfg: (placedInst && placedInst.config) ? placedInst.config : modelData.defaultConfig

                width: 156
                spacing: 7

                Rectangle {
                    width: 156
                    height: Math.max(24, tile.modelData.expandedHeight)
                    radius: Math.min(16, height * 0.34)
                    color: tileMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.28)
                    border.width: 1
                    border.color: tileMouse.containsMouse ? Qt.alpha(win.style.accent, 0.55) : win.style.outline
                    antialiasing: true
                    opacity: (win.dragCardActive && win.dragCardType === tile.modelData.type) ? 0.25 : 1.0

                    Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    LivePreviewView {
                        anchors.fill: parent
                        style: win.style
                        telemetry: settingsCustomTelemetry
                        componentType: tile.modelData.type
                        config: tile.activeCfg
                        previewMode: true
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        property real pressX: 0
                        property real pressY: 0
                        property bool isDragging: false

                        onPressed: mouse => {
                            pressX = mouse.x
                            pressY = mouse.y
                            isDragging = false
                        }
                        onPositionChanged: mouse => {
                            if (!(pressedButtons & Qt.LeftButton))
                                return
                            const dx = mouse.x - pressX
                            const dy = mouse.y - pressY
                            const pt = tileMouse.mapToItem(win.contentItem, mouse.x, mouse.y)
                            if (!isDragging && (dx * dx + dy * dy) >= 64) {
                                isDragging = true
                                const moveId = tile.placedInst ? tile.placedInst.id : ""
                                win.startCustomDrag(tile.modelData.type, tile.activeCfg, pt.x, pt.y, moveId)
                            } else if (isDragging) {
                                win.moveCustomDrag(pt.x, pt.y)
                            }
                        }
                        onReleased: {
                            if (isDragging) {
                                isDragging = false
                                win.finishCustomDrag()
                            } else {
                                const existingId = tile.placedInst ? tile.placedInst.id : ""
                                win.openCustomEditor(tile.modelData.type, existingId, tile.activeCfg)
                            }
                        }
                        onCanceled: {
                            if (isDragging) {
                                isDragging = false
                                win.cancelCustomDrag()
                            }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: (tile.showOptionCount && tile.modelData.optionsCount > 0)
                        ? `${tile.modelData.name} \u00B7 ${tile.modelData.optionsCount} options`
                        : tile.modelData.name
                    color: win.style.text
                    opacity: tileMouse.containsMouse ? 0.85 : 0.48
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: 11
                }
            }

            Flickable {
                id: custFlick
                x: win.style.modalContentPadding
                y: 98
                width: custModal.width - win.style.modalContentPadding * 2
                height: custModal.height - 118
                contentWidth: width
                contentHeight: custContentCol.implicitHeight + 16
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                Column {
                    id: custContentCol
                    width: custFlick.width
                    spacing: 24

                    Repeater {
                        model: [
                            { title: "Essentials", templates: custModal.essentialTemplates, showOpt: false },
                            { title: "Clocks",     templates: custModal.clockTemplates,     showOpt: true  },
                            { title: "Media",      templates: custModal.mediaTemplates,     showOpt: true  },
                            { title: "Focus",      templates: custModal.focusTemplates,     showOpt: true  },
                            { title: "Weather",    templates: custModal.weatherTemplates,   showOpt: true  },
                            { title: "Utility",    templates: custModal.utilityTemplates,   showOpt: false }
                        ]

                        delegate: Column {
                            id: secCol
                            required property var modelData
                            width: custContentCol.width
                            spacing: 12
                            visible: secCol.modelData.templates.length > 0

                            Text {
                                text: secCol.modelData.title
                                color: win.style.text
                                font.family: win.style.titleFontFamily
                                font.pixelSize: 20
                            }

                            Grid {
                                columns: 3
                                columnSpacing: 36
                                rowSpacing: 18

                                Repeater {
                                    model: secCol.modelData.templates
                                    delegate: CustomizeTile {
                                        showOptionCount: secCol.modelData.showOpt
                                    }
                                }
                            }
                        }
                    }
                }
            }

            PondScrollBar {
                style: win.style
                flickable: custFlick
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 15
                accessibleLabel: "Close customize sidebar"
                onClicked: win.activePage = ""
            }
        }
    }

    // Modal 5d: Component Editor (Exact PondOS 50/50 dotted canvas + live auto-saving options, drag-only placement)
    Component {
        id: customizeEditModalComp

        Item {
            id: edModal

            readonly property var tpl: customCatalog.getTemplate(win.editingCustomType)
            readonly property var cfg: win.editingCustomConfig || ({})
            readonly property bool isClock: tpl && tpl.category === "clocks"
            readonly property bool isSquareCard: tpl ? tpl.expandedHeight >= 140 : false
            readonly property bool isEssential: customCatalog.isEssentialWidget(win.editingCustomType)
            readonly property bool isNativeWidget: customCatalog.isNativeWidget(win.editingCustomType)
            readonly property bool isEditingExisting: win.editingInstanceId !== ""

            implicitWidth: 644
            implicitHeight: Math.min(432, Math.max(380, win.height - 120))
            scale: Math.min(1, (win.width - win.barStripWidth - 60) / implicitWidth)

            PondShadow {
                anchors.fill: parent
                cornerRadius: 22
                shadows: win.style.frontShadows
            }

            Rectangle {
                id: edCardSurface
                anchors.fill: parent
                radius: 22
                color: "#1B1B1C"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)
                antialiasing: true
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            // Left pane (exact 50% split): clean dotted canvas with centered draggable component card
            Item {
                id: edLeftPane
                x: 0
                y: 0
                width: Math.round(parent.width * 0.50)
                height: parent.height

                // Dotted grid canvas filling the left half cleanly inside the rounded corners
                Canvas {
                    anchors.fill: parent
                    anchors.margins: 16
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.fillStyle = "rgba(255,255,255,0.10)"
                        const step = 24
                        const offX = ((width % step) * 0.5)
                        const offY = ((height % step) * 0.5)
                        for (let gx = offX; gx <= width; gx += step) {
                            for (let gy = offY; gy <= height; gy += step) {
                                ctx.beginPath()
                                ctx.arc(gx, gy, 0.95, 0, Math.PI * 2)
                                ctx.fill()
                            }
                        }
                    }
                    Component.onCompleted: requestPaint()
                }

                // Full-height vertical divider line edge-to-edge (matches design 1:1)
                Rectangle {
                    anchors.right: parent.right
                    y: 0
                    width: 1
                    height: parent.height
                    color: Qt.rgba(1, 1, 1, 0.08)
                }

                // Centered rounded component slot — drag directly onto sidebar
                Rectangle {
                    id: edPreviewSlot
                    anchors.centerIn: parent
                    readonly property real tplH: edModal.tpl ? edModal.tpl.expandedHeight : 156
                    readonly property real slotScale: edModal.isSquareCard ? 1.0 : Math.min(1.18, 184 / Math.max(1, tplH))
                    width: edModal.isSquareCard ? 196 : Math.round(156 * slotScale)
                    height: edModal.isSquareCard ? 196 : Math.max(48, Math.round(tplH * slotScale))
                    radius: edModal.isSquareCard ? 22 : Math.min(16, height * 0.30)
                    color: "#181819"
                    border.width: 1
                    border.color: edDragMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.11)
                    antialiasing: true

                    Behavior on border.color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    LivePreviewView {
                        anchors.centerIn: parent
                        width: edModal.isSquareCard ? 196 : 156
                        height: edModal.isSquareCard ? 196 : edPreviewSlot.tplH
                        scale: edPreviewSlot.slotScale
                        style: win.style
                        telemetry: settingsCustomTelemetry
                        componentType: win.editingCustomType
                        config: edModal.cfg
                        previewMode: true
                        visible: !win.dragCardActive
                    }

                    MouseArea {
                        id: edDragMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        enabled: true
                        cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real pressX: 0
                        property real pressY: 0
                        property bool isDragging: false

                        onPressed: mouse => {
                            pressX = mouse.x
                            pressY = mouse.y
                            isDragging = false
                        }
                        onPositionChanged: mouse => {
                            if (!(pressedButtons & Qt.LeftButton))
                                return
                            const dx = mouse.x - pressX
                            const dy = mouse.y - pressY
                            const pt = edDragMouse.mapToItem(win.contentItem, mouse.x, mouse.y)
                            if (!isDragging && (dx * dx + dy * dy) >= 25) {
                                isDragging = true
                                const moveId = edModal.isEditingExisting ? win.editingInstanceId : ""
                                win.startCustomDrag(win.editingCustomType, edModal.cfg, pt.x, pt.y, moveId)
                            } else if (isDragging) {
                                win.moveCustomDrag(pt.x, pt.y)
                            }
                        }
                        onReleased: {
                            if (isDragging) {
                                isDragging = false
                                win.finishCustomDrag()
                            }
                        }
                        onCanceled: {
                            if (isDragging) {
                                isDragging = false
                                win.cancelCustomDrag()
                            }
                        }
                    }
                }
            }

            // Right pane (exact 50% split): serif title, subtitle, live auto-saving controls edge-to-edge (no footer buttons)
            Item {
                id: edRightPane
                x: edLeftPane.width
                y: 0
                width: parent.width - edLeftPane.width
                height: parent.height

                Text {
                    x: 24
                    y: 22
                    text: edModal.tpl ? edModal.tpl.name : "Component"
                    color: "#F0F0EE"
                    renderType: Text.QtRendering
                    font.family: win.style.titleFontFamily
                    font.pixelSize: 19
                    font.letterSpacing: -0.2
                }

                Text {
                    x: 24
                    y: 46
                    text: "Drag a component directly to sidebar"
                    color: "#F0F0EE"
                    opacity: 0.46
                    renderType: Text.QtRendering
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: 11
                }

                Flickable {
                    id: edOptsFlick
                    x: 0
                    y: 76
                    width: parent.width
                    height: parent.height - 78
                    contentWidth: width
                    contentHeight: edOptsCol.implicitHeight + 18
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                    component OptRow: PondListRow {
                        id: optRow
                        required property string label
                        required property string valueLabel
                        width: edOptsFlick.width - 48
                        style: win.style
                        rowHeight: 42
                        rowRadius: 10
                        bordered: false
                        restFill: Qt.rgba(1, 1, 1, 0.055)
                        hoverFill: Qt.rgba(1, 1, 1, 0.095)

                        Text {
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: optRow.label
                            color: "#F0F0EE"
                            opacity: 0.78
                            renderType: Text.QtRendering
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Normal
                            font.pixelSize: 12
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: optRow.valueLabel
                            color: "#F0F0EE"
                            opacity: 0.92
                            renderType: Text.QtRendering
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 12
                        }
                    }

                    Column {
                        id: edOptsCol
                        width: edOptsFlick.width
                        spacing: 18

                        // Non-essential Pond widget info summary
                        Column {
                            visible: edModal.isNativeWidget && !edModal.isEssential
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: edModal.tpl ? edModal.tpl.subtitle : ""
                                color: "#F0F0EE"
                                opacity: 0.70
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 12
                                lineHeight: 1.38
                            }

                            PondListRow {
                                width: parent.width
                                style: win.style
                                rowHeight: 42
                                rowRadius: 10
                                bordered: false
                                restFill: Qt.rgba(1, 1, 1, 0.055)
                                clickable: false

                                Text {
                                    x: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Visibility"
                                    color: "#F0F0EE"
                                    opacity: 0.78
                                    renderType: Text.QtRendering
                                    font.family: win.style.bodyFontFamily
                                    font.pixelSize: 12
                                }

                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: (edModal.tpl && edModal.tpl.autoHide) ? "Auto-show when active" : "Always visible"
                                    color: "#F0F0EE"
                                    opacity: 0.88
                                    renderType: Text.QtRendering
                                    font.family: win.style.bodyFontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: 12
                                }
                            }

                            PondListRow {
                                width: parent.width
                                style: win.style
                                rowHeight: 42
                                rowRadius: 10
                                bordered: false
                                restFill: Qt.rgba(1, 1, 1, 0.055)
                                clickable: false

                                Text {
                                    x: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Status"
                                    color: "#F0F0EE"
                                    opacity: 0.78
                                    renderType: Text.QtRendering
                                    font.family: win.style.bodyFontFamily
                                    font.pixelSize: 12
                                }

                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: edModal.isEditingExisting ? "Placed on sidebar" : "Drag to sidebar"
                                    color: edModal.isEditingExisting ? win.style.accent : "#F0F0EE"
                                    opacity: edModal.isEditingExisting ? 1.0 : 0.65
                                    renderType: Text.QtRendering
                                    font.family: win.style.bodyFontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: 12
                                }
                            }
                        }

                        // Essentials: Clock options
                        Column {
                            visible: win.editingCustomType === "widget:Clock"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Display"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Time format"
                                valueLabel: edModal.cfg.hour24 ? "24h" : "12h"
                                onClicked: win.updateEditingConfigKey("hour24", !edModal.cfg.hour24)
                            }

                            OptRow {
                                label: "Battery bar"
                                valueLabel: (edModal.cfg.showBatteryStrip !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("showBatteryStrip", !(edModal.cfg.showBatteryStrip !== false))
                            }
                        }

                        // Essentials: Minimap options
                        Column {
                            visible: win.editingCustomType === "widget:Minimap"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Workspaces & Apps"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                readonly property int curRows: Math.max(2, Math.min(5, Math.round(Number(edModal.cfg.minimumRows || 3))))
                                label: "Minimum rows"
                                valueLabel: String(curRows)
                                onClicked: {
                                    const nextRows = curRows >= 5 ? 2 : (curRows + 1)
                                    win.updateEditingConfigKey("minimumRows", nextRows)
                                }
                            }

                            OptRow {
                                label: "Group windows"
                                valueLabel: (edModal.cfg.grouping !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("grouping", !(edModal.cfg.grouping !== false))
                            }

                            OptRow {
                                label: "Pinned apps"
                                valueLabel: (edModal.cfg.pinnedAppsEnabled !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("pinnedAppsEnabled", !(edModal.cfg.pinnedAppsEnabled !== false))
                            }
                        }

                        // Essentials: Media options
                        Column {
                            visible: win.editingCustomType === "widget:Media"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Display"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Hide when idle"
                                valueLabel: (edModal.cfg.hideEmpty !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("hideEmpty", !(edModal.cfg.hideEmpty !== false))
                            }
                        }

                        // Essentials: Notifications options
                        Column {
                            visible: win.editingCustomType === "widget:Notifications"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Display"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Inline popup banner"
                                valueLabel: (edModal.cfg.inlinePreviewEnabled !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("inlinePreviewEnabled", !(edModal.cfg.inlinePreviewEnabled !== false))
                            }
                        }

                        // Essentials: Controls options
                        Column {
                            visible: win.editingCustomType === "widget:Controls"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Controls"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Wi-Fi speed on hover"
                                valueLabel: (edModal.cfg.wifiHoverEnabled !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("wifiHoverEnabled", !(edModal.cfg.wifiHoverEnabled !== false))
                            }

                            OptRow {
                                label: "Volume slider on hover"
                                valueLabel: (edModal.cfg.soundHoverEnabled !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("soundHoverEnabled", !(edModal.cfg.soundHoverEnabled !== false))
                            }

                            OptRow {
                                label: "Show OSD bar"
                                valueLabel: (edModal.cfg.osdEnabled !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("osdEnabled", !(edModal.cfg.osdEnabled !== false))
                            }
                        }

                        // Colour swatch selector (horizontal edge-bleed strip matching design 1:1)
                        Column {
                            visible: !edModal.isNativeWidget || win.editingCustomType === "widget:Lyrics"
                            width: parent.width
                            spacing: 8

                            Text {
                                x: 24
                                text: "Colour"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            Flickable {
                                id: swatchFlick
                                x: 24
                                width: parent.width - 24
                                height: 58
                                contentWidth: swatchRow.implicitWidth + 16
                                contentHeight: 58
                                flickableDirection: Flickable.HorizontalFlick
                                boundsBehavior: Flickable.StopAtBounds
                                clip: true

                                WheelHandler {
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                    onWheel: event => {
                                        const delta = event.angleDelta.y !== 0 ? -event.angleDelta.y : -event.angleDelta.x
                                        const maxX = Math.max(0, swatchFlick.contentWidth - swatchFlick.width)
                                        swatchFlick.contentX = Math.max(0, Math.min(maxX, swatchFlick.contentX + delta * 0.45))
                                    }
                                }

                                Row {
                                    id: swatchRow
                                    spacing: 8

                                    Repeater {
                                        model: customCatalog.colorPresets

                                        delegate: Rectangle {
                                            id: swBtn
                                            required property var modelData
                                            readonly property bool selected: (edModal.cfg.color || "white") === modelData.id

                                            width: 56
                                            height: 56
                                            radius: 13
                                            color: selected
                                                ? Qt.rgba(1, 1, 1, 0.11)
                                                : (swMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.085) : Qt.rgba(1, 1, 1, 0.055))
                                            border.width: selected ? 1 : 0
                                            border.color: Qt.rgba(1, 1, 1, 0.18)
                                            antialiasing: true

                                            Behavior on color { ColorAnimation { duration: 110; easing.type: Easing.OutCubic } }

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 34
                                                height: 34
                                                radius: 17
                                                color: "transparent"
                                                border.width: 3.5
                                                border.color: swBtn.modelData.ring
                                                antialiasing: true
                                            }

                                            MouseArea {
                                                id: swMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: win.updateEditingConfigKey("color", swBtn.modelData.id)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Editorial Weather display options
                        Column {
                            visible: win.editingCustomType === "editorialWeather"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Weather"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Units"
                                valueLabel: (edModal.cfg.units === "imperial") ? "\u00B0F (Imperial)" : "\u00B0C (Metric)"
                                onClicked: win.updateEditingConfigKey("units", edModal.cfg.units === "imperial" ? "metric" : "imperial")
                            }

                            OptRow {
                                label: "Show weather icon"
                                valueLabel: (edModal.cfg.showIcon !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("showIcon", !(edModal.cfg.showIcon !== false))
                            }
                        }

                        // Second hand section (Chronograph, Aura Ring, Bauhaus Dial)
                        Column {
                            visible: win.editingCustomType === "chronograph" || win.editingCustomType === "modernRing" || win.editingCustomType === "classicAnalog"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Second hand"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Show second hand"
                                valueLabel: (edModal.cfg.showSecondHand !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("showSecondHand", !(edModal.cfg.showSecondHand !== false))
                            }

                            OptRow {
                                label: "Movement"
                                valueLabel: (edModal.cfg.movement || "tick") === "sweep" ? "Sweep" : "Tick"
                                onClicked: win.updateEditingConfigKey("movement", (edModal.cfg.movement || "tick") === "sweep" ? "tick" : "sweep")
                            }
                        }

                        // Time format & motion (Orbit Digital, Baroque Rabbit, Sacred Geometry)
                        Column {
                            visible: win.editingCustomType === "minimalDial" || win.editingCustomType === "rabbitClock" || win.editingCustomType === "geometricClock"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Display"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Time format"
                                valueLabel: edModal.cfg.hour24 ? "24h" : "12h"
                                onClicked: win.updateEditingConfigKey("hour24", !edModal.cfg.hour24)
                            }

                            OptRow {
                                visible: win.editingCustomType === "geometricClock"
                                label: "Rotation"
                                valueLabel: (edModal.cfg.movement || "sweep") === "sweep" ? "Smooth" : "Tick"
                                onClicked: win.updateEditingConfigKey("movement", (edModal.cfg.movement || "sweep") === "sweep" ? "tick" : "sweep")
                            }
                        }

                        // Chronograph 3 Dials section
                        Column {
                            visible: win.editingCustomType === "chronograph"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Dials"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Left"
                                valueLabel: customCatalog.optionLabel(customCatalog.metricOptions, edModal.cfg.dialLeft || "gpu")
                                onClicked: win.updateEditingConfigKey("dialLeft", customCatalog.nextOptionId(customCatalog.metricOptions, edModal.cfg.dialLeft || "gpu"))
                            }

                            OptRow {
                                label: "Right"
                                valueLabel: customCatalog.optionLabel(customCatalog.metricOptions, edModal.cfg.dialRight || "cpu")
                                onClicked: win.updateEditingConfigKey("dialRight", customCatalog.nextOptionId(customCatalog.metricOptions, edModal.cfg.dialRight || "cpu"))
                            }

                            OptRow {
                                label: "Bottom"
                                valueLabel: customCatalog.optionLabel(customCatalog.metricOptions, edModal.cfg.dialBottom || "ram")
                                onClicked: win.updateEditingConfigKey("dialBottom", customCatalog.nextOptionId(customCatalog.metricOptions, edModal.cfg.dialBottom || "ram"))
                            }
                        }

                        // Single Metric section
                        Column {
                            visible: win.editingCustomType === "gpuRadar" || win.editingCustomType === "pillBar" || win.editingCustomType === "loopProgress" || win.editingCustomType === "vineMetric" || win.editingCustomType === "minimalDial"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Data source"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Metric"
                                valueLabel: customCatalog.optionLabel(customCatalog.utilityMetrics, edModal.cfg.metric || "gpu")
                                onClicked: win.updateEditingConfigKey("metric", customCatalog.nextOptionId(customCatalog.utilityMetrics, edModal.cfg.metric || "gpu"))
                            }
                        }

                        // Dual Pipe Slots section
                        Column {
                            visible: win.editingCustomType === "pipeCross" || win.editingCustomType === "pipeLoop"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Pipe metrics"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Left pipe"
                                valueLabel: customCatalog.optionLabel(customCatalog.utilityMetrics, edModal.cfg.slot1 || "cpu")
                                onClicked: win.updateEditingConfigKey("slot1", customCatalog.nextOptionId(customCatalog.utilityMetrics, edModal.cfg.slot1 || "cpu"))
                            }

                            OptRow {
                                label: "Right pipe"
                                valueLabel: customCatalog.optionLabel(customCatalog.utilityMetrics, edModal.cfg.slot2 || "gpu")
                                onClicked: win.updateEditingConfigKey("slot2", customCatalog.nextOptionId(customCatalog.utilityMetrics, edModal.cfg.slot2 || "gpu"))
                            }
                        }

                        // Trio Slots section
                        Column {
                            visible: win.editingCustomType === "miniGauges" || win.editingCustomType === "isoCubes"
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Metrics"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Left"
                                valueLabel: customCatalog.optionLabel(customCatalog.utilityMetrics, edModal.cfg.slot1 || "cpu")
                                onClicked: win.updateEditingConfigKey("slot1", customCatalog.nextOptionId(customCatalog.utilityMetrics, edModal.cfg.slot1 || "cpu"))
                            }

                            OptRow {
                                label: "Center"
                                valueLabel: customCatalog.optionLabel(customCatalog.utilityMetrics, edModal.cfg.slot2 || "gpu")
                                onClicked: win.updateEditingConfigKey("slot2", customCatalog.nextOptionId(customCatalog.utilityMetrics, edModal.cfg.slot2 || "gpu"))
                            }

                            OptRow {
                                label: "Right"
                                valueLabel: customCatalog.optionLabel(customCatalog.utilityMetrics, edModal.cfg.slot3 || "ram")
                                onClicked: win.updateEditingConfigKey("slot3", customCatalog.nextOptionId(customCatalog.utilityMetrics, edModal.cfg.slot3 || "ram"))
                            }

                            OptRow {
                                visible: win.editingCustomType === "miniGauges"
                                label: "Show numbers"
                                valueLabel: edModal.cfg.showNumbers ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("showNumbers", !edModal.cfg.showNumbers)
                            }
                        }

                        // Compact mode visibility option
                        Column {
                            visible: !edModal.isNativeWidget || edModal.isEssential
                            x: 24
                            width: parent.width - 48
                            spacing: 8

                            Text {
                                text: "Sidebar mode"
                                color: "#F0F0EE"
                                opacity: 0.52
                                renderType: Text.QtRendering
                                font.family: win.style.bodyFontFamily
                                font.pixelSize: 11
                            }

                            OptRow {
                                label: "Show in compact mode"
                                valueLabel: (edModal.cfg.showInCompact !== false) ? "On" : "Off"
                                onClicked: win.updateEditingConfigKey("showInCompact", !(edModal.cfg.showInCompact !== false))
                            }
                        }
                    }
                }

                PondScrollBar {
                    style: win.style
                    flickable: edOptsFlick
                    verticalInset: 76
                    height: Math.max(0, edOptsFlick.height)
                }
            }

            // Preserve top-right close button only
            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 15
                accessibleLabel: "Close component editor"
                onClicked: {
                    win.editingInstanceId = ""
                    win.activePage = "customize"
                }
            }
        }
    }

    // Modal 6: Updates Modal (AvailableUpdates API, standardized Pond modal & scrollbar)
    Component {
        id: updatesModalComp

        Item {
            id: upModal

            property string selectedSource: "all"
            property var selectedKeys: ({})

            function itemKey(u: var): string {
                return u ? (`${u.source || ""}:${u.id || ""}`) : ""
            }

            function isItemSelected(u: var): bool {
                const k = itemKey(u)
                return k !== ":" && !!selectedKeys[k]
            }

            function toggleItemSelection(u: var) {
                const k = itemKey(u)
                if (k === ":")
                    return
                const next = Object.assign({}, selectedKeys)
                if (next[k])
                    delete next[k]
                else
                    next[k] = true
                selectedKeys = next
            }

            function clearSelection() {
                selectedKeys = ({})
            }

            readonly property var filterTabs: {
                const tabs = [{ id: "all", label: "All", count: availableUpdates.count }]
                const srcs = availableUpdates.sources || []
                for (let i = 0; i < srcs.length; i++) {
                    const s = srcs[i]
                    if (s && s.installed) {
                        tabs.push({
                            id: s.id,
                            label: s.id === "windows" ? "Windows" : s.name,
                            count: s.count
                        })
                    }
                }
                return tabs
            }

            readonly property var filteredUpdates: {
                const list = availableUpdates.updates || []
                if (selectedSource === "all")
                    return list
                return list.filter(u => u && u.source === selectedSource)
            }

            readonly property var wingetIds: filteredUpdates
                .filter(u => u && u.source === "winget")
                .map(u => u.id)
            readonly property var scoopIds: filteredUpdates
                .filter(u => u && u.source === "scoop")
                .map(u => u.id)
            readonly property var windowsIds: filteredUpdates
                .filter(u => u && u.source === "windows")
                .map(u => u.id)
            readonly property int packageCount: wingetIds.length + scoopIds.length

            readonly property var selectedVisibleItems: filteredUpdates
                .filter(u => !!upModal.selectedKeys[upModal.itemKey(u)])
            readonly property int selectedCount: selectedVisibleItems.length
            readonly property var selectedWingetIds: selectedVisibleItems
                .filter(u => u && u.source === "winget")
                .map(u => u.id)
            readonly property var selectedScoopIds: selectedVisibleItems
                .filter(u => u && u.source === "scoop")
                .map(u => u.id)
            readonly property var selectedWindowsIds: selectedVisibleItems
                .filter(u => u && u.source === "windows")
                .map(u => u.id)

            readonly property var visibleErrors: {
                const srcs = availableUpdates.sources || []
                return srcs.filter(s => s && s.installed && s.error !== ""
                    && (selectedSource === "all" || s.id === selectedSource))
            }
            readonly property bool showRestartBanner: availableUpdates.restartRequired
                && (selectedSource === "all" || selectedSource === "windows")
            readonly property bool anyInstalling: (availableUpdates.sources || []).some(s => s && s.installing)
            readonly property bool selectedInstalling: selectedSource === "all"
                ? anyInstalling
                : (availableUpdates.sources || []).some(s => s && s.id === selectedSource && s.installing)

            function sourceLabel(srcId: string): string {
                if (srcId === "windows") return "Windows"
                if (srcId === "winget") return "Winget"
                if (srcId === "scoop") return "Scoop"
                return srcId
            }

            implicitWidth: win.style.modalWidth
            implicitHeight: Math.min(620, Math.max(360, win.height - 70))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            PondPanelSurface {
                anchors.fill: parent
                style: win.style
                modalMode: true
                borderRadius: win.style.modalRadius
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            PondModalHeader {
                style: win.style
                title: "Updates"

                Row {
                    spacing: 8

                    PondButton {
                        style: win.style
                        variant: "compact"
                        text: "What\u2019s new?"
                        onClicked: {
                            win.dismissOverlay("")
                            Qt.openUrlExternally("https://github.com/yuvynn/LittlePond/releases")
                        }
                    }

                    PondButton {
                        style: win.style
                        variant: "compact"
                        text: availableUpdates.checking ? "Checking..." : "Refresh"
                        iconSource: Qt.resolvedUrl("../Shared/assets/weather/refresh.svg")
                        iconSize: 13
                        enabled: !availableUpdates.checking
                        onClicked: availableUpdates.check("")
                    }
                }
            }

            // Thin accent progress indicator while checking or installing
            Item {
                x: win.style.modalContentPadding
                y: 68
                width: upModal.width - win.style.modalContentPadding * 2
                height: 2
                clip: true
                visible: availableUpdates.checking || upModal.anyInstalling

                Rectangle {
                    anchors.fill: parent
                    radius: 1
                    color: win.style.outline
                }

                Rectangle {
                    id: loadingSlide
                    width: parent.width * 0.34
                    height: parent.height
                    radius: 1
                    color: win.style.accent

                    SequentialAnimation on x {
                        running: availableUpdates.checking || upModal.anyInstalling
                        loops: Animation.Infinite
                        NumberAnimation {
                            from: -loadingSlide.width
                            to: upModal.width - win.style.modalContentPadding * 2
                            duration: 1100
                            easing.type: Easing.InOutCubic
                        }
                    }
                }
            }

            // Source filter pills (All / Windows / Winget / Scoop)
            Row {
                id: filterRow
                x: win.style.modalContentPadding
                y: 78
                height: 30
                spacing: win.style.spaceSm

                Repeater {
                    model: upModal.filterTabs

                    delegate: Rectangle {
                        id: filterPill

                        required property var modelData
                        readonly property bool active: upModal.selectedSource === modelData.id
                        readonly property bool hovered: filterHover.hovered

                        width: filterPillContent.implicitWidth + 24
                        height: 30
                        radius: 15
                        color: active
                            ? Qt.alpha(win.style.accent, hovered ? 0.30 : 0.22)
                            : (hovered ? win.style.drawerHover : win.style.drawerFill)
                        // border.width: 1
                        // border.color: active ? Qt.alpha(win.style.accent, 0.50) : win.style.outline
                        antialiasing: true

                        Behavior on color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }

                        Row {
                            id: filterPillContent
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: filterPill.modelData.label
                                color: filterPill.active ? win.style.accent : win.style.text
                                opacity: filterPill.active ? 1.0 : 0.85
                                font.family: win.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: win.style.fontCaption
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(filterPill.modelData.count)
                                color: filterPill.active ? win.style.accent : win.style.text
                                opacity: filterPill.active ? 0.85 : 0.50
                                font.family: win.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: win.style.fontSmall
                            }
                        }

                        HoverHandler { id: filterHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: upModal.selectedSource = filterPill.modelData.id }
                    }
                }
            }

            // Optional restart, background opt-out, & error notices
            Column {
                id: statusBanners
                x: win.style.modalContentPadding
                y: 118
                width: upModal.width - win.style.modalContentPadding * 2
                spacing: win.style.spaceSm

                // Background update check/download opt-out toggle (matching shell/settings/system/Updates.qml)
                PondListRow {
                    width: parent.width
                    style: win.style
                    rowHeight: 44
                    bordered: true
                    clickable: false

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Check updates in the background"
                        color: win.style.text
                        font.family: win.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: win.style.fontCaption
                    }

                    PondToggle {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        checked: win.backgroundUpdatesEnabled
                        onToggled: checked => {
                            if (win.barController && "setBackgroundUpdatesEnabled" in win.barController)
                                win.barController.setBackgroundUpdatesEnabled(checked)
                        }
                    }
                }

                PondListRow {
                    width: parent.width
                    visible: upModal.showRestartBanner
                    style: win.style
                    rowHeight: 44
                    bordered: true
                    clickable: false

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: win.style.modalRowPadding
                        anchors.rightMargin: win.style.modalRowPadding
                        spacing: 10

                        PondIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            size: 16
                            source: Qt.resolvedUrl("../Shared/assets/updates/restart.svg")
                            tintColor: win.style.lowAmber
                            tinted: true
                            forceTint: true
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 26
                            elide: Text.ElideRight
                            text: "Restart your PC to finish installing Windows updates"
                            color: win.style.text
                            opacity: 0.9
                            font.family: win.style.bodyFontFamily
                            font.pixelSize: win.style.fontCaption
                        }
                    }
                }

                Repeater {
                    model: upModal.visibleErrors
                    delegate: PondListRow {
                        id: errRow
                        required property var modelData
                        width: statusBanners.width
                        style: win.style
                        rowHeight: 44
                        bordered: true
                        clickable: false

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: win.style.modalRowPadding
                            anchors.right: retryBtn.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: `${errRow.modelData.name}: ${errRow.modelData.error}`
                            color: win.style.errorText
                            font.family: win.style.bodyFontFamily
                            font.pixelSize: win.style.fontCaption
                        }

                        PondButton {
                            id: retryBtn
                            anchors.right: parent.right
                            anchors.rightMargin: win.style.modalRowPadding
                            anchors.verticalCenter: parent.verticalCenter
                            style: win.style
                            variant: "compact"
                            text: "Retry"
                            onClicked: availableUpdates.check(errRow.modelData.id)
                        }
                    }
                }
            }

            ListView {
                id: upList
                x: win.style.modalContentPadding
                y: statusBanners.height > 0 ? 118 + statusBanners.height + win.style.spaceSm : 120
                width: upModal.width - win.style.modalContentPadding * 2
                height: Math.max(80, upModal.height - y - 82)
                clip: true
                spacing: win.style.spaceSm
                boundsBehavior: Flickable.StopAtBounds
                model: upModal.filteredUpdates
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                delegate: PondListRow {
                    id: upRow

                    required property var modelData
                    required property int index

                    readonly property bool isSelected: upModal.isItemSelected(modelData)
                    readonly property bool isPackaged: modelData.source !== "windows"
                    readonly property string detailText: isPackaged
                        ? `${modelData.installedVersion || "Unknown"}  \u2192  ${modelData.availableVersion}`
                        : ([modelData.category, modelData.kb, modelData.severity,
                            modelData.downloaded ? "Downloaded" : ""].filter(p => p).join(" \u00B7 ") || "Windows Update")

                    width: upList.width
                    style: win.style
                    rowHeight: 60
                    bordered: true
                    selected: isSelected
                    clickable: !upModal.anyInstalling
                    onClicked: {
                        if (!circleMouse.containsMouse)
                            availableUpdates.install(upRow.modelData.source, [upRow.modelData.id])
                    }

                    // Clickable number / selection circle badge
                    Rectangle {
                        id: indexCircle
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28
                        height: 28
                        radius: 14
                        color: upRow.isSelected
                            ? win.style.accent
                            : (circleMouse.containsMouse ? Qt.alpha(win.style.accent, 0.18) : Qt.alpha(win.style.text, 0.06))
                        border.width: 1
                        border.color: upRow.isSelected
                            ? win.style.accent
                            : (circleMouse.containsMouse ? Qt.alpha(win.style.accent, 0.55) : win.style.outline)
                        antialiasing: true

                        Behavior on color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: win.style.controlDuration; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            visible: !upRow.isSelected
                            text: String(upRow.index + 1)
                            color: circleMouse.containsMouse ? win.style.accent : win.style.text
                            opacity: circleMouse.containsMouse ? 0.95 : 0.65
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontCaption
                        }

                        PondIcon {
                            anchors.centerIn: parent
                            visible: upRow.isSelected
                            style: win.style
                            size: 13
                            source: Qt.resolvedUrl("../Shared/assets/check.svg")
                            tintColor: win.style.accentText
                            tinted: true
                            forceTint: true
                        }

                        MouseArea {
                            id: circleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                mouse.accepted = true
                                upModal.toggleItemSelection(upRow.modelData)
                            }
                        }
                    }

                    Column {
                        anchors.left: indexCircle.right
                        anchors.leftMargin: 12
                        anchors.right: sourceBadge.left
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: upRow.modelData.name || upRow.modelData.id || ""
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: upRow.detailText
                            color: win.style.text
                            opacity: 0.55
                            font.family: upRow.isPackaged ? win.style.monoFontFamily : win.style.bodyFontFamily
                            font.pixelSize: win.style.fontSmall
                        }
                    }

                    Rectangle {
                        id: sourceBadge
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        width: sourceBadgeText.implicitWidth + 16
                        height: 24
                        radius: win.style.radiusSm
                        color: win.style.drawerHover
                        border.width: 1
                        border.color: win.style.outline

                        Text {
                            id: sourceBadgeText
                            anchors.centerIn: parent
                            text: upModal.sourceLabel(upRow.modelData.source)
                            color: win.style.text
                            opacity: 0.85
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSmall
                        }
                    }
                }
            }

            // Shared Pond scrollbar along modal edge
            PondScrollBar {
                style: win.style
                flickable: upList
            }

            // Empty / Checking state centered in list area
            Column {
                anchors.centerIn: upList
                visible: upModal.filteredUpdates.length === 0
                spacing: 8

                PondIcon {
                    id: emptyUpdatesIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    style: win.style
                    size: 28
                    source: availableUpdates.checking
                        ? Qt.resolvedUrl("../Shared/assets/weather/refresh.svg")
                        : (availableUpdates.restartRequired
                            ? Qt.resolvedUrl("../Shared/assets/updates/restart.svg")
                            : Qt.resolvedUrl("../Shared/assets/updates/complete.svg"))
                    tintColor: availableUpdates.checking
                        ? win.style.text
                        : (availableUpdates.restartRequired ? win.style.lowAmber : win.style.chargeGreen)
                    tinted: true
                    forceTint: true
                    opacity: availableUpdates.checking ? 0.75 : 0.95

                    RotationAnimator on rotation {
                        running: upModal.visible && upModal.filteredUpdates.length === 0 && availableUpdates.checking
                        from: 0
                        to: 360
                        duration: 1100
                        loops: Animation.Infinite
                        onRunningChanged: {
                            if (!running)
                                emptyUpdatesIcon.rotation = 0
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: availableUpdates.checking
                        ? "Checking for updates..."
                        : (availableUpdates.restartRequired ? "Restart required" : "Everything is up to date")
                    color: win.style.text
                    font.family: win.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: win.style.fontSubhead
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: win.updatesCheckedLabel !== ""
                        ? `Checked ${win.updatesCheckedLabel}`
                        : "Windows Update, Winget, and Scoop"
                    color: win.style.text
                    opacity: 0.5
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: win.style.fontCaption
                }
            }

            // Bottom action bar
            Item {
                x: win.style.modalContentPadding
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                width: upModal.width - win.style.modalContentPadding * 2
                height: 48

                Text {
                    anchors.left: parent.left
                    anchors.right: footerActions.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: upModal.anyInstalling
                        ? "Updating in terminal..."
                        : (availableUpdates.checking
                            ? "Checking for updates..."
                            : (win.updatesCheckedLabel !== "" ? `Checked ${win.updatesCheckedLabel}` : ""))
                    color: win.style.text
                    opacity: 0.5
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: win.style.fontCaption
                }

                Row {
                    id: footerActions
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: win.style.spaceSm

                    PondButton {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: upModal.selectedSource === "all" && upModal.packageCount > 0 && upModal.windowsIds.length > 0
                        style: win.style
                        variant: "secondary"
                        text: "Windows Update"
                        onClicked: availableUpdates.install("windows", upModal.windowsIds)
                    }

                    PondButton {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: upModal.filteredUpdates.length > 0
                        style: win.style
                        variant: "primary"
                        enabled: !upModal.selectedInstalling
                        text: {
                            if (upModal.selectedCount > 0)
                                return upModal.selectedInstalling ? "Updating..." : `Update selected (${upModal.selectedCount})`
                            if (upModal.selectedSource === "windows" || (upModal.selectedSource === "all" && upModal.packageCount === 0))
                                return "Open Windows Update"
                            return upModal.selectedInstalling ? "Updating..." : `Update all (${upModal.packageCount})`
                        }
                        onClicked: {
                            if (upModal.selectedCount > 0) {
                                if (upModal.selectedWingetIds.length > 0)
                                    availableUpdates.install("winget", upModal.selectedWingetIds)
                                if (upModal.selectedScoopIds.length > 0)
                                    availableUpdates.install("scoop", upModal.selectedScoopIds)
                                if (upModal.selectedWindowsIds.length > 0 && upModal.selectedWingetIds.length === 0 && upModal.selectedScoopIds.length === 0)
                                    availableUpdates.install("windows", upModal.selectedWindowsIds)
                                upModal.clearSelection()
                                return
                            }
                            if (upModal.selectedSource === "windows" || (upModal.selectedSource === "all" && upModal.packageCount === 0)) {
                                availableUpdates.install("windows", upModal.windowsIds)
                                return
                            }
                            if (upModal.wingetIds.length > 0)
                                availableUpdates.install("winget", upModal.wingetIds)
                            if (upModal.scoopIds.length > 0)
                                availableUpdates.install("scoop", upModal.scoopIds)
                        }
                    }
                }
            }

            PondCloseButton {
                style: win.style
                x: parent.width - 20
                y: -13
                z: 15
                accessibleLabel: "Close updates"
                onClicked: win.activePage = ""
            }
        }
    }
}

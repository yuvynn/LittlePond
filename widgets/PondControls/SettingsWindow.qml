pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Yasb
import Yasb.Themes
import "../PondShared"

// Full-screen PondOS Settings & Power Session Overlay.
// Includes: Top System Tray, 2x2 Category Grid (Appearance, Bluetooth, System, Information),
// 4 Power Menu SessionButtons (Lock screen, Sleep, Restart, Power off),
// Right-edge Vertical Power Profile Selector, and modal subpages.
Window {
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
    property string activePage: "" // "", "appearance", "wallpaper", "system", "keybinds", "widgets", "information", "updates"
    property int revealStep: -1
    property string pendingPowerAction: ""
    property bool infoProbedThisSession: false
    property var infoCache: readInfoCache()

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
        const raw = FileStore.read(FileStore.resolve("pond-sysinfo.json"))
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

    signal closed

    function openOverlay() {
        closeCleanup.stop()
        revealTimer.stop()
        trayOnlyMode = false
        activePage = ""
        pendingPowerAction = ""
        recordingActionId = ""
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
        if (!["north", "hazel", "wisteria", "daylight", "unthemed"].includes(themeKey))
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
        if (activePage === "widgets" && win.barController && "refreshCustomWidgets" in win.barController)
            win.barController.refreshCustomWidgets()
        win.update()
    }

    onActiveChanged: {
        if (!active && opened && activePage !== "appearance" && !trayModel.menuOpen)
            dismissOverlay("")
    }

    PowerSession { id: powerSession }
    // BluetoothMonitor moved to PondControls / BluetoothPopup.qml
    DisplayBrightness { id: brightnessControl; window: win }
    NotificationCenter { id: dndCenter }
    DoNotDisturb { id: dndFallback }
    BatteryMonitor { id: batMonitor; updateInterval: 5000 }
    AvailableUpdates { id: availableUpdates }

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

    // Fullscreen dark dim overlay (no fullscreen blur, matching PondOS settings/Window.qml)
    Rectangle {
        id: dimBg
        anchors.fill: parent
        color: "#101010"
        opacity: win.opened && !win.trayOnlyMode ? win.style.overlayOpacity : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        anchors.fill: parent
        enabled: win.opened
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: {
            if (win.modalOpen)
                win.activePage = ""
            else
                win.dismissOverlay("")
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: win.visible && !win.recordingHotkey
        onActivated: {
            if (win.activePage === "keybinds" || win.activePage === "widgets")
                win.activePage = "system"
            else if (win.activePage === "wallpaper")
                win.activePage = "appearance"
            else if (win.modalOpen)
                win.activePage = ""
            else
                win.dismissOverlay("")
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

        readonly property bool hasUpdates: availableUpdates.count > 0 || availableUpdates.restartRequired
        readonly property bool shown: win.cardsOpen && hasUpdates

        z: 3
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 15
        width: updateBarRow.implicitWidth + 24
        height: 34
        radius: win.style.radiusMd
        color: Qt.alpha(win.style.accent, updateBarHover.hovered ? 0.24 : 0.14)
        border.width: 1
        border.color: Qt.alpha(win.style.accent, updateBarHover.hovered ? 0.55 : 0.35)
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

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: availableUpdates.count > 0
                    ? `Update available \u00B7 ${availableUpdates.count}`
                    : "Restart required"
                color: win.style.accent
                opacity: 0.95
                font.family: win.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: win.style.fontCaption
            }

            PondIcon {
                anchors.verticalCenter: parent.verticalCenter
                style: win.style
                size: 13
                source: availableUpdates.count > 0
                    ? Qt.resolvedUrl("../PondShared/assets/updates/available.svg")
                    : Qt.resolvedUrl("../PondShared/assets/updates/restart.svg")
                tintColor: win.style.accent
                tinted: true
                forceTint: true
                opacity: 0.95
            }
        }

        HoverHandler { id: updateBarHover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
            enabled: updateBar.shown
            onTapped: win.activePage = "updates"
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

                x: modelData.x
                y: modelData.y
                width: 264
                height: 264
                opacity: revealed ? 1 : 0

                Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                readonly property bool hasHoverGradient: win.style.cardHoverStops && win.style.cardHoverStops.length > 0
                property color currentBorderColor: catCard.hovered ? win.style.menuCardHoverBorder : win.style.menuCardBorder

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
                    color: catCard.hovered ? win.style.menuCardHover : win.style.menuCard
                    clip: true

                    Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        visible: catCard.hasHoverGradient
                        gradient: catHoverGrad
                        opacity: catCard.hovered ? 1 : 0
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
                        source: Qt.resolvedUrl(`../PondShared/assets/settings/${catCard.modelData.icon}`)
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
                property bool labelShown: false

                onHoveredChanged: {
                    if (hovered && revealed)
                        sessLabelDelay.restart()
                    else {
                        sessLabelDelay.stop()
                        labelShown = false
                    }
                }

                Timer {
                    id: sessLabelDelay
                    interval: 60
                    onTriggered: if (sessCard.hovered && sessCard.revealed) sessCard.labelShown = true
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
                    color: sessCard.hovered ? sessCard.modelData.hover : win.style.menuCard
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
                        color: sessCard.hovered ? sessCard.modelData.control
                            : win.style.translucent ? win.style.sessionControl
                            : Qt.tint(win.style.menuCard, win.style.sessionControl)

                        Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.InOutCubic } }

                        Image {
                            anchors.centerIn: parent
                            width: 32
                            height: 32
                            source: Qt.resolvedUrl(`../PondShared/assets/settings/${sessCard.modelData.icon}`)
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
                        source: Qt.resolvedUrl("../PondShared/assets/settings/power-dot.svg")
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
                        readonly property bool selected: profilePill.activeMode === modelData.id

                        width: 40
                        height: 40

                        Rectangle {
                            anchors.fill: parent
                            radius: 20
                            color: pItem.selected ? Qt.alpha(pItem.modelData.accent, 0.1)
                                : pHover.hovered ? win.style.drawerRowHover : "transparent"
                        }

                        Image {
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            source: Qt.resolvedUrl(`../PondShared/assets/battery/${pItem.modelData.icon}${pItem.selected || pHover.hovered ? "-active" : ""}.svg`)
                            sourceSize: Qt.size(40, 40)
                            opacity: pItem.selected || pHover.hovered ? 1 : 0.5
                        }

                        Text {
                            x: -16 - width
                            anchors.verticalCenter: parent.verticalCenter
                            text: pItem.modelData.name
                            color: pItem.modelData.accent
                            opacity: pHover.hovered ? 0.7 : 0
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
        radius: 32 * (modalHost.item ? modalHost.item.scale : 1)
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

        sourceComponent: {
            if (win.activePage === "information") return informationModalComp
            if (win.activePage === "appearance") return appearanceModalComp
            if (win.activePage === "wallpaper") return wallpaperModalComp
            if (win.activePage === "system") return systemModalComp
            if (win.activePage === "keybinds") return keybindsModalComp
            if (win.activePage === "widgets") return widgetsModalComp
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

            Component.onCompleted: setSource(Qt.resolvedUrl("InformationModal.qml?rev=20261208_03"), {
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
            implicitWidth: 580
            implicitHeight: Math.min(520, Math.max(420, win.height - 70))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            readonly property var themeButtons: [
                { key: "north", label: "North", x: 227, y: 2, turn: 0, hoverFill: Qt.alpha("#B4C7E8", 0.30), hoverGlyph: "#B4C7E8", activeFill: "#B4C7E8", activeGlyph: "#2F465C", labelColor: "#B4C7E8" },
                { key: "daylight", label: "Daylight", x: 129, y: 101, turn: 0, hoverFill: "transparent", hoverGlyph: "#F5E4C8", activeFill: "transparent", activeGlyph: "#FFF2DD", labelColor: "" },
                { key: "unthemed", label: "Unthemed", x: 227, y: 101, turn: 90, hoverFill: "#4C4C4C", hoverGlyph: "#FFFFFF", activeFill: Qt.rgba(1, 1, 1, 0.80), activeGlyph: "#282828", labelColor: "" },
                { key: "hazel", label: "Hazel", x: 325, y: 101, turn: 90, hoverFill: Qt.alpha("#D3A95A", 0.30), hoverGlyph: "#EBC98B", activeFill: "#EBC98B", activeGlyph: "#3C2E24", labelColor: "#EBC98B" },
                { key: "wisteria", label: "Wisteria", x: 227, y: 199, turn: 45, hoverFill: Qt.alpha("#D1C9FF", 0.30), hoverGlyph: "#D1C9FF", activeFill: "#D1C9FF", activeGlyph: "#38224D", labelColor: "#D1C9FF" }
            ]
            property string hoveredTheme: ""
            readonly property bool dynamicEnabled: win.barController && ("wallpaperDynamicEnabled" in win.barController) ? !!win.barController.wallpaperDynamicEnabled : false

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

            // 1. Theme Dial
            Item {
                x: 20
                y: 72
                width: 540
                height: 280

                Text {
                    x: 40
                    y: 125
                    text: "Theme:"
                    color: win.style.text
                    opacity: 0.7
                    font.family: win.style.bodyFontFamily
                    font.pixelSize: 15
                }

                Text {
                    x: 435
                    y: 125
                    text: appModal.themeButtons.find(t => t.key === win.style.pondName)?.label ?? "Daylight"
                    color: {
                        const lc = appModal.themeButtons.find(t => t.key === win.style.pondName)?.labelColor ?? ""
                        return lc !== "" ? lc : Qt.alpha(win.style.accent, 0.7)
                    }
                    font.family: win.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: 15
                }

                Text {
                    x: 435
                    y: 149
                    text: appModal.hoveredTheme && appModal.hoveredTheme !== win.style.pondName
                        ? (appModal.themeButtons.find(t => t.key === appModal.hoveredTheme)?.label ?? "")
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
                        readonly property bool selected: win.style.pondName === modelData.key
                        readonly property bool hovered: tnArea.containsMouse
                        readonly property bool isDaylight: modelData.key === "daylight"
                        readonly property real emphasis: hovered || selected ? 1 : 0
                        readonly property color glyphTint: selected ? modelData.activeGlyph
                            : hovered ? modelData.hoverGlyph : "#FFFFFF"

                        x: modelData.x
                        y: modelData.y
                        width: 90
                        height: 90

                        Gradient {
                            id: daylightGrad
                            GradientStop { position: 0.0; color: "#496070" }
                            GradientStop { position: 1.0; color: "#E7BDA7" }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: Qt.rgba(1, 1, 1, 0.10)
                            opacity: 1 - tNode.emphasis
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.InOutCubic } }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: tNode.isDaylight ? "transparent" : tNode.modelData.hoverFill
                            gradient: tNode.isDaylight ? daylightGrad : null
                            opacity: tNode.hovered && !tNode.selected ? (tNode.isDaylight ? 0.50 : 1) : 0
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
                            width: 52
                            height: 52
                            source: Qt.resolvedUrl(`../PondShared/assets/appearance/${tNode.modelData.key}-symbol.svg`)
                            sourceSize: Qt.size(104, 104)
                            rotation: tNode.modelData.turn * (1 - tNode.emphasis)
                            scale: (40 + 12 * tNode.emphasis) / 52
                            opacity: 0.6 + 0.4 * tNode.emphasis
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
                y: 376
                width: appModal.width - win.style.modalContentPadding * 2
                spacing: win.style.spaceSm

                // Wallpaper navigation row (opens Wallpaper subpage)
                PondListRow {
                    width: parent.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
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
                            source: Qt.resolvedUrl("../PondShared/assets/brightness.svg")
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
                                source: Qt.resolvedUrl("../PondShared/assets/check.svg")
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
                                source: Qt.resolvedUrl("../PondShared/assets/appearance/add-wallpaper.svg")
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
                                    source: Qt.resolvedUrl("../PondShared/assets/check.svg")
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
            implicitWidth: win.style.modalWidth
            implicitHeight: Math.min(82 + sysCol.implicitHeight + win.style.modalContentPadding, Math.max(240, win.height - 70))
            scale: Math.min(1, (win.width - 60) / implicitWidth)

            readonly property var shortcuts: [
                { title: "Display Settings", uri: "ms-settings:display" },
                { title: "Sound Settings", uri: "ms-settings:sound" },
                { title: "Network & Internet", uri: "ms-settings:network" },
                { title: "Time & Language", uri: "ms-settings:dateandtime" },
                { title: "Windows Update", uri: "ms-settings:windowsupdate" }
            ]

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

            Column {
                id: sysCol
                x: win.style.modalContentPadding
                y: 82
                width: sysModal.implicitWidth - win.style.modalContentPadding * 2
                spacing: win.style.spaceSm

                // Do Not Disturb row
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    clickable: false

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

                // Widgets subpage navigation row
                PondListRow {
                    width: sysCol.width
                    style: win.style
                    rowHeight: win.style.modalRowHeight
                    bordered: true
                    hoverFill: win.style.drawerRowHover
                    onClicked: win.activePage = "widgets"

                    Text {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Widgets"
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
                        width: sysCol.width
                        style: win.style
                        rowHeight: win.style.modalCompactRowHeight
                        bordered: true
                        hoverFill: win.style.drawerRowHover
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
                    source: cap.iconName !== "" ? Qt.resolvedUrl("../PondShared/assets/keys/" + cap.iconName + ".svg") : ""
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
                    iconSource: Qt.resolvedUrl("../PondShared/assets/wifi/close.svg")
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

    // Modal 5: Custom Widgets Manager Modal (standardized 30px margins, PondModalHeader, PondField, PondListRow, PondScrollBar)
    Component {
        id: widgetsModalComp

        Item {
            id: wgModal

            property string searchQuery: ""

            readonly property var allCustomWidgets: win.barController && ("customWidgetsList" in win.barController)
                ? (win.barController.customWidgetsList || [])
                : []
            readonly property var filteredWidgets: {
                const q = searchQuery.trim().toLowerCase()
                if (q.length === 0)
                    return allCustomWidgets
                return allCustomWidgets.filter(it =>
                    (it.title || "").toLowerCase().indexOf(q) >= 0 ||
                    (it.name || "").toLowerCase().indexOf(q) >= 0
                )
            }

            implicitWidth: win.style.modalWidth
            implicitHeight: Math.min(620, Math.max(320, win.height - 70))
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
                title: "Widgets"

                PondButton {
                    style: win.style
                    variant: "compact"
                    text: "Refresh"
                    onClicked: {
                        if (win.barController && "refreshCustomWidgets" in win.barController)
                            win.barController.refreshCustomWidgets()
                    }
                }
            }

            // Shared PondField search bar (matches Keybinds modal geometry)
            PondField {
                id: wgSearchField
                x: win.style.modalContentPadding
                y: 82
                width: wgModal.width - win.style.modalContentPadding * 2
                style: win.style
                showSearchIcon: true
                clearable: true
                placeholderText: "Search custom widgets"
                onTextChanged: wgModal.searchQuery = text
                onCleared: wgSearchField.focusEditor()
            }

            ListView {
                id: wgList
                x: win.style.modalContentPadding
                y: 138
                width: wgModal.width - win.style.modalContentPadding * 2
                height: wgModal.height - 158
                clip: true
                spacing: win.style.spaceSm
                boundsBehavior: Flickable.StopAtBounds
                model: wgModal.filteredWidgets
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                delegate: PondListRow {
                    id: wgRow
                    required property var modelData

                    width: wgList.width
                    style: win.style
                    rowHeight: 56
                    bordered: true
                    clickable: false

                    Column {
                        x: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 96
                        spacing: 2

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: wgRow.modelData.title || wgRow.modelData.name
                            color: win.style.text
                            font.family: win.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: win.style.fontSubhead
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: wgRow.modelData.inConfig
                                ? `${wgRow.modelData.name} \u00B7 ${wgRow.modelData.slot} slot`
                                : `${wgRow.modelData.name} \u00B7 Add to sidebar config`
                            color: win.style.text
                            opacity: 0.55
                            font.family: win.style.bodyFontFamily
                            font.pixelSize: win.style.fontSmall
                        }
                    }

                    PondToggle {
                        anchors.right: parent.right
                        anchors.rightMargin: win.style.modalRowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        style: win.style
                        checked: !!wgRow.modelData.enabled
                        onToggled: nextState => {
                            if (win.barController && "setCustomWidgetEnabled" in win.barController)
                                win.barController.setCustomWidgetEnabled(wgRow.modelData.name, nextState)
                        }
                    }
                }
            }

            PondScrollBar {
                style: win.style
                flickable: wgList
            }

            Text {
                anchors.centerIn: wgList
                visible: wgModal.filteredWidgets.length === 0
                text: wgModal.allCustomWidgets.length === 0
                    ? "No custom widgets found."
                    : "No matching custom widgets."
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

                PondButton {
                    style: win.style
                    variant: "compact"
                    text: availableUpdates.checking ? "Checking..." : "Refresh"
                    iconSource: Qt.resolvedUrl("../PondShared/assets/weather/refresh.svg")
                    iconSize: 13
                    enabled: !availableUpdates.checking
                    onClicked: availableUpdates.check("")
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
                        border.width: 1
                        border.color: active ? Qt.alpha(win.style.accent, 0.50) : win.style.outline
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

            // Optional restart & error notices
            Column {
                id: statusBanners
                x: win.style.modalContentPadding
                y: 118
                width: upModal.width - win.style.modalContentPadding * 2
                spacing: win.style.spaceSm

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
                            source: Qt.resolvedUrl("../PondShared/assets/updates/restart.svg")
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
                            source: Qt.resolvedUrl("../PondShared/assets/check.svg")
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
                        ? Qt.resolvedUrl("../PondShared/assets/weather/refresh.svg")
                        : (availableUpdates.restartRequired
                            ? Qt.resolvedUrl("../PondShared/assets/updates/restart.svg")
                            : Qt.resolvedUrl("../PondShared/assets/updates/complete.svg"))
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

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../PondShared"

// PondOS QuickBar card:
// - 3 quick-action buttons: Microphone mute toggle, Do Not Disturb toggle, and Pomodoro timer
// - Left-click Pomodoro to open the Pomodoro settings & control popup
// - Right-click Pomodoro to quick-toggle Start/Pause
Item {
    id: pondQuickBar

    component Settings: QtObject {
        required property Theme theme
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property int workDuration: 25
        property int breakDuration: 5
        property int longBreakDuration: 15
        property int longBreakInterval: 4
        property bool autoStartBreaks: true
        property bool autoStartWork: true
        property bool soundNotification: true
        property bool showNotification: true
        property int sessionTarget: 0
        property bool hideOnBreak: false
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondQuickBar.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondQuickBar.theme
        overrideName: ("activePondTheme" in pondQuickBar.bar) ? pondQuickBar.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    NotificationCenter {
        id: dndCenter
        Component.onCompleted: dndCenter.refresh()
    }
    DoNotDisturb { id: dndFallback }

    readonly property bool dndEnabled: dndCenter.doNotDisturbAvailable
        ? dndCenter.doNotDisturb
        : (dndFallback.status === "priority" || dndFallback.status === "alarms")

    function toggleDnd() {
        if (dndCenter.doNotDisturbAvailable) {
            dndCenter.setDoNotDisturb(!dndCenter.doNotDisturb)
            Qt.callLater(() => dndCenter.refresh())
        } else {
            dndFallback.toggle("priority")
        }
    }

    // Pomodoro state & YASB 3.0 settings
    property int workDuration: settings.workDuration
    property int breakDuration: settings.breakDuration
    property int longBreakDuration: settings.longBreakDuration
    property int longBreakInterval: settings.longBreakInterval
    property bool autoStartBreaks: settings.autoStartBreaks
    property bool autoStartWork: settings.autoStartWork
    property bool soundNotification: settings.soundNotification
    property bool showNotification: settings.showNotification
    property int sessionTarget: settings.sessionTarget
    property bool hideOnBreak: settings.hideOnBreak

    property string pomodoroPhase: "work" // "work" | "break" | "long_break"
    property bool pomodoroRunning: false
    property int completedSessions: 0
    property int pomodoroSeconds: workDuration * 60
    property var pomoPopup: null

    readonly property bool isBreakPhase: pomodoroPhase !== "work"
    readonly property int currentPhaseDuration: pomodoroPhase === "work"
        ? workDuration * 60
        : (pomodoroPhase === "long_break" ? longBreakDuration * 60 : breakDuration * 60)
    readonly property bool pomodoroActive: pomodoroRunning || pomodoroSeconds !== currentPhaseDuration || isBreakPhase
    readonly property string phaseLabel: pomodoroPhase === "work"
        ? "Focus Session"
        : (pomodoroPhase === "long_break" ? "Long Break" : "Short Break")
    readonly property string phaseLabelShort: pomodoroPhase === "work"
        ? "Work"
        : (pomodoroPhase === "long_break" ? "Long Break" : "Short Break")

    function formatTime(sec: int): string {
        const m = Math.floor(sec / 60)
        const s = sec % 60
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    }

    function togglePomodoro() {
        pomodoroRunning = !pomodoroRunning
    }

    function resetCurrentPhase() {
        pomodoroRunning = false
        pomodoroSeconds = currentPhaseDuration
    }

    function advancePhase(fromCompletion: bool) {
        if (pomodoroPhase === "work") {
            if (fromCompletion)
                completedSessions += 1
            const useLong = longBreakInterval > 0 && completedSessions > 0 && (completedSessions % longBreakInterval === 0)
            pomodoroPhase = useLong ? "long_break" : "break"
            pomodoroSeconds = (useLong ? longBreakDuration : breakDuration) * 60
            pomodoroRunning = fromCompletion ? autoStartBreaks : false
        } else {
            pomodoroPhase = "work"
            pomodoroSeconds = workDuration * 60
            pomodoroRunning = fromCompletion ? autoStartWork : false
        }
    }

    function adjustSetting(key: string, delta: int, minVal: int, maxVal: int) {
        const next = Math.max(minVal, Math.min(maxVal, pondQuickBar[key] + delta))
        pondQuickBar[key] = next
        if (!pomodoroRunning) {
            if (key === "workDuration" && pomodoroPhase === "work")
                pomodoroSeconds = next * 60
            else if (key === "breakDuration" && pomodoroPhase === "break")
                pomodoroSeconds = next * 60
            else if (key === "longBreakDuration" && pomodoroPhase === "long_break")
                pomodoroSeconds = next * 60
        }
    }

    function placePopup(pop: var) {
        const start = mapToGlobal(0, 0)
        const screen = pondQuickBar.Screen
        const barWin = pondQuickBar.Window.window
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - pop.width - settings.popupGap
            : start.x + cardWidth + settings.popupGap
        const minTop = screen.virtualY + margin
        const maxBottom = Math.min(
            screen.virtualY + screen.desktopAvailableHeight - margin,
            barWin ? (barWin.y + barWin.height) : (screen.virtualY + screen.desktopAvailableHeight - margin)
        )
        const targetY = Math.max(minTop, Math.min(start.y + pondQuickBar.height - pop.height, maxBottom - pop.height))
        pop.x = Math.round(px)
        pop.y = Math.round(targetY)
    }

    function ensurePomoPopup() {
        if (pomoPopup)
            return pomoPopup
        const comp = Qt.createComponent(Qt.resolvedUrl("PomodoroPopup.qml?rev=20261208_01"))
        if (comp.status !== Component.Ready) {
            console.warn("PomodoroPopup load error:", comp.errorString())
            return null
        }
        pomoPopup = comp.createObject(pondQuickBar, {
            anchor: pondQuickBar,
            theme: pondQuickBar.theme,
            font: pondQuickBar.theme.popup.font,
            style: pondQuickBar.style,
            quickBar: pondQuickBar,
            openDuration: pondQuickBar.settings.popupOpenDuration,
            closeDuration: pondQuickBar.settings.popupCloseDuration
        })
        return pomoPopup
    }

    function togglePomoPopup() {
        const pop = ensurePomoPopup()
        if (!pop)
            return
        if (pop.visible) {
            pop.close()
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "pomodoro"
        pop.openStack()
        placePopup(pop)
        Qt.callLater(() => {
            if (pop.visible)
                placePopup(pop)
        })
    }

    Component.onCompleted: ensurePomoPopup()
    Component.onDestruction: {
        if (pomoPopup) {
            pomoPopup.hide()
            pomoPopup.destroy()
            pomoPopup = null
        }
    }

    readonly property bool showPomoDrawer: !collapsed && pomodoroActive
    property real expandedHeight: showPomoDrawer ? 80 : 48
    Behavior on expandedHeight {
        enabled: pondQuickBar.collapseProgress <= 0.001
        NumberAnimation { duration: pondQuickBar.style.expandDuration; easing.type: Easing.OutCubic }
    }
    readonly property real targetHeight: style.lerp(expandedHeight, 132, heightProgress)

    implicitWidth: cardWidth
    implicitHeight: targetHeight
    width: implicitWidth
    height: targetHeight

    AudioInput {
        id: mic
    }

    Timer {
        id: pomoTimer
        interval: 1000
        running: pondQuickBar.pomodoroRunning
        repeat: true
        onTriggered: {
            if (pondQuickBar.pomodoroSeconds > 0) {
                pondQuickBar.pomodoroSeconds -= 1
            } else {
                pondQuickBar.advancePhase(true)
            }
        }
    }

    PondCard {
        id: card
        x: 0
        y: 0
        width: pondQuickBar.cardWidth
        height: parent.height
        style: pondQuickBar.style
        collapseWidthProgress: pondQuickBar.widthProgress

        readonly property real outerCorner: Math.max(pondQuickBar.style.radiusXs, card.radius - 4)

        component QuickSvgIcon: PondIcon {
            required property string asset
            style: pondQuickBar.style
            source: Qt.resolvedUrl("assets/" + asset)
            size: 14
            tintColor: pondQuickBar.style.sidebarForeground
            forceTint: true
        }

        // Top Pomodoro timer banner (expands card upward when Pomodoro is active)
        Rectangle {
            id: pomoDrawer
            x: 4
            y: 4
            width: Math.max(0, card.width - 8)
            height: Math.max(0, card.height - 50)
            topLeftRadius: card.outerCorner
            topRightRadius: card.outerCorner
            bottomLeftRadius: 4
            bottomRightRadius: 4
            color: pondQuickBar.style.inlineFill
            antialiasing: true
            readonly property real reveal: pondQuickBar.style.clamp01((card.height - 52) / 24)
            opacity: reveal * (1.0 - Math.min(1.0, pondQuickBar.collapseProgress * 2.0))
            visible: opacity > 0.01

            Row {
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: pondQuickBar.pomodoroRunning
                        ? pondQuickBar.style.accent
                        : pondQuickBar.style.sidebarForeground
                    opacity: pondQuickBar.pomodoroRunning ? 1.0 : 0.45
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 16
                    verticalAlignment: Text.AlignVCenter
                    text: pondQuickBar.phaseLabelShort
                    font.family: pondQuickBar.style.bodyFontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: pondQuickBar.style.sidebarForeground
                    opacity: 0.72
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 16
                    verticalAlignment: Text.AlignVCenter
                    text: pondQuickBar.formatTime(pondQuickBar.pomodoroSeconds)
                    font.family: pondQuickBar.style.monoFontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: pondQuickBar.pomodoroRunning
                        ? pondQuickBar.style.accent
                        : pondQuickBar.style.sidebarForeground
                }
            }
        }

        // Expanded: 3 equal buttons anchored at bottom with 4px card padding (matching PondControls)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            spacing: 2
            visible: !pondQuickBar.collapsed
            opacity: 1.0 - Math.min(1.0, pondQuickBar.collapseProgress * 1.8)

            // 1. Microphone toggle
            Rectangle {
                width: 48
                height: 40
                topLeftRadius: card.outerCorner
                bottomLeftRadius: card.outerCorner
                topRightRadius: 4
                bottomRightRadius: 4
                color: mic.muted
                    ? pondQuickBar.style.sidebarButtonSelected
                    : (micMouse.containsMouse ? pondQuickBar.style.sidebarButtonHover : pondQuickBar.style.sidebarButtonRest)

                Behavior on color {
                    ColorAnimation { duration: pondQuickBar.style.controlDuration; easing.type: Easing.OutCubic }
                }

                QuickSvgIcon {
                    anchors.centerIn: parent
                    asset: mic.muted ? "mic-mute.svg" : "mic.svg"
                    tintColor: mic.muted ? pondQuickBar.style.accent : pondQuickBar.style.sidebarForeground
                    opacity: !mic.available ? 0.35
                        : (mic.muted || micMouse.containsMouse || pondQuickBar.style.translucent ? 1.0 : 0.6)
                }

                MouseArea {
                    id: micMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (mic.available)
                            mic.setMuted(!mic.muted)
                    }
                }
            }

            // 2. Do Not Disturb toggle
            Rectangle {
                width: 48
                height: 40
                radius: 4
                color: pondQuickBar.dndEnabled
                    ? pondQuickBar.style.sidebarButtonSelected
                    : (dndMouse.containsMouse ? pondQuickBar.style.sidebarButtonHover : pondQuickBar.style.sidebarButtonRest)

                Behavior on color {
                    ColorAnimation { duration: pondQuickBar.style.controlDuration; easing.type: Easing.OutCubic }
                }

                QuickSvgIcon {
                    anchors.centerIn: parent
                    asset: pondQuickBar.dndEnabled ? "dnd-active.svg" : "dnd.svg"
                    tintColor: pondQuickBar.dndEnabled ? pondQuickBar.style.accent : pondQuickBar.style.sidebarForeground
                    opacity: pondQuickBar.dndEnabled || dndMouse.containsMouse || pondQuickBar.style.translucent ? 1.0 : 0.6
                }

                MouseArea {
                    id: dndMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pondQuickBar.toggleDnd()
                }
            }

            // 3. Pomodoro button (Left-click: settings/control popup, Right-click: quick Start/Pause)
            Rectangle {
                readonly property bool pomoPopupOpen: pondQuickBar.pomoPopup !== null && pondQuickBar.pomoPopup.visible

                width: 48
                height: 40
                topLeftRadius: 4
                bottomLeftRadius: 4
                topRightRadius: card.outerCorner
                bottomRightRadius: card.outerCorner
                visible: !(pondQuickBar.hideOnBreak && pondQuickBar.isBreakPhase && pondQuickBar.pomodoroRunning)
                color: pomoPopupOpen
                    ? pondQuickBar.style.sidebarButtonSelected
                    : (pomoMouse.containsMouse ? pondQuickBar.style.sidebarButtonHover : pondQuickBar.style.sidebarButtonRest)

                Behavior on color {
                    ColorAnimation { duration: pondQuickBar.style.controlDuration; easing.type: Easing.OutCubic }
                }

                QuickSvgIcon {
                    anchors.centerIn: parent
                    asset: "pomodoro.svg"
                    size: 14
                    tintColor: pondQuickBar.pomodoroRunning
                        ? pondQuickBar.style.accent
                        : pondQuickBar.style.sidebarForeground
                    opacity: (pondQuickBar.pomodoroRunning || (pondQuickBar.pomoPopup !== null && pondQuickBar.pomoPopup.visible) || pomoMouse.containsMouse || pondQuickBar.style.translucent) ? 1.0 : 0.6
                }

                MouseArea {
                    id: pomoMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton)
                            pondQuickBar.togglePomodoro()
                        else
                            pondQuickBar.togglePomoPopup()
                    }
                }
            }
        }

        // Collapsed: 3 vertical buttons (Mic, DND, Pomodoro) matching PondControls
        Column {
            anchors.centerIn: parent
            spacing: 2
            visible: pondQuickBar.collapsed

            // 1. Microphone toggle
            Rectangle {
                width: 40
                height: 40
                topLeftRadius: card.outerCorner
                topRightRadius: card.outerCorner
                bottomLeftRadius: 4
                bottomRightRadius: 4
                color: mic.muted
                    ? pondQuickBar.style.sidebarButtonSelected
                    : (cMicMouse.containsMouse ? pondQuickBar.style.sidebarButtonHover : pondQuickBar.style.sidebarButtonRest)

                Behavior on color {
                    ColorAnimation { duration: pondQuickBar.style.controlDuration; easing.type: Easing.OutCubic }
                }

                QuickSvgIcon {
                    anchors.centerIn: parent
                    asset: mic.muted ? "mic-mute.svg" : "mic.svg"
                    tintColor: mic.muted ? pondQuickBar.style.accent : pondQuickBar.style.sidebarForeground
                    opacity: !mic.available ? 0.35
                        : (mic.muted || cMicMouse.containsMouse || pondQuickBar.style.translucent ? 1.0 : 0.6)
                }

                MouseArea {
                    id: cMicMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (mic.available)
                            mic.setMuted(!mic.muted)
                    }
                }
            }

            // 2. Do Not Disturb toggle
            Rectangle {
                width: 40
                height: 40
                radius: 4
                color: pondQuickBar.dndEnabled
                    ? pondQuickBar.style.sidebarButtonSelected
                    : (cDndMouse.containsMouse ? pondQuickBar.style.sidebarButtonHover : pondQuickBar.style.sidebarButtonRest)

                Behavior on color {
                    ColorAnimation { duration: pondQuickBar.style.controlDuration; easing.type: Easing.OutCubic }
                }

                QuickSvgIcon {
                    anchors.centerIn: parent
                    asset: pondQuickBar.dndEnabled ? "dnd-active.svg" : "dnd.svg"
                    tintColor: pondQuickBar.dndEnabled ? pondQuickBar.style.accent : pondQuickBar.style.sidebarForeground
                    opacity: pondQuickBar.dndEnabled || cDndMouse.containsMouse || pondQuickBar.style.translucent ? 1.0 : 0.6
                }

                MouseArea {
                    id: cDndMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pondQuickBar.toggleDnd()
                }
            }

            // 3. Pomodoro button (Left-click: popup, Right-click: Start/Pause)
            Rectangle {
                id: cPomoBtn
                readonly property bool pomoPopupOpen: pondQuickBar.pomoPopup !== null && pondQuickBar.pomoPopup.visible

                width: 40
                height: 40
                topLeftRadius: 4
                topRightRadius: 4
                bottomLeftRadius: card.outerCorner
                bottomRightRadius: card.outerCorner
                color: pomoPopupOpen
                    ? pondQuickBar.style.sidebarButtonSelected
                    : (cPomoMouse.containsMouse ? pondQuickBar.style.sidebarButtonHover : pondQuickBar.style.sidebarButtonRest)

                Behavior on color {
                    ColorAnimation { duration: pondQuickBar.style.controlDuration; easing.type: Easing.OutCubic }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 1
                    visible: pondQuickBar.pomodoroActive

                    QuickSvgIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        asset: "pomodoro.svg"
                        size: 11
                        tintColor: pondQuickBar.pomodoroRunning ? pondQuickBar.style.accent : pondQuickBar.style.sidebarForeground
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: pondQuickBar.formatTime(pondQuickBar.pomodoroSeconds)
                        font.family: pondQuickBar.style.monoFontFamily
                        font.pixelSize: pondQuickBar.style.fontMicro
                        font.weight: Font.DemiBold
                        color: pondQuickBar.pomodoroRunning ? pondQuickBar.style.accent : pondQuickBar.style.sidebarForeground
                    }
                }

                QuickSvgIcon {
                    anchors.centerIn: parent
                    visible: !pondQuickBar.pomodoroActive
                    asset: "pomodoro.svg"
                    size: 14
                    tintColor: pondQuickBar.style.sidebarForeground
                    opacity: (cPomoBtn.pomoPopupOpen || cPomoMouse.containsMouse || pondQuickBar.style.translucent) ? 1.0 : 0.6
                }

                MouseArea {
                    id: cPomoMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton)
                            pondQuickBar.togglePomodoro()
                        else
                            pondQuickBar.togglePomoPopup()
                    }
                }
            }
        }
    }

    Connections {
        target: pondQuickBar.pomoPopup
        function onHeightChanged() {
            if (pondQuickBar.pomoPopup && pondQuickBar.pomoPopup.visible)
                pondQuickBar.placePopup(pondQuickBar.pomoPopup)
        }
        function onVisibleChanged() {
            if (pondQuickBar.pomoPopup && pondQuickBar.pomoPopup.visible)
                pondQuickBar.placePopup(pondQuickBar.pomoPopup)
            else if (pondQuickBar.pomoPopup && !pondQuickBar.pomoPopup.visible && "activePopup" in pondQuickBar.bar && pondQuickBar.bar.activePopup === "pomodoro")
                pondQuickBar.bar.activePopup = ""
        }
    }
}

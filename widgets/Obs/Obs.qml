pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS OBS Studio widget:
// - Displays live OBS WebSocket status, active scene, and quick Record / Stream buttons
// - Adapts cleanly between expanded (156px) and collapsed (48px) sidebar modes
// - Click header/card to open ObsPopup (Record, Pause, Stream, Virtual Cam, Studio Mode, WebSocket settings)
Item {
    id: pondObs

    component Settings: QtObject {
        required property Theme theme
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property string host: "localhost"
        property int port: 4455
        property string password: ""
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondObs.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondObs.theme
        overrideName: ("activePondTheme" in pondObs.bar) ? pondObs.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    DataFolder {
        id: dataFolder
    }

    readonly property string configFile: dataFolder.file("obs.json")
    property string wsHost: settings.host
    property int wsPort: settings.port
    property string wsPassword: settings.password

    function loadSavedConfig() {
        const raw = FileStore.read(configFile)
        if (!raw || raw.trim().length === 0)
            return
        try {
            const parsed = JSON.parse(raw)
            if (parsed && typeof parsed === "object") {
                if (typeof parsed.host === "string" && parsed.host.trim().length > 0)
                    wsHost = parsed.host.trim()
                const p = Number(parsed.port)
                if (Number.isFinite(p) && p >= 1 && p <= 65535)
                    wsPort = Math.round(p)
                if (typeof parsed.password === "string")
                    wsPassword = parsed.password
            }
        } catch (e) {}
    }

    function saveWsConfig(nextHost: string, nextPort: int, nextPassword: string) {
        const h = (nextHost || "").trim() || "localhost"
        const p = Math.max(1, Math.min(65535, Math.round(nextPort || 4455)))
        const pw = nextPassword || ""
        wsHost = h
        wsPort = p
        wsPassword = pw
        FileStore.write(configFile, JSON.stringify({ host: h, port: p, password: pw }, null, 2))
    }

    ObsStudio {
        id: obs
        host: pondObs.wsHost
        port: pondObs.wsPort
        password: pondObs.wsPassword
    }

    readonly property bool isConnected: obs.connected
    readonly property bool recActive: isConnected && !!(obs.recording && obs.recording.active)
    readonly property bool recPaused: recActive && !!(obs.recording && obs.recording.paused)
    readonly property bool streamActive: isConnected && !!(obs.streaming && obs.streaming.active)
    readonly property bool streamReconnecting: streamActive && !!(obs.streaming && obs.streaming.reconnecting)
    readonly property bool vcamActive: isConnected && !!obs.virtualCam
    readonly property bool studioActive: isConnected && !!obs.studioMode
    readonly property string sceneName: isConnected ? (obs.scene || "OBS Studio") : ""

    readonly property color statusColor: recActive
        ? (recPaused ? style.lowAmber : style.recRed)
        : streamActive ? style.accent
        : isConnected ? style.chargeGreen
        : style.sidebarForeground

    readonly property string statusText: recActive
        ? (recPaused ? "PAUSED" : "REC")
        : streamActive ? (streamReconnecting ? "RECONN" : "LIVE")
        : isConnected ? "OBS" : "OBS"

    function formatDuration(ms: int): string {
        const totalSec = Math.max(0, Math.floor((ms || 0) / 1000))
        const h = Math.floor(totalSec / 3600)
        const m = Math.floor((totalSec % 3600) / 60)
        const s = totalSec % 60
        const mm = (m < 10 ? "0" : "") + m
        const ss = (s < 10 ? "0" : "") + s
        return h > 0 ? `${h}:${mm}:${ss}` : `${mm}:${ss}`
    }

    readonly property string rightStatusText: {
        if (recActive)
            return formatDuration(obs.recording.duration)
        if (streamActive)
            return formatDuration(obs.streaming.duration)
        if (isConnected)
            return "Ready"
        return obs.error ? "Auth err" : "Offline"
    }

    property var obsPopup: null

    function placePopup(pop: var) {
        const start = mapToGlobal(0, 0)
        const screen = pondObs.Screen
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - pop.width - settings.popupGap
            : start.x + cardWidth + settings.popupGap
        let py = start.y - 22
        py = Math.max(screen.virtualY + margin, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - pop.height - margin))
        pop.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - pop.width - margin)))
        pop.y = Math.round(py)
    }

    function ensureObsPopup() {
        if (obsPopup)
            return obsPopup
        const comp = Qt.createComponent(Qt.resolvedUrl("ObsPopup.qml"))
        if (comp.status !== Component.Ready) {
            console.warn("ObsPopup load error:", comp.errorString())
            return null
        }
        obsPopup = comp.createObject(pondObs, {
            anchor: pondObs,
            theme: pondObs.theme,
            font: pondObs.theme.popup.font,
            style: pondObs.style,
            obsWidget: pondObs,
            obs: obs,
            openDuration: pondObs.settings.popupOpenDuration,
            closeDuration: pondObs.settings.popupCloseDuration
        })
        return obsPopup
    }

    function togglePopup() {
        const pop = ensureObsPopup()
        if (!pop)
            return
        if (pop.visible) {
            pop.close()
            if ("activePopup" in bar && bar.activePopup === "obs")
                bar.activePopup = ""
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "obs"
        pop.openStack()
        placePopup(pop)
        Qt.callLater(() => {
            if (pop.visible)
                placePopup(pop)
        })
    }

    property real expandedHeight: isConnected ? 92 : 48
    Behavior on expandedHeight {
        enabled: pondObs.collapseProgress <= 0.001
        NumberAnimation { duration: pondObs.style.expandDuration; easing.type: Easing.OutCubic }
    }
    readonly property real targetHeight: style.lerp(expandedHeight, recActive ? 56 : 48, heightProgress)

    implicitWidth: cardWidth
    implicitHeight: targetHeight
    width: implicitWidth
    height: implicitHeight

    Component.onCompleted: {
        loadSavedConfig()
        ensureObsPopup()
    }
    Component.onDestruction: {
        if (obsPopup) {
            obsPopup.hide()
            obsPopup.destroy()
            obsPopup = null
        }
    }

    Connections {
        target: pondObs.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in pondObs.bar && pondObs.bar.activePopup !== "obs" && pondObs.obsPopup && pondObs.obsPopup.visible)
                pondObs.obsPopup.close()
        }
        function onHotkeyToggleRequested(actionId) {
            if (actionId === "obs")
                pondObs.togglePopup()
            else if (actionId === "obsRecord")
                obs.toggleRecord()
            else if (actionId === "obsStream")
                obs.toggleStream()
        }
    }

    Connections {
        target: pondObs.Window.window
        function onVisibleChanged() {
            if (!pondObs.Window.window?.visible && pondObs.obsPopup)
                pondObs.obsPopup.hide()
        }
        function onXChanged() { if (pondObs.obsPopup && pondObs.obsPopup.visible) pondObs.placePopup(pondObs.obsPopup) }
        function onYChanged() { if (pondObs.obsPopup && pondObs.obsPopup.visible) pondObs.placePopup(pondObs.obsPopup) }
    }

    Connections {
        target: pondObs.obsPopup
        function onHeightChanged() {
            if (pondObs.obsPopup && pondObs.obsPopup.visible)
                pondObs.placePopup(pondObs.obsPopup)
        }
        function onVisibleChanged() {
            if (pondObs.obsPopup && pondObs.obsPopup.visible)
                pondObs.placePopup(pondObs.obsPopup)
            else if (pondObs.obsPopup && !pondObs.obsPopup.visible && "activePopup" in pondObs.bar && pondObs.bar.activePopup === "obs")
                pondObs.bar.activePopup = ""
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondObs.cardWidth
        height: parent.height
        style: pondObs.style
        collapseWidthProgress: pondObs.widthProgress
        interactiveHover: !pondObs.isConnected

        readonly property real outerCorner: Math.max(pondObs.style.radiusXs, card.radius - 4)

        // Expanded layout (156px)
        Item {
            anchors.fill: parent
            opacity: 1.0 - pondObs.style.ramp(pondObs.collapseProgress, 0.24, 0.56)
            visible: opacity > 0.001

            // Top info/status area (clickable to open OBS popup)
            Item {
                x: 4
                y: 4
                width: Math.max(0, card.width - 8)
                height: pondObs.isConnected ? 42 : 40

                Rectangle {
                    anchors.fill: parent
                    topLeftRadius: card.outerCorner
                    topRightRadius: card.outerCorner
                    bottomLeftRadius: pondObs.isConnected ? pondObs.style.radiusXs : card.outerCorner
                    bottomRightRadius: pondObs.isConnected ? pondObs.style.radiusXs : card.outerCorner
                    color: pondObs.isConnected && headerMouse.containsMouse
                        ? pondObs.style.sidebarButtonHover
                        : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: pondObs.style.controlDuration; easing.type: Easing.OutCubic }
                    }
                }

                // Status dot + label + timer/status
                Row {
                    x: pondObs.style.spaceSm
                    y: pondObs.isConnected ? 6 : 12
                    width: parent.width - pondObs.style.spaceSm * 2
                    spacing: 6

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: pondObs.statusColor
                        opacity: pondObs.isConnected ? 1.0 : 0.35
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: pondObs.statusText
                        font.family: pondObs.style.bodyFontFamily
                        font.pixelSize: pondObs.style.fontBody
                        font.weight: Font.Medium
                        color: pondObs.recActive ? pondObs.statusColor : pondObs.style.sidebarForeground
                    }

                    Item {
                        width: Math.max(0, parent.width - 56 - rightLabel.implicitWidth)
                        height: 1
                    }
                }

                Text {
                    id: rightLabel
                    anchors.right: parent.right
                    anchors.rightMargin: pondObs.style.spaceSm
                    y: pondObs.isConnected ? 6 : 12
                    text: pondObs.rightStatusText
                    font.family: (pondObs.recActive || pondObs.streamActive) ? pondObs.style.monoFontFamily : pondObs.style.bodyFontFamily
                    font.pixelSize: pondObs.style.fontCaption
                    font.weight: (pondObs.recActive || pondObs.streamActive) ? Font.DemiBold : Font.Normal
                    color: pondObs.recActive ? pondObs.statusColor
                        : pondObs.streamActive ? pondObs.style.accent
                        : pondObs.style.sidebarForeground
                    opacity: (pondObs.recActive || pondObs.streamActive) ? 1.0 : 0.55
                }

                Text {
                    visible: pondObs.isConnected
                    x: pondObs.style.spaceSm
                    y: 23
                    width: parent.width - pondObs.style.spaceSm * 2
                    elide: Text.ElideRight
                    text: pondObs.sceneName
                    font.family: pondObs.style.bodyFontFamily
                    font.pixelSize: pondObs.style.fontSmall
                    color: pondObs.style.sidebarForeground
                    opacity: 0.55
                }

                MouseArea {
                    id: headerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pondObs.togglePopup()
                }
            }

            // Bottom quick-action buttons when connected (Record & Stream)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                spacing: 2
                visible: pondObs.isConnected

                // 1. Record toggle
                Rectangle {
                    width: 73
                    height: 40
                    topLeftRadius: pondObs.style.radiusXs
                    topRightRadius: pondObs.style.radiusXs
                    bottomLeftRadius: card.outerCorner
                    bottomRightRadius: pondObs.style.radiusXs
                    color: pondObs.recActive
                        ? pondObs.style.sidebarButtonSelected
                        : (recMouse.containsMouse ? pondObs.style.sidebarButtonHover : pondObs.style.sidebarButtonRest)

                    Behavior on color {
                        ColorAnimation { duration: pondObs.style.controlDuration; easing.type: Easing.OutCubic }
                    }

                    PondIcon {
                        anchors.centerIn: parent
                        style: pondObs.style
                        size: 15
                        forceTint: true
                        tintColor: pondObs.recActive
                            ? (pondObs.recPaused ? pondObs.style.lowAmber : pondObs.style.recRed)
                            : pondObs.style.sidebarForeground
                        opacity: pondObs.recActive || recMouse.containsMouse || pondObs.style.translucent ? 1.0 : 0.6
                        source: Qt.resolvedUrl(pondObs.recActive ? "../Shared/assets/obs/stop.svg" : "../Shared/assets/obs/record.svg")
                    }

                    MouseArea {
                        id: recMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton && pondObs.recActive)
                                obs.toggleRecordPause()
                            else
                                obs.toggleRecord()
                        }
                    }
                }

                // 2. Stream toggle
                Rectangle {
                    width: 73
                    height: 40
                    topLeftRadius: pondObs.style.radiusXs
                    topRightRadius: pondObs.style.radiusXs
                    bottomLeftRadius: pondObs.style.radiusXs
                    bottomRightRadius: card.outerCorner
                    color: pondObs.streamActive
                        ? pondObs.style.sidebarButtonSelected
                        : (streamMouse.containsMouse ? pondObs.style.sidebarButtonHover : pondObs.style.sidebarButtonRest)

                    Behavior on color {
                        ColorAnimation { duration: pondObs.style.controlDuration; easing.type: Easing.OutCubic }
                    }

                    PondIcon {
                        anchors.centerIn: parent
                        style: pondObs.style
                        size: 15
                        forceTint: true
                        tintColor: pondObs.streamActive ? pondObs.style.accent : pondObs.style.sidebarForeground
                        opacity: pondObs.streamActive || streamMouse.containsMouse || pondObs.style.translucent ? 1.0 : 0.6
                        source: Qt.resolvedUrl("../Shared/assets/obs/stream.svg")
                    }

                    MouseArea {
                        id: streamMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: obs.toggleStream()
                    }
                }
            }
        }

        // Collapsed layout (48px wide: normal icon button, or red record icon + timer when recording)
        Item {
            width: pondObs.style.cardCollapsedWidth
            height: parent.height
            opacity: pondObs.style.ramp(pondObs.collapseProgress, 0.56, 0.88)
            visible: opacity > 0.001

            Rectangle {
                x: 4
                y: 4
                width: 40
                height: Math.max(40, parent.height - 8)
                radius: card.outerCorner
                color: (pondObs.recActive || pondObs.streamActive || (pondObs.obsPopup && pondObs.obsPopup.visible))
                    ? pondObs.style.sidebarButtonSelected
                    : (cMouse.containsMouse ? pondObs.style.sidebarButtonHover : pondObs.style.sidebarButtonRest)

                Behavior on color {
                    ColorAnimation { duration: pondObs.style.controlDuration; easing.type: Easing.OutCubic }
                }

                // Concentric record icon (always shown in compact mode) + timer when recording
                Column {
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 18
                        height: 18
                        radius: 9
                        color: "transparent"
                        border.width: 2
                        border.color: pondObs.recActive
                            ? (pondObs.recPaused ? pondObs.style.lowAmber : pondObs.style.recRed)
                            : pondObs.streamActive ? pondObs.style.accent
                            : pondObs.style.sidebarForeground
                        opacity: pondObs.recActive || pondObs.streamActive || pondObs.isConnected || cMouse.containsMouse ? 1.0 : 0.5
                        antialiasing: true

                        Rectangle {
                            anchors.centerIn: parent
                            width: 8
                            height: 8
                            radius: 4
                            color: pondObs.recActive
                                ? (pondObs.recPaused ? pondObs.style.lowAmber : pondObs.style.recRed)
                                : pondObs.streamActive ? pondObs.style.accent
                                : pondObs.style.sidebarForeground
                            antialiasing: true
                        }
                    }

                    Text {
                        visible: pondObs.recActive
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: pondObs.recActive ? pondObs.formatDuration(obs.recording.duration) : "00:00"
                        color: pondObs.style.sidebarForeground
                        font.family: pondObs.style.monoFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: 9
                    }
                }

                // Small live indicator dot (streaming only)
                Rectangle {
                    visible: !pondObs.recActive && pondObs.streamActive
                    x: parent.width - 9
                    y: 5
                    width: 5
                    height: 5
                    radius: 2.5
                    color: pondObs.style.accent
                }

                MouseArea {
                    id: cMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton && pondObs.isConnected)
                            obs.toggleRecord()
                        else
                            pondObs.togglePopup()
                    }
                }
            }
        }
    }
}

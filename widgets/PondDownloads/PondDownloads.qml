pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../PondShared"

// PondOS Download & Update Status widget:
// - Appears ONLY when browser downloads (Chromium/Zen/Firefox), AB Download Manager, Microsoft Store, or system/Windows updates are active
// - Update row: "Updating" + 5-dot cross sequence (Top -> Right -> Bottom -> Left -> Center) -> "Update complete" + checkmark
// - Download rows: App icon + filename/source + live radial progress ring
Item {
    id: pondDl

    component Settings: QtObject {
        required property Theme theme
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondDl.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondDl.theme
        overrideName: ("activePondTheme" in pondDl.bar) ? pondDl.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    AvailableUpdates {
        id: availableUpdates
    }

    LaunchpadApps {
        id: appLibrary
    }

    property bool scriptWinUpdating: false
    property var activeDownloads: []
    property string updateBannerState: "idle" // "idle" | "updating" | "complete"
    property int dotPhase: 0

    readonly property bool yasbInstalling: (availableUpdates.sources || []).some(s => s && s.installing)
    readonly property bool anyUpdating: scriptWinUpdating || yasbInstalling

    onAnyUpdatingChanged: {
        if (anyUpdating) {
            completeHideTimer.stop()
            updateBannerState = "updating"
        } else if (updateBannerState === "updating") {
            updateBannerState = "complete"
            completeHideTimer.restart()
        }
    }

    Timer {
        id: completeHideTimer
        interval: 5500
        onTriggered: {
            if (!pondDl.anyUpdating)
                pondDl.updateBannerState = "idle"
        }
    }

    Timer {
        id: dotTimer
        interval: 500
        repeat: true
        running: pondDl.updateBannerState === "updating"
        onRunningChanged: {
            if (running)
                pondDl.dotPhase = 0
        }
        onTriggered: pondDl.dotPhase = (pondDl.dotPhase + 1) % 5
    }

    function scriptPath(): string {
        let p = Qt.resolvedUrl("monitor_downloads.py").toString()
        if (p.startsWith("file:///"))
            p = p.slice(8)
        else if (p.startsWith("file://"))
            p = p.slice(7)
        return decodeURIComponent(p).replace(/\//g, "\\")
    }

    function formatBytes(bytes: real): string {
        const b = Math.max(0, Number(bytes || 0))
        if (b >= 1073741824)
            return `${(b / 1073741824).toFixed(2)} GB`
        if (b >= 1048576)
            return `${(b / 1048576).toFixed(1)} MB`
        if (b >= 1024)
            return `${Math.round(b / 1024)} KB`
        return `${Math.round(b)} B`
    }

    function resolveAppIcon(appName: string): string {
        const apps = appLibrary.apps || []
        const rev = appLibrary.iconRevision
        const q = (appName || "").toLowerCase()
        if (!q)
            return ""
        const formatIcon = raw => {
            if (!raw)
                return ""
            return raw.startsWith("image://icon/") ? raw.replace(/\/\d+$/, "/" + rev) : raw
        }
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            if (!a || !a.icon)
                continue
            const nm = (a.name || "").toLowerCase()
            if (nm === q || nm.includes(q) || q.includes(nm))
                return formatIcon(a.icon)
        }
        return ""
    }

    Process {
        id: watchProc
        format: "jsonLines"
        encoding: "utf-8"
        command: ["python", pondDl.scriptPath(), "--watch"]
        onReceived: val => {
            if (!val || typeof val !== "object")
                return
            pondDl.scriptWinUpdating = !!val.windowsUpdating
            const list = []
            if (val.downloads && val.downloads.length > 0) {
                for (let i = 0; i < val.downloads.length; i++) {
                    const d = val.downloads[i]
                    if (!d)
                        continue
                    list.push({
                        id: String(d.id || i),
                        app: String(d.app || "Browser"),
                        name: String(d.name || d.app || "Download"),
                        path: String(d.path || ""),
                        received: Number(d.received || 0),
                        total: Number(d.total || 0),
                        progress: Number(d.progress !== undefined ? d.progress : -1),
                        done: !!d.done
                    })
                }
            }
            pondDl.activeDownloads = list
        }
        onFailed: err => {
            console.warn("PondDownloads monitor failed:", err, watchProc.errorOutput)
        }
    }

    Component.onCompleted: watchProc.run()
    Component.onDestruction: {
        if (watchProc.running)
            watchProc.kill()
    }

    readonly property bool showUpdateRow: updateBannerState !== "idle"
    readonly property bool shown: showUpdateRow || activeDownloads.length > 0
    property real expandedTargetHeight: shown ? (expandedCol.implicitHeight + style.cardPadding * 2) : 0
    property real collapsedTargetHeight: shown ? 48 : 0

    Behavior on expandedTargetHeight {
        enabled: pondDl.collapseProgress === 0
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    implicitWidth: cardWidth
    implicitHeight: shown ? Math.round(style.lerp(expandedTargetHeight, collapsedTargetHeight, heightProgress)) : 0
    width: implicitWidth
    height: implicitHeight
    visible: height > 0

    // 5-dot cross (+) loader matching pond-interface shell/updates/Indicator.qml
    // Sequence: Top (#cba6f7) -> Right (#ff9f67) -> Bottom (#94e2d5) -> Left (#ffdc67) -> Center (#b0ff4f)
    component FiveDotLoader: Item {
        id: fdl

        property int activeStep: 0

        implicitWidth: 16
        implicitHeight: 16
        width: 16
        height: 16

        readonly property var dotCoords: [
            { step: 0, x: 6,  y: 0,  accent: "#cba6f7" }, // Top
            { step: 1, x: 12, y: 6,  accent: "#ff9f67" }, // Right
            { step: 2, x: 6,  y: 12, accent: "#94e2d5" }, // Bottom
            { step: 3, x: 0,  y: 6,  accent: "#ffdc67" }, // Left
            { step: 4, x: 6,  y: 6,  accent: "#b0ff4f" }  // Center
        ]

        Repeater {
            model: fdl.dotCoords

            delegate: Rectangle {
                required property var modelData
                readonly property bool lit: fdl.activeStep === modelData.step

                x: modelData.x
                y: modelData.y
                width: 4
                height: 4
                radius: 2
                color: lit ? modelData.accent : Qt.alpha(pondDl.style.sidebarForeground, 0.20)
                antialiasing: true

                Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
            }
        }
    }

    // Radial progress ring (determinate 0..1 or indeterminate rotating arc)
    component RadialProgressRing: Item {
        id: rpr

        property real progress: -1
        property real ringSize: 18
        property real strokeWidth: 2.4

        implicitWidth: ringSize
        implicitHeight: ringSize
        width: ringSize
        height: ringSize

        readonly property bool indeterminate: progress < 0
        property real smoothProgress: indeterminate ? 0 : Math.max(0, Math.min(1, progress))

        Behavior on smoothProgress {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Shape {
            id: ringShape
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: rpr.strokeWidth
                strokeColor: Qt.alpha(pondDl.style.sidebarForeground, 0.20)
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: rpr.ringSize / 2
                    centerY: rpr.ringSize / 2
                    radiusX: (rpr.ringSize - rpr.strokeWidth) / 2
                    radiusY: (rpr.ringSize - rpr.strokeWidth) / 2
                    startAngle: -90
                    sweepAngle: 360
                }
            }

            ShapePath {
                strokeWidth: rpr.strokeWidth
                strokeColor: pondDl.style.sidebarForeground
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: rpr.ringSize / 2
                    centerY: rpr.ringSize / 2
                    radiusX: (rpr.ringSize - rpr.strokeWidth) / 2
                    radiusY: (rpr.ringSize - rpr.strokeWidth) / 2
                    startAngle: -90
                    sweepAngle: rpr.indeterminate ? 105 : Math.max(10, rpr.smoothProgress * 360)
                }
            }

            RotationAnimator on rotation {
                running: rpr.visible && rpr.indeterminate
                from: 0
                to: 360
                duration: 950
                loops: Animation.Infinite
                onRunningChanged: {
                    if (!running)
                        ringShape.rotation = 0
                }
            }
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondDl.cardWidth
        height: parent.height
        style: pondDl.style
        collapseWidthProgress: pondDl.widthProgress
        visible: pondDl.shown

        // Expanded mode (156px width)
        Column {
            id: expandedCol

            x: pondDl.style.cardPadding
            y: pondDl.style.cardPadding
            width: Math.max(0, card.width - pondDl.style.cardPadding * 2)
            spacing: 8
            visible: !pondDl.collapsed
            opacity: pondDl.collapseProgress < 0.56 ? 1 : 0

            // Row 1: Windows / Package Update status
            Item {
                width: parent.width
                height: 22
                visible: pondDl.showUpdateRow

                Text {
                    anchors.left: parent.left
                    anchors.right: updIndicator.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: pondDl.updateBannerState === "complete" ? "Update complete" : "Updating"
                    color: pondDl.style.sidebarForeground
                    font.family: pondDl.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: pondDl.style.fontBody
                }

                Item {
                    id: updIndicator
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18

                    FiveDotLoader {
                        anchors.centerIn: parent
                        visible: pondDl.updateBannerState === "updating"
                        activeStep: pondDl.dotPhase
                    }

                    PondIcon {
                        anchors.centerIn: parent
                        visible: pondDl.updateBannerState === "complete"
                        style: pondDl.style
                        size: 13
                        source: Qt.resolvedUrl("../PondShared/assets/updates/complete.svg")
                        tintColor: pondDl.style.sidebarForeground
                        tinted: true
                        forceTint: true
                    }
                }

                HoverHandler { id: updHover; cursorShape: Qt.PointingHandCursor }
                ToolTip.visible: updHover.hovered
                ToolTip.delay: 350
                ToolTip.text: pondDl.updateBannerState === "complete"
                    ? "Updates completed"
                    : "System / Windows update in progress"
                TapHandler {
                    onTapped: Qt.openUrlExternally("ms-settings:windowsupdate")
                }
            }

            // Browser download rows
            Repeater {
                model: pondDl.activeDownloads

                delegate: Item {
                    id: dlRow

                    required property var modelData
                    readonly property string appIconUrl: pondDl.resolveAppIcon(modelData.app)

                    width: expandedCol.width
                    height: 24

                    Item {
                        id: appIconBox
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18

                        Image {
                            anchors.fill: parent
                            visible: dlRow.appIconUrl !== ""
                            source: dlRow.appIconUrl
                            sourceSize: Qt.size(36, 36)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        PondIcon {
                            anchors.centerIn: parent
                            visible: dlRow.appIconUrl === ""
                            style: pondDl.style
                            size: 14
                            source: Qt.resolvedUrl("../PondShared/assets/updates/available.svg")
                            tintColor: pondDl.style.sidebarForeground
                            tinted: true
                            forceTint: true
                        }
                    }

                    Text {
                        anchors.left: appIconBox.right
                        anchors.leftMargin: 8
                        anchors.right: dlProgressBox.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: dlRow.modelData.name
                        color: pondDl.style.sidebarForeground
                        font.family: pondDl.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: pondDl.style.fontBody
                    }

                    Item {
                        id: dlProgressBox
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18

                        RadialProgressRing {
                            anchors.centerIn: parent
                            visible: !dlRow.modelData.done
                            progress: dlRow.modelData.progress
                            ringSize: 17
                            strokeWidth: 2.3
                        }

                        PondIcon {
                            anchors.centerIn: parent
                            visible: dlRow.modelData.done
                            style: pondDl.style
                            size: 13
                            source: Qt.resolvedUrl("../PondShared/assets/updates/complete.svg")
                            tintColor: pondDl.style.sidebarForeground
                            tinted: true
                            forceTint: true
                        }
                    }

                    HoverHandler { id: dlHover; cursorShape: Qt.PointingHandCursor }
                    ToolTip.visible: dlHover.hovered
                    ToolTip.delay: 300
                    ToolTip.text: {
                        const pct = dlRow.modelData.progress >= 0
                            ? `${Math.round(dlRow.modelData.progress * 100)}%`
                            : "Downloading"
                        const sizeText = dlRow.modelData.total > 0
                            ? `${pondDl.formatBytes(dlRow.modelData.received)} / ${pondDl.formatBytes(dlRow.modelData.total)} (${pct})`
                            : `${pondDl.formatBytes(dlRow.modelData.received)}`
                        return `${dlRow.modelData.app} \u2014 ${dlRow.modelData.name}\n${sizeText}`
                    }
                    TapHandler {
                        onTapped: {
                            const p = dlRow.modelData.path
                            if (p) {
                                const dir = p.replace(/[\\/][^\\/]+$/, "")
                                if (dir)
                                    Qt.openUrlExternally("file:///" + dir.replace(/\\/g, "/"))
                            }
                        }
                    }
                }
            }
        }

        // Compact mode (48px width): shows primary active indicator
        Item {
            anchors.fill: parent
            visible: pondDl.collapsed
            opacity: pondDl.collapseProgress >= 0.56 ? 1 : 0

            FiveDotLoader {
                anchors.centerIn: parent
                visible: pondDl.updateBannerState === "updating"
                activeStep: pondDl.dotPhase
            }

            RadialProgressRing {
                anchors.centerIn: parent
                visible: pondDl.updateBannerState !== "updating" && pondDl.activeDownloads.length > 0 && !pondDl.activeDownloads[0].done
                progress: pondDl.activeDownloads.length > 0 ? pondDl.activeDownloads[0].progress : -1
                ringSize: 22
                strokeWidth: 2.6
            }

            PondIcon {
                anchors.centerIn: parent
                visible: pondDl.updateBannerState === "complete"
                    || (pondDl.updateBannerState !== "updating" && pondDl.activeDownloads.length > 0 && pondDl.activeDownloads[0].done)
                style: pondDl.style
                size: 16
                source: Qt.resolvedUrl("../PondShared/assets/updates/complete.svg")
                tintColor: pondDl.style.sidebarForeground
                tinted: true
                forceTint: true
            }

            HoverHandler { id: compactHover }
            ToolTip.visible: compactHover.hovered
            ToolTip.delay: 300
            ToolTip.text: {
                if (pondDl.updateBannerState === "updating")
                    return "Updating..."
                if (pondDl.updateBannerState === "complete")
                    return "Update complete"
                if (pondDl.activeDownloads.length > 0) {
                    const d = pondDl.activeDownloads[0]
                    const pct = d.progress >= 0 ? ` (${Math.round(d.progress * 100)}%)` : ""
                    return `${d.name}${pct}`
                }
                return ""
            }
        }
    }
}

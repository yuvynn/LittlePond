pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../PondShared"

// PondOS GPU monitor widget:
// - Displays GPU % + TEMP badge + progress bar, divider, and VRAM used/total GB + progress bar
// - Adapts cleanly between expanded (156px) and collapsed (48px) sidebar modes
// - Click to open GpuPopup with detailed telemetry (Fan, Power Draw, Shared Memory)
Item {
    id: pondGpu

    component Settings: QtObject {
        required property Theme theme
        property int gpuIndex: 0
        property int pollIntervalMs: 2500
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondGpu.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondGpu.theme
        overrideName: ("activePondTheme" in pondGpu.bar) ? pondGpu.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    GpuMonitor {
        id: gpu
        gpuIndex: pondGpu.settings.gpuIndex
        updateInterval: pondGpu.settings.pollIntervalMs
    }

    readonly property bool hasGpu: gpu.available
    readonly property string gpuName: (gpu.data && gpu.data.name) ? String(gpu.data.name) : "Graphics Card"
    readonly property int gpuPercent: (gpu.data && gpu.data.utilization !== undefined) ? Math.round(gpu.data.utilization || 0) : 0
    readonly property int gpuTemp: (gpu.data && gpu.data.temp !== undefined) ? Math.round(gpu.data.temp || 0) : 0
    readonly property int fanSpeed: (gpu.data && gpu.data.fan_speed !== undefined) ? Math.round(gpu.data.fan_speed || 0) : 0
    readonly property real powerDraw: (gpu.data && gpu.data.power_draw !== undefined) ? Number(gpu.data.power_draw || 0) : 0
    readonly property real vramUsedGb: (gpu.data && gpu.data.mem_used) ? (gpu.data.mem_used / 1073741824) : 0
    readonly property real vramTotalGb: (gpu.data && gpu.data.mem_total) ? (gpu.data.mem_total / 1073741824) : 0
    readonly property real vramFreeGb: (gpu.data && gpu.data.mem_free) ? (gpu.data.mem_free / 1073741824) : 0
    readonly property int vramPercent: vramTotalGb > 0 ? Math.min(100, Math.round((vramUsedGb / vramTotalGb) * 100)) : 0
    readonly property real sharedUsedGb: (gpu.data && gpu.data.mem_shared_used) ? (gpu.data.mem_shared_used / 1073741824) : 0
    readonly property real sharedTotalGb: (gpu.data && gpu.data.mem_shared_total) ? (gpu.data.mem_shared_total / 1073741824) : 0

    property var gpuPopup: null

    function placePopup(pop: var) {
        const start = mapToGlobal(0, 0)
        const screen = pondGpu.Screen
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - pop.width - settings.popupGap
            : start.x + cardWidth + settings.popupGap
        let py = start.y + pondGpu.height - pop.height
        py = Math.max(screen.virtualY + margin, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - pop.height - margin))
        pop.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - pop.width - margin)))
        pop.y = Math.round(py)
    }

    function ensureGpuPopup() {
        if (gpuPopup)
            return gpuPopup
        const comp = Qt.createComponent(Qt.resolvedUrl("GpuPopup.qml"))
        if (comp.status !== Component.Ready) {
            console.warn("GpuPopup load error:", comp.errorString())
            return null
        }
        gpuPopup = comp.createObject(pondGpu, {
            anchor: pondGpu,
            theme: pondGpu.theme,
            font: pondGpu.theme.popup.font,
            style: pondGpu.style,
            gpuWidget: pondGpu,
            openDuration: pondGpu.settings.popupOpenDuration,
            closeDuration: pondGpu.settings.popupCloseDuration
        })
        return gpuPopup
    }

    function togglePopup() {
        const pop = ensureGpuPopup()
        if (!pop)
            return
        if (pop.visible) {
            pop.close()
            if ("activePopup" in bar && bar.activePopup === "gpu")
                bar.activePopup = ""
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "gpu"
        placePopup(pop)
        pop.open()
    }

    readonly property real expandedHeight: mainCol.implicitHeight + style.cardPadding * 2

    implicitWidth: cardWidth
    implicitHeight: Math.round(style.lerp(expandedHeight, 112, heightProgress))
    width: implicitWidth
    height: implicitHeight

    Component.onCompleted: ensureGpuPopup()
    Component.onDestruction: {
        if (gpuPopup) {
            gpuPopup.hide()
            gpuPopup.destroy()
            gpuPopup = null
        }
    }

    Connections {
        target: pondGpu.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in pondGpu.bar && pondGpu.bar.activePopup !== "gpu" && pondGpu.gpuPopup && pondGpu.gpuPopup.visible)
                pondGpu.gpuPopup.close()
        }
        function onHotkeyToggleRequested(actionId) {
            if (actionId === "gpu")
                pondGpu.togglePopup()
        }
    }

    Connections {
        target: pondGpu.Window.window
        function onVisibleChanged() {
            if (!pondGpu.Window.window?.visible && pondGpu.gpuPopup)
                pondGpu.gpuPopup.hide()
        }
        function onXChanged() { if (pondGpu.gpuPopup && pondGpu.gpuPopup.visible) pondGpu.placePopup(pondGpu.gpuPopup) }
        function onYChanged() { if (pondGpu.gpuPopup && pondGpu.gpuPopup.visible) pondGpu.placePopup(pondGpu.gpuPopup) }
    }

    Connections {
        target: pondGpu.gpuPopup
        function onVisibleChanged() {
            if (pondGpu.gpuPopup && pondGpu.gpuPopup.visible)
                pondGpu.placePopup(pondGpu.gpuPopup)
            else if (pondGpu.gpuPopup && !pondGpu.gpuPopup.visible && "activePopup" in pondGpu.bar && pondGpu.bar.activePopup === "gpu")
                pondGpu.bar.activePopup = ""
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondGpu.cardWidth
        height: parent.height
        style: pondGpu.style
        collapseWidthProgress: pondGpu.widthProgress

        // Expanded layout matching PondSystem proportions
        Column {
            id: mainCol
            x: pondGpu.style.cardPadding
            y: pondGpu.style.cardPadding
            width: Math.max(0, card.width - pondGpu.style.cardPadding * 2)
            spacing: pondGpu.style.spaceSm
            visible: !pondGpu.collapsed
            opacity: pondGpu.collapseProgress < 0.56 ? 1 : 0

            // Section 1: GPU % + TEMP badge + Progress bar
            Column {
                width: parent.width
                spacing: 2

                Item {
                    width: parent.width
                    height: Math.max(gpuInfoCol.implicitHeight, tempBadge.implicitHeight)

                    Column {
                        id: gpuInfoCol
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "GPU"
                            font.family: pondGpu.style.bodyFontFamily
                            font.pixelSize: pondGpu.style.fontCaption
                            color: pondGpu.style.sidebarForeground
                            opacity: 0.62
                        }

                        Row {
                            spacing: pondGpu.style.spaceXs

                            Text {
                                id: gpuNum
                                text: pondGpu.gpuPercent + ""
                                font.family: pondGpu.style.bodyFontFamily
                                font.pixelSize: 24
                                color: pondGpu.style.sidebarForeground
                            }

                            Text {
                                text: "%"
                                font.family: pondGpu.style.bodyFontFamily
                                font.pixelSize: pondGpu.style.fontCaption
                                color: pondGpu.style.sidebarForeground
                                opacity: 0.62
                                anchors.baseline: gpuNum.baseline
                            }
                        }
                    }

                    Rectangle {
                        id: tempBadge
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: Math.max(46, tempCol.implicitWidth + pondGpu.style.spaceMd)
                        implicitHeight: tempCol.implicitHeight + 10
                        radius: pondGpu.style.radiusSm
                        color: "transparent"
                        border.width: 1
                        border.color: pondGpu.style.clockChipBorder

                        Column {
                            id: tempCol
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "TEMP"
                                font.family: pondGpu.style.bodyFontFamily
                                font.pixelSize: pondGpu.style.fontSmall
                                color: pondGpu.style.sidebarForeground
                                opacity: 0.62
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: pondGpu.gpuTemp > 0 ? (pondGpu.gpuTemp + "\u00b0C") : "--\u00b0C"
                                font.family: pondGpu.style.bodyFontFamily
                                font.pixelSize: pondGpu.style.fontCaption
                                color: pondGpu.style.sidebarForeground
                            }
                        }
                    }
                }

                PondProgressBar {
                    width: parent.width
                    style: pondGpu.style
                    value: pondGpu.gpuPercent / 100.0
                    barHeight: 3
                    barRadius: 1.5
                    minFillWidth: 3
                    trackColor: pondGpu.style.sidebarSliderTrack
                    fillColor: pondGpu.style.sidebarForeground
                }
            }

            PondDivider {
                width: parent.width
                style: pondGpu.style
                dividerColor: pondGpu.style.sidebarDivider
            }

            // Section 2: VRAM + Progress bar
            Column {
                width: parent.width
                spacing: 2

                Column {
                    width: parent.width
                    spacing: 1

                    Text {
                        text: "VRAM"
                        font.family: pondGpu.style.bodyFontFamily
                        font.pixelSize: pondGpu.style.fontCaption
                        color: pondGpu.style.sidebarForeground
                        opacity: 0.62
                    }

                    Row {
                        spacing: pondGpu.style.spaceXs

                        Text {
                            id: vramNum
                            text: pondGpu.vramTotalGb > 0
                                ? (pondGpu.vramUsedGb.toFixed(1) + "/" + Math.round(pondGpu.vramTotalGb))
                                : "0/0"
                            font.family: pondGpu.style.bodyFontFamily
                            font.pixelSize: 24
                            color: pondGpu.style.sidebarForeground
                        }

                        Text {
                            text: "GB"
                            font.family: pondGpu.style.bodyFontFamily
                            font.pixelSize: pondGpu.style.fontCaption
                            color: pondGpu.style.sidebarForeground
                            opacity: 0.62
                            anchors.baseline: vramNum.baseline
                        }
                    }
                }

                PondProgressBar {
                    width: parent.width
                    style: pondGpu.style
                    value: pondGpu.vramPercent / 100.0
                    barHeight: 3
                    barRadius: 1.5
                    minFillWidth: 3
                    trackColor: pondGpu.style.sidebarSliderTrack
                    fillColor: pondGpu.style.sidebarForeground
                }
            }
        }

        // Collapsed layout: PondSystem-style stacked GPU | divider | VRAM
        Item {
            width: pondGpu.style.cardCollapsedWidth
            height: parent.height
            visible: pondGpu.collapsed

            Column {
                x: 0
                y: pondGpu.style.cardPadding
                width: parent.width
                spacing: 0

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "GPU"
                    color: pondGpu.style.sidebarForeground
                    opacity: 0.5
                    font.family: pondGpu.style.monoFontFamily
                    font.pixelSize: pondGpu.style.fontBody
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: `${pondGpu.gpuPercent}%`
                    color: pondGpu.style.sidebarForeground
                    font.family: pondGpu.style.monoFontFamily
                    font.pixelSize: pondGpu.style.fontBody
                }
            }

            PondDivider {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 57
                width: 16
                style: pondGpu.style
                dividerColor: pondGpu.style.sidebarDivider
            }

            Column {
                x: 0
                y: 66
                width: parent.width
                spacing: 0

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "MEM"
                    color: pondGpu.style.sidebarForeground
                    opacity: 0.5
                    font.family: pondGpu.style.monoFontFamily
                    font.pixelSize: pondGpu.style.fontBody
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: `${pondGpu.vramPercent}%`
                    color: pondGpu.style.sidebarForeground
                    font.family: pondGpu.style.monoFontFamily
                    font.pixelSize: pondGpu.style.fontBody
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pondGpu.togglePopup()
        }
    }
}

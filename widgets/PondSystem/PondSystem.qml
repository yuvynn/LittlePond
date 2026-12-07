pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../PondShared"

// PondOS CPU & Memory widget:
// - Displays CPU % + TEMP badge + progress bar, divider, and Memory used/total GB + progress bar
// - Adapts cleanly between expanded (156px) and collapsed (48px) sidebar modes
Item {
    id: pondSystem

    component Settings: QtObject {
        required property Theme theme
        property int pollIntervalMs: 2500
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondSystem.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondSystem.theme
        overrideName: ("activePondTheme" in pondSystem.bar) ? pondSystem.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    readonly property int cpuPercent: (cpu.data && cpu.data.percent) ? Math.round(cpu.data.percent.total || 0) : 0
    readonly property int memPercent: (memory.data && memory.data.virtual) ? Math.round(memory.data.virtual.percent || 0) : 0
    readonly property real memUsedGb: (memory.data && memory.data.virtual) ? (memory.data.virtual.used / 1073741824) : 0
    readonly property real memTotalGb: (memory.data && memory.data.virtual) ? (memory.data.virtual.total / 1073741824) : 0
    property int cpuTemp: 0

    function findCpuTemp(node: var): int {
        if (!node)
            return 0
        const text = (node.Text || "").toLowerCase()
        const sensorId = (node.SensorId || "").toLowerCase()
        const nodeType = (node.Type || "").toLowerCase()
        const isTemp = sensorId.indexOf("/temperature/") !== -1 || nodeType === "temperature"
        if (isTemp && (text.indexOf("package") !== -1 || text.indexOf("tctl") !== -1 || text.indexOf("tdie") !== -1 || text.indexOf("core") !== -1 || text.indexOf("cpu") !== -1)) {
            const val = parseFloat(node.Value)
            if (!isNaN(val) && val > 0 && val < 150)
                return Math.round(val)
        }
        if (node.Children && node.Children.length > 0) {
            for (let i = 0; i < node.Children.length; i++) {
                const found = findCpuTemp(node.Children[i])
                if (found > 0)
                    return found
            }
        }
        return 0
    }

    function pollCpuTemp() {
        const xhr = new XMLHttpRequest()
        xhr.open("GET", "http://localhost:8085/data.json")
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE && xhr.status === 200) {
                try {
                    const data = JSON.parse(xhr.responseText)
                    const t = pondSystem.findCpuTemp(data)
                    if (t > 0)
                        pondSystem.cpuTemp = t
                } catch (e) {}
            }
        }
        xhr.send()
    }

    readonly property real expandedHeight: mainCol.implicitHeight + 24

    implicitWidth: cardWidth
    implicitHeight: Math.round(style.lerp(expandedHeight, 48, heightProgress))
    width: implicitWidth
    height: implicitHeight

    CpuMonitor {
        id: cpu
        updateInterval: pondSystem.settings.pollIntervalMs
    }

    MemoryMonitor {
        id: memory
        updateInterval: pondSystem.settings.pollIntervalMs
    }

    Timer {
        interval: pondSystem.settings.pollIntervalMs
        running: pondSystem.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: pondSystem.pollCpuTemp()
    }

    PondCard {
        id: card
        x: 0
        y: 0
        width: pondSystem.cardWidth
        height: parent.height
        style: pondSystem.style
        radius: pondSystem.style.translucent
            ? pondSystem.style.lerp(12, pondSystem.style.cardRadius, pondSystem.heightProgress)
            : pondSystem.style.cardRadius

        // Expanded layout matching Figma widget-system + PondClock proportions
        Column {
            id: mainCol
            x: 12
            y: 12
            width: Math.max(0, card.width - 24)
            spacing: 8
            visible: !pondSystem.collapsed
            opacity: 1.0 - Math.min(1.0, pondSystem.collapseProgress * 1.8)

            // Section 1: CPU + TEMP badge + Progress bar
            Column {
                width: parent.width
                spacing: 2

                Item {
                    width: parent.width
                    height: Math.max(cpuInfoCol.implicitHeight, tempBadge.implicitHeight)

                    Column {
                        id: cpuInfoCol
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Text {
                            text: "CPU"
                            font.family: pondSystem.style.bodyFontFamily
                            font.pixelSize: 12
                            color: pondSystem.style.sidebarForeground
                            opacity: 0.62
                        }

                        Row {
                            id: cpuRow
                            spacing: 4

                            Text {
                                id: cpuNum
                                text: pondSystem.cpuPercent + ""
                                font.family: pondSystem.style.bodyFontFamily
                                font.pixelSize: 24
                                color: pondSystem.style.sidebarForeground
                            }

                            Text {
                                id: cpuUnit
                                text: "%"
                                font.family: pondSystem.style.bodyFontFamily
                                font.pixelSize: 12
                                color: pondSystem.style.sidebarForeground
                                opacity: 0.62
                                anchors.baseline: cpuNum.baseline
                            }
                        }
                    }

                    Rectangle {
                        id: tempBadge
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: Math.max(46, tempCol.implicitWidth + 12)
                        implicitHeight: tempCol.implicitHeight + 10
                        radius: 8
                        color: "transparent"
                        border.width: 1
                        border.color: pondSystem.style.sidebarInnerOutline

                        Column {
                            id: tempCol
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "TEMP"
                                font.family: pondSystem.style.bodyFontFamily
                                font.pixelSize: 11
                                color: pondSystem.style.sidebarForeground
                                opacity: 0.62
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: pondSystem.cpuTemp > 0 ? (pondSystem.cpuTemp + "°C") : "--°C"
                                font.family: pondSystem.style.bodyFontFamily
                                font.pixelSize: 12
                                color: pondSystem.style.sidebarForeground
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 3
                    radius: 1.5
                    color: pondSystem.style.sidebarSliderTrack

                    Rectangle {
                        width: Math.max(3, parent.width * (pondSystem.cpuPercent / 100.0))
                        height: parent.height
                        radius: 1.5
                        color: pondSystem.style.sidebarForeground

                        Behavior on width {
                            NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }

            // Divider
            Rectangle {
                width: parent.width
                height: 1
                color: pondSystem.style.sidebarDivider
            }

            // Section 2: Memory + Progress bar
            Column {
                width: parent.width
                spacing: 2

                Column {
                    width: parent.width
                    spacing: 1

                    Text {
                        text: "Memory"
                        font.family: pondSystem.style.bodyFontFamily
                        font.pixelSize: 12
                        color: pondSystem.style.sidebarForeground
                        opacity: 0.62
                    }

                    Row {
                        id: memRow
                        spacing: 4

                        Text {
                            id: memNum
                            text: pondSystem.memTotalGb > 0
                                ? (Math.round(pondSystem.memUsedGb) + "/" + Math.round(pondSystem.memTotalGb))
                                : "0/0"
                            font.family: pondSystem.style.bodyFontFamily
                            font.pixelSize: 24
                            color: pondSystem.style.sidebarForeground
                        }

                        Text {
                            id: memUnit
                            text: "GB"
                            font.family: pondSystem.style.bodyFontFamily
                            font.pixelSize: 12
                            color: pondSystem.style.sidebarForeground
                            opacity: 0.62
                            anchors.baseline: memNum.baseline
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 3
                    radius: 1.5
                    color: pondSystem.style.sidebarSliderTrack

                    Rectangle {
                        width: Math.max(3, parent.width * (pondSystem.memPercent / 100.0))
                        height: parent.height
                        radius: 1.5
                        color: pondSystem.style.sidebarForeground

                        Behavior on width {
                            NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }

        // Collapsed layout: compact stacked percentages
        Column {
            anchors.centerIn: parent
            spacing: 2
            visible: pondSystem.collapsed

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "C " + pondSystem.cpuPercent + "%"
                font.family: pondSystem.style.monoFontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: pondSystem.style.sidebarForeground
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "M " + pondSystem.memPercent + "%"
                font.family: pondSystem.style.monoFontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: pondSystem.style.sidebarForeground
                opacity: 0.85
            }
        }
    }
}

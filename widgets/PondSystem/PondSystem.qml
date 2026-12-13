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

    readonly property real expandedHeight: mainCol.implicitHeight + style.cardPadding * 2

    implicitWidth: cardWidth
    implicitHeight: Math.round(style.lerp(expandedHeight, 112, heightProgress))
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
        collapseWidthProgress: pondSystem.widthProgress

        // Expanded layout matching PondCard proportions
        Column {
            id: mainCol
            x: pondSystem.style.cardPadding
            y: pondSystem.style.cardPadding
            width: Math.max(0, card.width - pondSystem.style.cardPadding * 2)
            spacing: pondSystem.style.spaceSm
            visible: !pondSystem.collapsed
            opacity: pondSystem.collapseProgress < 0.56 ? 1 : 0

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
                            font.pixelSize: pondSystem.style.fontCaption
                            color: pondSystem.style.sidebarForeground
                            opacity: 0.62
                        }

                        Row {
                            id: cpuRow
                            spacing: pondSystem.style.spaceXs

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
                                font.pixelSize: pondSystem.style.fontCaption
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
                        implicitWidth: Math.max(46, tempCol.implicitWidth + pondSystem.style.spaceMd)
                        implicitHeight: tempCol.implicitHeight + 10
                        radius: pondSystem.style.radiusSm
                        color: "transparent"
                        border.width: 1
                        border.color: pondSystem.style.clockChipBorder

                        Column {
                            id: tempCol
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "TEMP"
                                font.family: pondSystem.style.bodyFontFamily
                                font.pixelSize: pondSystem.style.fontSmall
                                color: pondSystem.style.sidebarForeground
                                opacity: 0.62
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: pondSystem.cpuTemp > 0 ? (pondSystem.cpuTemp + "\u00b0C") : "--\u00b0C"
                                font.family: pondSystem.style.bodyFontFamily
                                font.pixelSize: pondSystem.style.fontCaption
                                color: pondSystem.style.sidebarForeground
                            }
                        }
                    }
                }

                PondProgressBar {
                    width: parent.width
                    style: pondSystem.style
                    value: pondSystem.cpuPercent / 100.0
                    barHeight: 3
                    barRadius: 1.5
                    minFillWidth: 3
                    trackColor: pondSystem.style.sidebarSliderTrack
                    fillColor: pondSystem.style.sidebarForeground
                }
            }

            PondDivider {
                width: parent.width
                style: pondSystem.style
                dividerColor: pondSystem.style.sidebarDivider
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
                        font.pixelSize: pondSystem.style.fontCaption
                        color: pondSystem.style.sidebarForeground
                        opacity: 0.62
                    }

                    Row {
                        id: memRow
                        spacing: pondSystem.style.spaceXs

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
                            font.pixelSize: pondSystem.style.fontCaption
                            color: pondSystem.style.sidebarForeground
                            opacity: 0.62
                            anchors.baseline: memNum.baseline
                        }
                    }
                }

                PondProgressBar {
                    width: parent.width
                    style: pondSystem.style
                    value: pondSystem.memPercent / 100.0
                    barHeight: 3
                    barRadius: 1.5
                    minFillWidth: 3
                    trackColor: pondSystem.style.sidebarSliderTrack
                    fillColor: pondSystem.style.sidebarForeground
                }
            }
        }

        // Collapsed layout: PondClock-style stacked CPU | divider | MEM
        Item {
            width: pondSystem.style.cardCollapsedWidth
            height: parent.height
            visible: pondSystem.collapsed

            Column {
                x: 0
                y: pondSystem.style.cardPadding
                width: parent.width
                spacing: 0

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "CPU"
                    color: pondSystem.style.sidebarForeground
                    opacity: 0.5
                    font.family: pondSystem.style.monoFontFamily
                    font.pixelSize: pondSystem.style.fontBody
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: `${pondSystem.cpuPercent}%`
                    color: pondSystem.style.sidebarForeground
                    font.family: pondSystem.style.monoFontFamily
                    font.pixelSize: pondSystem.style.fontBody
                }
            }

            PondDivider {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 57
                width: 16
                style: pondSystem.style
                dividerColor: pondSystem.style.sidebarDivider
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
                    color: pondSystem.style.sidebarForeground
                    opacity: 0.5
                    font.family: pondSystem.style.monoFontFamily
                    font.pixelSize: pondSystem.style.fontBody
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: `${pondSystem.memPercent}%`
                    color: pondSystem.style.sidebarForeground
                    font.family: pondSystem.style.monoFontFamily
                    font.pixelSize: pondSystem.style.fontBody
                }
            }
        }
    }
}

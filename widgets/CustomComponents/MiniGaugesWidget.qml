import QtQuick
import "../Shared"

Item {
    id: root

    CustomCatalog { id: catalog }

    property PondStyle style: null
    property var telemetry: null
    property var config: ({})
    property bool compact: false

    readonly property var pal: catalog.getColorPreset(config.color || "white")
    readonly property string slot1: config.slot1 || "cpu"
    readonly property string slot2: config.slot2 || "gpu"
    readonly property string slot3: config.slot3 || "ram"
    readonly property bool showNumbers: !!config.showNumbers

    readonly property real val1: telemetry ? telemetry.metricValue(slot1) : 50
    readonly property real val2: telemetry ? telemetry.metricValue(slot2) : 65
    readonly property real val3: telemetry ? telemetry.metricValue(slot3) : 48
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0

    function slotColor(key: string): color {
        return (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(key, pal.accent) : pal.accent
    }

    function slotLowAlert(key: string): bool {
        return (telemetry && typeof telemetry.metricHasLowAlert === "function") ? telemetry.metricHasLowAlert(key) : false
    }

    onVal1Changed: gaugesCanvas.requestPaint()
    onVal2Changed: gaugesCanvas.requestPaint()
    onVal3Changed: gaugesCanvas.requestPaint()
    onBatStateChanged: gaugesCanvas.requestPaint()
    onSlot1Changed: gaugesCanvas.requestPaint()
    onSlot2Changed: gaugesCanvas.requestPaint()
    onSlot3Changed: gaugesCanvas.requestPaint()
    onShowNumbersChanged: gaugesCanvas.requestPaint()
    onPalChanged: gaugesCanvas.requestPaint()
    onCompactChanged: gaugesCanvas.requestPaint()
    onWidthChanged: gaugesCanvas.requestPaint()
    onHeightChanged: gaugesCanvas.requestPaint()

    Canvas {
        id: gaugesCanvas
        anchors.fill: parent
        visible: !root.compact
        antialiasing: true

        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            ctx.clearRect(0, 0, w, h)
            if (w <= 20 || h <= 16) return

            const vals = [root.val1, root.val2, root.val3]
            const keys = [root.slot1, root.slot2, root.slot3]
            const padX = 11
            const colW = (w - padX * 2) / 3
            const r = Math.min(colW * 0.43, root.showNumbers ? h * 0.36 : h * 0.48)
            const cy = root.showNumbers ? (h * 0.56) : (h * 0.72)

            // Exact shallow 152-degree speedometer arches with bold dot pivot (matching Image 5 top-left)
            const aStart = Math.PI * 1.08
            const aEnd = Math.PI * 1.92
            const aSpan = aEnd - aStart

            for (let i = 0; i < 3; i++) {
                const cx = padX + colW * i + colW / 2
                const v = Math.max(0, Math.min(100, vals[i]))
                const frac = v / 100.0
                const key = keys[i]
                const col = root.slotColor(key)

                if (root.slotLowAlert(key)) {
                    ctx.beginPath()
                    ctx.roundedRect(padX + colW * i + 1, 3, colW - 2, h - 6, 7, 7)
                    ctx.fillStyle = Qt.alpha(col, 0.15)
                    ctx.fill()
                }

                ctx.beginPath()
                ctx.arc(cx, cy, r, aStart, aEnd, false)
                ctx.lineWidth = 2.6
                ctx.lineCap = "round"
                ctx.strokeStyle = Qt.alpha(col, 0.88)
                ctx.stroke()

                // Straight pointer needle
                const ang = aStart + aSpan * frac
                ctx.beginPath()
                ctx.moveTo(cx, cy)
                ctx.lineTo(cx + Math.cos(ang) * (r * 0.72), cy + Math.sin(ang) * (r * 0.72))
                ctx.lineWidth = 2.0
                ctx.lineCap = "round"
                ctx.strokeStyle = col
                ctx.stroke()

                // Bold solid pivot dot at bottom center
                ctx.beginPath()
                ctx.arc(cx, cy, 3.0, 0, Math.PI * 2)
                ctx.fillStyle = col
                ctx.fill()

                if (root.showNumbers) {
                    ctx.fillStyle = (key === "battery" && root.batState > 0) ? col : "rgba(255,255,255,0.88)"
                    ctx.font = `600 9px "${root.style ? root.style.monoFontFamily : "Consolas"}", monospace`
                    ctx.textAlign = "center"
                    ctx.textBaseline = "top"
                    ctx.fillText(String(Math.round(v)), cx, cy + 5)
                }
            }
        }
    }

    Column {
        visible: root.compact
        anchors.centerIn: parent
        width: parent.width - 10
        spacing: 3

        Repeater {
            model: [
                { key: root.slot1, lbl: root.telemetry ? root.telemetry.metricLabel(root.slot1) : "C", val: root.val1 },
                { key: root.slot2, lbl: root.telemetry ? root.telemetry.metricLabel(root.slot2) : "G", val: root.val2 },
                { key: root.slot3, lbl: root.telemetry ? root.telemetry.metricLabel(root.slot3) : "R", val: root.val3 }
            ]

            delegate: Rectangle {
                id: cBar
                required property var modelData
                readonly property color slotCol: root.slotColor(modelData.key)
                readonly property bool isAlert: root.slotLowAlert(modelData.key)

                width: parent.width
                height: cBarInner.implicitHeight + 4
                radius: 5
                color: isAlert ? Qt.alpha(slotCol, 0.15) : "transparent"

                Column {
                    id: cBarInner
                    anchors.centerIn: parent
                    width: parent.width - 4
                    spacing: 2

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: `${cBar.modelData.lbl.slice(0, 1)} ${Math.round(cBar.modelData.val)}`
                        color: (cBar.modelData.key === "battery" && root.batState > 0)
                            ? cBar.slotCol
                            : (root.style ? root.style.text : "#FFFFFF")
                        font.family: root.style ? root.style.monoFontFamily : "Consolas"
                        font.pixelSize: 8
                    }

                    Rectangle {
                        width: parent.width
                        height: 3
                        radius: 1.5
                        color: Qt.rgba(1, 1, 1, 0.16)

                        Rectangle {
                            width: parent.width * Math.max(0.05, Math.min(1, cBar.modelData.val / 100.0))
                            height: parent.height
                            radius: 1.5
                            color: cBar.slotCol
                        }
                    }
                }
            }
        }
    }
}

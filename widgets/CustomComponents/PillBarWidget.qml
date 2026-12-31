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
    readonly property string metricKey: config.metric || "ram"
    readonly property real value: telemetry ? telemetry.metricValue(metricKey) : 44
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0
    readonly property color activeAccent: (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(metricKey, pal.accent) : pal.accent
    readonly property bool lowBatAlert: (telemetry && typeof telemetry.metricHasLowAlert === "function") ? telemetry.metricHasLowAlert(metricKey) : false

    onValueChanged: pillCanvas.requestPaint()
    onBatStateChanged: pillCanvas.requestPaint()
    onMetricKeyChanged: pillCanvas.requestPaint()
    onPalChanged: pillCanvas.requestPaint()
    onCompactChanged: pillCanvas.requestPaint()
    onWidthChanged: pillCanvas.requestPaint()
    onHeightChanged: pillCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: root.compact ? 11 : 12
        visible: root.lowBatAlert
        color: Qt.alpha(root.activeAccent, 0.15)
    }

    Canvas {
        id: pillCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            ctx.clearRect(0, 0, w, h)
            if (w <= 16 || h <= 16) return

            const frac = Math.max(0.03, Math.min(1, root.value / 100.0))

            if (root.compact) {
                const cx = w / 2
                const cy = h / 2
                const r = Math.min(w, h) / 2 - 7
                ctx.beginPath()
                ctx.arc(cx, cy, r, 0, Math.PI * 2)
                ctx.lineWidth = 3.2
                ctx.strokeStyle = "rgba(255,255,255,0.18)"
                ctx.stroke()

                ctx.beginPath()
                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac)
                ctx.lineWidth = 3.2
                ctx.lineCap = "round"
                ctx.strokeStyle = root.activeAccent
                ctx.stroke()
                return
            }

            // Exact folded stadium racetrack from Image 5 Row 2 Left:
            // Top-left short stub -> left U-turn -> bottom straight bar -> right U-turn -> top return bar
            const padX = 14
            const cy = h / 2
            const r = Math.min(7.5, (h - 20) / 2)
            const leftX = padX + r
            const rightX = w - padX - r
            const topY = cy - r
            const botY = cy + r

            const pts = []
            function pushLine(x1, y1, x2, y2, steps) {
                for (let i = 0; i <= steps; i++) {
                    const t = i / steps
                    pts.push({ x: x1 + (x2 - x1) * t, y: y1 + (y2 - y1) * t })
                }
            }
            function pushArc(acx, acy, ar, a1, a2, steps) {
                for (let i = 1; i <= steps; i++) {
                    const t = i / steps
                    const a = a1 + (a2 - a1) * t
                    pts.push({ x: acx + Math.cos(a) * ar, y: acy + Math.sin(a) * ar })
                }
            }

            pushLine(leftX + 12, topY, leftX, topY, 6)
            pushArc(leftX, cy, r, -Math.PI / 2, -Math.PI * 1.5, 16)
            pushLine(leftX, botY, rightX, botY, 44)
            pushArc(rightX, cy, r, Math.PI / 2, -Math.PI / 2, 16)
            pushLine(rightX, topY, leftX + 18, topY, 38)

            // Full muted racetrack
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i < pts.length; i++)
                ctx.lineTo(pts[i].x, pts[i].y)
            ctx.lineWidth = 5.4
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = "rgba(255,255,255,0.22)"
            ctx.stroke()

            // Active bright segment
            const activeIdx = Math.max(4, Math.round((pts.length - 1) * frac))
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i <= activeIdx; i++)
                ctx.lineTo(pts[i].x, pts[i].y)
            ctx.lineWidth = 5.4
            ctx.strokeStyle = Qt.alpha(root.activeAccent, 0.94)
            ctx.stroke()

            // Crisp dark rectangular progress marker block right after the active tip (matches Image 5!)
            const tip = pts[activeIdx]
            ctx.fillStyle = "rgba(45,48,50,0.62)"
            ctx.fillRect(tip.x + 1, tip.y - 3.2, 5.2, 9.2)
        }
    }

    Text {
        visible: root.compact
        anchors.centerIn: parent
        text: `${Math.round(root.value)}`
        color: (root.metricKey === "battery" && root.batState > 0)
            ? root.activeAccent
            : (root.style ? root.style.text : "#FFFFFF")
        font.family: root.style ? root.style.monoFontFamily : "Consolas"
        font.pixelSize: 10
        font.weight: Font.DemiBold
    }
}

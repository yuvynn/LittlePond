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
    readonly property string metricKey: config.metric || "battery"
    readonly property real value: telemetry ? telemetry.metricValue(metricKey) : 88
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0
    readonly property color activeAccent: (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(metricKey, pal.accent) : pal.accent
    readonly property bool lowBatAlert: (telemetry && typeof telemetry.metricHasLowAlert === "function") ? telemetry.metricHasLowAlert(metricKey) : false

    onValueChanged: vineCanvas.requestPaint()
    onBatStateChanged: vineCanvas.requestPaint()
    onMetricKeyChanged: vineCanvas.requestPaint()
    onPalChanged: vineCanvas.requestPaint()
    onCompactChanged: vineCanvas.requestPaint()
    onWidthChanged: vineCanvas.requestPaint()
    onHeightChanged: vineCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: root.compact ? 11 : 12
        visible: root.lowBatAlert
        color: Qt.alpha(root.activeAccent, 0.15)
    }

    Canvas {
        id: vineCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        function drawLeaf(ctx, x, y, angle, size, fill) {
            ctx.save()
            ctx.translate(x, y)
            ctx.rotate(angle)
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.bezierCurveTo(size * 0.28, -size * 0.42, size * 0.78, -size * 0.34, size, 0)
            ctx.bezierCurveTo(size * 0.78, size * 0.34, size * 0.28, size * 0.42, 0, 0)
            ctx.closePath()
            ctx.fillStyle = fill
            ctx.fill()
            ctx.restore()
        }

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            ctx.clearRect(0, 0, w, h)
            if (w <= 16 || h <= 16) return

            const frac = Math.max(0.02, Math.min(1, root.value / 100.0))

            if (root.compact) {
                const cx = w / 2
                const cy = h / 2
                drawLeaf(ctx, cx - 2, cy + 2, -0.75, 11, root.activeAccent)
                drawLeaf(ctx, cx + 1, cy + 4, -2.25, 9, Qt.alpha(root.activeAccent, 0.72))
                return
            }

            // Exact Image 5 Row 3 Right: ultra-delicate 1.2px sinuous stem with 5 twin-leaf V-sprout clusters
            const padX = 13
            const span = w - padX * 2
            const cy = h * 0.52
            const amp = Math.min(5.0, h * 0.14)

            const steps = 64
            const pts = []
            for (let i = 0; i <= steps; i++) {
                const t = i / steps
                const x = padX + t * span
                const y = cy + Math.sin(t * Math.PI * 3.1 - 2.2) * amp
                pts.push({ x: x, y: y, t: t })
            }

            // Inactive stem
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i < pts.length; i++)
                ctx.lineTo(pts[i].x, pts[i].y)
            ctx.lineWidth = 1.15
            ctx.lineCap = "round"
            ctx.strokeStyle = "rgba(255,255,255,0.25)"
            ctx.stroke()

            // Active stem
            const activeIdx = Math.max(1, Math.round((pts.length - 1) * frac))
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i <= activeIdx; i++)
                ctx.lineTo(pts[i].x, pts[i].y)
            ctx.lineWidth = 1.25
            ctx.strokeStyle = root.activeAccent
            ctx.stroke()

            // 5 paired twin-leaf sprout clusters matching exact placement in Image 5
            const pairs = [
                { t: 0.02, a1: -2.05, a2:  0.65, s1: 9.0, s2: 8.5 },
                { t: 0.25, a1: -0.95, a2: -2.15, s1: 9.8, s2: 8.2 },
                { t: 0.51, a1: -0.95, a2:  0.95, s1: 9.5, s2: 9.0 },
                { t: 0.76, a1: -0.85, a2:  1.15, s1: 9.8, s2: 8.6 },
                { t: 0.99, a1: -0.75, a2:  0.75, s1: 9.5, s2: 9.0 }
            ]

            for (let i = 0; i < pairs.length; i++) {
                const pr = pairs[i]
                const pIdx = Math.min(pts.length - 1, Math.round(pr.t * (pts.length - 1)))
                const p = pts[pIdx]
                const lit = pr.t <= frac + 0.03
                const col = lit ? root.activeAccent : "rgba(255,255,255,0.24)"
                drawLeaf(ctx, p.x, p.y, pr.a1, pr.s1, col)
                drawLeaf(ctx, p.x, p.y, pr.a2, pr.s2, col)
            }
        }
    }
}

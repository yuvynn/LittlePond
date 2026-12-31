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
    readonly property string slot2: config.slot2 || "ram"
    readonly property real val1: telemetry ? telemetry.metricValue(slot1) : 34
    readonly property real val2: telemetry ? telemetry.metricValue(slot2) : 64
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0
    readonly property color col1: (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(slot1, pal.accent) : pal.accent
    readonly property color col2: (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(slot2, pal.accent) : pal.accent
    readonly property bool lowBatAlert: (telemetry && typeof telemetry.metricHasLowAlert === "function") ? (telemetry.metricHasLowAlert(slot1) || telemetry.metricHasLowAlert(slot2)) : false
    readonly property color alertTintColor: (telemetry && ("batteryAlertColor" in telemetry)) ? telemetry.batteryAlertColor : "#F2CE5B"

    onVal1Changed: pipeLoopCanvas.requestPaint()
    onVal2Changed: pipeLoopCanvas.requestPaint()
    onBatStateChanged: pipeLoopCanvas.requestPaint()
    onSlot1Changed: pipeLoopCanvas.requestPaint()
    onSlot2Changed: pipeLoopCanvas.requestPaint()
    onPalChanged: pipeLoopCanvas.requestPaint()
    onCompactChanged: pipeLoopCanvas.requestPaint()
    onWidthChanged: pipeLoopCanvas.requestPaint()
    onHeightChanged: pipeLoopCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: root.compact ? 11 : 15
        visible: root.lowBatAlert
        color: Qt.alpha(root.alertTintColor, 0.15)
    }

    Canvas {
        id: pipeLoopCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        function drawPipePolyline(ctx, pts, frac, lw, activeCol, trackCol) {
            const segLens = []
            let total = 0
            for (let i = 1; i < pts.length; i++) {
                const dx = pts[i].x - pts[i - 1].x
                const dy = pts[i].y - pts[i - 1].y
                const len = Math.sqrt(dx * dx + dy * dy)
                segLens.push(len)
                total += len
            }

            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i < pts.length; i++)
                ctx.lineTo(pts[i].x, pts[i].y)
            ctx.lineWidth = lw
            ctx.lineCap = "butt"
            ctx.lineJoin = "round"
            ctx.strokeStyle = trackCol
            ctx.stroke()

            const targetLen = total * Math.max(0.08, Math.min(1, frac))
            let rem = targetLen
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i < pts.length && rem > 0; i++) {
                const len = segLens[i - 1]
                if (rem >= len) {
                    ctx.lineTo(pts[i].x, pts[i].y)
                    rem -= len
                } else {
                    const t = rem / len
                    ctx.lineTo(pts[i - 1].x + (pts[i].x - pts[i - 1].x) * t,
                               pts[i - 1].y + (pts[i].y - pts[i - 1].y) * t)
                    rem = 0
                }
            }
            ctx.lineWidth = lw
            ctx.strokeStyle = activeCol
            ctx.stroke()
        }

        function sampleArc(cx, cy, r, a1, a2, steps) {
            const out = []
            for (let i = 0; i <= steps; i++) {
                const a = a1 + (a2 - a1) * (i / steps)
                out.push({ x: cx + Math.cos(a) * r, y: cy + Math.sin(a) * r })
            }
            return out
        }

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            ctx.clearRect(0, 0, w, h)
            if (w <= 16 || h <= 16) return

            // Exact Image 5 Bottom-Right compact wide tight-slit hairpin U-loop pipes!
            const sc = Math.min(w / 156.0, h / (root.compact ? 48.0 : 104.0))
            const cx = w / 2
            const cy = h * 0.50
            const lw = Math.max(5.5, 20.5 * sc)
            const slit = Math.max(1.2, 2.4 * sc)
            const loopR = lw / 2 + slit / 2
            const centerGap = Math.max(2.0, 4.0 * sc)
            const stemX = lw / 2 + centerGap / 2
            const elbowR = Math.max(3.0, 12.0 * sc)
            const armX = Math.max(12.0, 44.5 * sc)
            const topY = Math.max(6 * sc, cy - loopR - elbowR - 14 * sc)
            const botY = Math.min(h - 6 * sc, cy + loopR + elbowR + 14 * sc)
            const upperY = cy - loopR
            const lowerY = cy + loopR

            const trackCol = "rgba(255,255,255,0.26)"
            const leftCol = Qt.alpha(root.col1, 0.92)
            const rightCol = Qt.alpha(root.col2, 0.92)
            const diamondBase = (root.slot1 === "battery" && root.slot2 === "battery")
                ? root.col1
                : (root.lowBatAlert ? root.alertTintColor : root.pal.accent)
            const diamondCol = Qt.alpha(diamondBase, 0.92)

            const leftPts = [
                { x: cx - stemX, y: botY },
                { x: cx - stemX, y: lowerY + elbowR }
            ].concat(
                sampleArc(cx - stemX - elbowR, lowerY + elbowR, elbowR, 0, -Math.PI / 2, 10),
                [{ x: cx - armX, y: lowerY }],
                sampleArc(cx - armX, cy, loopR, Math.PI / 2, Math.PI * 1.5, 16),
                [{ x: cx - stemX - elbowR, y: upperY }],
                sampleArc(cx - stemX - elbowR, upperY - elbowR, elbowR, Math.PI / 2, 0, 10),
                [{ x: cx - stemX, y: topY }]
            )

            const rightPts = [
                { x: cx + stemX, y: botY },
                { x: cx + stemX, y: lowerY + elbowR }
            ].concat(
                sampleArc(cx + stemX + elbowR, lowerY + elbowR, elbowR, Math.PI, Math.PI * 1.5, 10),
                [{ x: cx + armX, y: lowerY }],
                sampleArc(cx + armX, cy, loopR, Math.PI / 2, -Math.PI / 2, 16),
                [{ x: cx + stemX + elbowR, y: upperY }],
                sampleArc(cx + stemX + elbowR, upperY - elbowR, elbowR, Math.PI / 2, Math.PI, 10),
                [{ x: cx + stemX, y: topY }]
            )

            drawPipePolyline(ctx, leftPts, root.val1 / 100.0, lw, leftCol, trackCol)
            drawPipePolyline(ctx, rightPts, root.val2 / 100.0, lw, rightCol, trackCol)

            const dr = Math.max(2.4, 5.5 * sc)
            ctx.beginPath()
            ctx.moveTo(cx, cy - dr)
            ctx.lineTo(cx + dr, cy)
            ctx.lineTo(cx, cy + dr)
            ctx.lineTo(cx - dr, cy)
            ctx.closePath()
            ctx.fillStyle = diamondCol
            ctx.fill()
        }
    }
}

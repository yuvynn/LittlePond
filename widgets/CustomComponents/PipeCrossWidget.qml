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
    readonly property real val1: telemetry ? telemetry.metricValue(slot1) : 64
    readonly property real val2: telemetry ? telemetry.metricValue(slot2) : 68
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0
    readonly property color col1: (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(slot1, pal.accent) : pal.accent
    readonly property color col2: (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(slot2, pal.accent) : pal.accent
    readonly property bool lowBatAlert: (telemetry && typeof telemetry.metricHasLowAlert === "function") ? (telemetry.metricHasLowAlert(slot1) || telemetry.metricHasLowAlert(slot2)) : false
    readonly property color alertTintColor: (telemetry && ("batteryAlertColor" in telemetry)) ? telemetry.batteryAlertColor : "#F2CE5B"

    onVal1Changed: pipeCrossCanvas.requestPaint()
    onVal2Changed: pipeCrossCanvas.requestPaint()
    onBatStateChanged: pipeCrossCanvas.requestPaint()
    onSlot1Changed: pipeCrossCanvas.requestPaint()
    onSlot2Changed: pipeCrossCanvas.requestPaint()
    onPalChanged: pipeCrossCanvas.requestPaint()
    onCompactChanged: pipeCrossCanvas.requestPaint()
    onWidthChanged: pipeCrossCanvas.requestPaint()
    onHeightChanged: pipeCrossCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: root.compact ? 11 : 15
        visible: root.lowBatAlert
        color: Qt.alpha(root.alertTintColor, 0.15)
    }

    Canvas {
        id: pipeCrossCanvas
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

            // Full pipe track (muted architectural grey)
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i < pts.length; i++)
                ctx.lineTo(pts[i].x, pts[i].y)
            ctx.lineWidth = lw
            ctx.lineCap = "butt"
            ctx.lineJoin = "round"
            ctx.strokeStyle = trackCol
            ctx.stroke()

            // Active filled segment from bottom stem up around U-turn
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

            // Exact Image 5 Bottom-Left tight-slit hairpin U-turn pipe geometry!
            const sc = Math.min(w / 156.0, h / (root.compact ? 48.0 : 146.0))
            const cx = w / 2
            const cy = root.compact ? (h * 0.50) : (h * 0.42)
            const lw = Math.max(6.0, 21.5 * sc)
            const slit = Math.max(1.2, 2.4 * sc)
            const loopR = lw / 2 + slit / 2          // Hairpin slit = exact 2.4px gap between top & bottom horizontal bars!
            const centerGap = Math.max(2.0, 4.0 * sc)
            const stemX = lw / 2 + centerGap / 2
            const elbowR = Math.max(3.5, 13.0 * sc)
            const armX = Math.max(12.0, 42.5 * sc)
            const topY = root.compact ? (cy - 17 * sc) : (10 * sc)
            const botY = root.compact ? (cy + 17 * sc) : (h - 10 * sc)
            const upperY = cy - loopR
            const lowerY = cy + loopR

            const trackCol = "rgba(255,255,255,0.26)"
            const leftCol = Qt.alpha(root.col1, 0.92)
            const rightCol = Qt.alpha(root.col2, 0.92)
            const diamondBase = (root.slot1 === "battery" && root.slot2 === "battery")
                ? root.col1
                : (root.lowBatAlert ? root.alertTintColor : root.pal.accent)
            const diamondCol = Qt.alpha(diamondBase, 0.92)

            // Left pipe: bottom pillar -> rounded 90-deg left elbow -> lower horizontal arm -> tight hairpin U-turn -> upper horizontal arm -> rounded 90-deg up elbow -> top stub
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

            // Right pipe: exact mirror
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

            // Crisp rotated square diamond in the exact center between the 4 curved elbows
            const dr = Math.max(2.6, 5.8 * sc)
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

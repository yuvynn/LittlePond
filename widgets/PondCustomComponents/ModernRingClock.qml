import QtQuick
import "../PondShared"

Item {
    id: root

    CustomCatalog { id: catalog }

    property PondStyle style: null
    property var telemetry: null
    property var config: ({})
    property bool compact: false

    readonly property var pal: catalog.getColorPreset(config.color || "accent")
    readonly property bool showSecondHand: config.showSecondHand !== false
    readonly property bool sweep: (config.movement || "sweep") === "sweep"

    readonly property real secVal: telemetry ? (sweep ? telemetry.smoothSeconds : telemetry.seconds) : 0
    readonly property real minVal: telemetry ? (telemetry.minutes + secVal / 60.0) : 0
    readonly property real hourVal: telemetry ? ((telemetry.hours % 12) + minVal / 60.0) : 0

    onSecValChanged: ringCanvas.requestPaint()
    onPalChanged: ringCanvas.requestPaint()
    onShowSecondHandChanged: ringCanvas.requestPaint()
    onCompactChanged: ringCanvas.requestPaint()
    onWidthChanged: ringCanvas.requestPaint()
    onHeightChanged: ringCanvas.requestPaint()

    Canvas {
        id: ringCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        function mixRgb(c1, c2, t) {
            const r = Math.round(c1[0] + (c2[0] - c1[0]) * t)
            const g = Math.round(c1[1] + (c2[1] - c1[1]) * t)
            const b = Math.round(c1[2] + (c2[2] - c1[2]) * t)
            return `rgb(${r},${g},${b})`
        }

        function sampleConicalStops(stops, u) {
            const t = ((u % 1) + 1) % 1
            for (let i = 0; i < stops.length - 1; i++) {
                if (t >= stops[i].p && t <= stops[i + 1].p) {
                    const span = Math.max(0.0001, stops[i + 1].p - stops[i].p)
                    return mixRgb(stops[i].c, stops[i + 1].c, (t - stops[i].p) / span)
                }
            }
            return mixRgb(stops[0].c, stops[0].c, 0)
        }

        // Signature white-stem + black-filled white-bordered rounded capsule hand
        function drawCapsuleHand(ctx, cx, cy, angleRad, stemEnd, tipEnd, pillWidth, compactMode) {
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(angleRad)

            if (compactMode) {
                ctx.beginPath()
                ctx.moveTo(0, 0)
                ctx.lineTo(tipEnd, 0)
                ctx.lineWidth = Math.max(1.8, pillWidth * 0.58)
                ctx.lineCap = "round"
                ctx.strokeStyle = "#FFFFFF"
                ctx.stroke()
                ctx.restore()
                return
            }

            // Thin crisp white stem
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(stemEnd + 2, 0)
            ctx.lineWidth = Math.max(1.6, pillWidth * 0.28)
            ctx.lineCap = "round"
            ctx.strokeStyle = "#FFFFFF"
            ctx.stroke()

            // Black capsule with crisp white outline
            const len = Math.max(4, tipEnd - stemEnd)
            const halfW = pillWidth / 2
            ctx.beginPath()
            ctx.roundedRect(stemEnd, -halfW, len, pillWidth, halfW, halfW)
            ctx.fillStyle = "#08080A"
            ctx.fill()
            ctx.lineWidth = Math.max(1.3, pillWidth * 0.22)
            ctx.strokeStyle = "#FFFFFF"
            ctx.stroke()

            ctx.restore()
        }

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            const size = Math.min(w, h)
            const cx = w / 2
            const cy = h / 2
            const r = root.compact ? (size * 0.42) : (size * 0.375)
            if (r <= 6) return

            ctx.clearRect(0, 0, w, h)

            // Outer ring: 12 crisp white hour dots + 48 fine radial grey minute dashes (exact close-up detail!)
            if (!root.compact) {
                for (let i = 0; i < 60; i++) {
                    const ang = (i * 6 - 90) * Math.PI / 180
                    if (i % 5 === 0) {
                        const cardinal = (i % 15 === 0)
                        ctx.beginPath()
                        ctx.arc(cx + Math.cos(ang) * (r * 0.96), cy + Math.sin(ang) * (r * 0.96), cardinal ? 1.85 : 1.45, 0, Math.PI * 2)
                        ctx.fillStyle = "#FFFFFF"
                        ctx.fill()
                    } else {
                        ctx.beginPath()
                        ctx.moveTo(cx + Math.cos(ang) * (r * 0.92), cy + Math.sin(ang) * (r * 0.92))
                        ctx.lineTo(cx + Math.cos(ang) * (r * 0.99), cy + Math.sin(ang) * (r * 0.99))
                        ctx.lineWidth = 1.0
                        ctx.lineCap = "round"
                        ctx.strokeStyle = "rgba(255,255,255,0.40)"
                        ctx.stroke()
                    }
                }
            }

            // Conical twilight gradient ring (HOLLOW center showing transparent frosted card!)
            const cid = root.config.color || "accent"
            let stops
            if (cid === "gold") {
                stops = [
                    { p: 0.00, c: [12, 11, 10] },
                    { p: 0.28, c: [56, 44, 22] },
                    { p: 0.50, c: [224, 186, 102] },
                    { p: 0.65, c: [248, 228, 178] },
                    { p: 0.80, c: [118, 86, 42] },
                    { p: 1.00, c: [12, 11, 10] }
                ]
            } else if (cid === "mint") {
                stops = [
                    { p: 0.00, c: [10, 14, 16] },
                    { p: 0.28, c: [22, 58, 56] },
                    { p: 0.52, c: [142, 224, 210] },
                    { p: 0.67, c: [216, 248, 240] },
                    { p: 0.82, c: [44, 96, 88] },
                    { p: 1.00, c: [10, 14, 16] }
                ]
            } else if (cid === "coral") {
                stops = [
                    { p: 0.00, c: [14, 11, 14] },
                    { p: 0.28, c: [76, 30, 48] },
                    { p: 0.52, c: [240, 134, 164] },
                    { p: 0.67, c: [252, 212, 206] },
                    { p: 0.82, c: [118, 52, 74] },
                    { p: 1.00, c: [14, 11, 14] }
                ]
            } else if (cid === "white") {
                stops = [
                    { p: 0.00, c: [14, 15, 18] },
                    { p: 0.30, c: [64, 68, 78] },
                    { p: 0.54, c: [220, 224, 234] },
                    { p: 0.68, c: [255, 255, 255] },
                    { p: 0.84, c: [88, 92, 104] },
                    { p: 1.00, c: [14, 15, 18] }
                ]
            } else {
                // Exact twilight close-up palette: ink black top -> deep cobalt right -> rosy lavender & ice blue bottom-left
                stops = [
                    { p: 0.00, c: [8, 10, 18] },
                    { p: 0.22, c: [16, 22, 54] },
                    { p: 0.38, c: [34, 42, 88] },
                    { p: 0.46, c: [188, 164, 182] },
                    { p: 0.58, c: [152, 182, 238] },
                    { p: 0.70, c: [186, 168, 198] },
                    { p: 0.80, c: [36, 42, 86] },
                    { p: 0.90, c: [14, 16, 34] },
                    { p: 1.00, c: [8, 10, 18] }
                ]
            }

            const ringR = root.compact ? r * 0.72 : r * 0.645
            const ringW = root.compact ? r * 0.24 : r * 0.255
            const segs = 120
            const step = (Math.PI * 2) / segs
            for (let i = 0; i < segs; i++) {
                const a0 = -Math.PI / 2 + i * step - 0.015
                const a1 = -Math.PI / 2 + (i + 1) * step + 0.015
                ctx.beginPath()
                ctx.arc(cx, cy, ringR, a0, a1, false)
                ctx.lineWidth = ringW
                ctx.lineCap = "butt"
                ctx.strokeStyle = sampleConicalStops(stops, i / segs)
                ctx.stroke()
            }

            // Hour & minute white-stem + black-capsule hands
            const hAng = (root.hourVal * 30 - 90) * Math.PI / 180
            drawCapsuleHand(ctx, cx, cy, hAng, r * 0.20, r * 0.58, r * 0.115, root.compact)

            const mAng = (root.minVal * 6 - 90) * Math.PI / 180
            drawCapsuleHand(ctx, cx, cy, mAng, r * 0.20, r * 0.92, r * 0.105, root.compact)

            // Slim crimson second hand
            if (root.showSecondHand) {
                const sAng = (root.secVal * 6 - 90) * Math.PI / 180
                ctx.beginPath()
                ctx.moveTo(cx - Math.cos(sAng) * (r * 0.22), cy - Math.sin(sAng) * (r * 0.22))
                ctx.lineTo(cx + Math.cos(sAng) * (r * 0.93), cy + Math.sin(sAng) * (r * 0.93))
                ctx.lineWidth = Math.max(1.2, r * 0.030)
                ctx.lineCap = "round"
                ctx.strokeStyle = "#EA3335"
                ctx.stroke()
            }

            // Red outer hub + solid black center pin
            ctx.beginPath()
            ctx.arc(cx, cy, Math.max(2.2, r * 0.088), 0, Math.PI * 2)
            ctx.fillStyle = "#EA3335"
            ctx.fill()
            ctx.beginPath()
            ctx.arc(cx, cy, Math.max(1.3, r * 0.052), 0, Math.PI * 2)
            ctx.fillStyle = "#08080A"
            ctx.fill()
        }
    }
}

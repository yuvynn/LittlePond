import QtQuick
import "../PondShared"

Item {
    id: root

    CustomCatalog { id: catalog }

    property PondStyle style: null
    property var telemetry: null
    property var config: ({})
    property bool compact: false

    readonly property var pal: catalog.getColorPreset(config.color || "dark")
    readonly property bool showSecondHand: config.showSecondHand !== false
    readonly property bool sweep: (config.movement || "tick") === "sweep"

    readonly property real secVal: telemetry ? (sweep ? telemetry.smoothSeconds : telemetry.seconds) : 0
    readonly property real minVal: telemetry ? (telemetry.minutes + secVal / 60.0) : 0
    readonly property real hourVal: telemetry ? ((telemetry.hours % 12) + minVal / 60.0) : 0

    onSecValChanged: bauhausCanvas.requestPaint()
    onPalChanged: bauhausCanvas.requestPaint()
    onShowSecondHandChanged: bauhausCanvas.requestPaint()
    onCompactChanged: bauhausCanvas.requestPaint()
    onWidthChanged: bauhausCanvas.requestPaint()
    onHeightChanged: bauhausCanvas.requestPaint()

    Canvas {
        id: bauhausCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        // Signature white-stem + black-filled white-bordered rounded capsule hand
        function drawCapsuleHand(ctx, cx, cy, angleRad, stemEnd, tipEnd, pillWidth, compactMode, rimCol) {
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(angleRad)

            if (compactMode) {
                ctx.beginPath()
                ctx.moveTo(0, 0)
                ctx.lineTo(tipEnd, 0)
                ctx.lineWidth = Math.max(1.8, pillWidth * 0.58)
                ctx.lineCap = "round"
                ctx.strokeStyle = rimCol
                ctx.stroke()
                ctx.restore()
                return
            }

            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(stemEnd + 2, 0)
            ctx.lineWidth = Math.max(1.6, pillWidth * 0.28)
            ctx.lineCap = "round"
            ctx.strokeStyle = rimCol
            ctx.stroke()

            const len = Math.max(4, tipEnd - stemEnd)
            const halfW = pillWidth / 2
            ctx.beginPath()
            ctx.roundedRect(stemEnd, -halfW, len, pillWidth, halfW, halfW)
            ctx.fillStyle = "#08080A"
            ctx.fill()
            ctx.lineWidth = Math.max(1.3, pillWidth * 0.22)
            ctx.strokeStyle = rimCol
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
            const r = root.compact ? (size * 0.42) : (size * 0.385)
            if (r <= 6) return

            ctx.clearRect(0, 0, w, h)

            // Soft circular dial disc
            ctx.beginPath()
            ctx.arc(cx, cy, r, 0, Math.PI * 2)
            ctx.fillStyle = (root.config.color || "dark") === "dark" ? "rgba(255,255,255,0.08)" : Qt.alpha(root.pal.dialBg, 0.90)
            ctx.fill()

            const fg = (root.config.color || "dark") === "dark" ? "#FFFFFF" : root.pal.dialFg
            const muted = (root.config.color || "dark") === "dark" ? "rgba(255,255,255,0.40)" : Qt.alpha(root.pal.dialFg, 0.38)

            // 12 thick hour bars + 48 fine minute ticks
            const count = root.compact ? 12 : 60
            for (let i = 0; i < count; i++) {
                const ang = (i * (360 / count) - 90) * Math.PI / 180
                const major = root.compact ? (i % 3 === 0) : (i % 5 === 0)
                const rOut = r * 0.92
                const rIn = major ? r * 0.755 : r * 0.825
                ctx.beginPath()
                ctx.moveTo(cx + Math.cos(ang) * rIn, cy + Math.sin(ang) * rIn)
                ctx.lineTo(cx + Math.cos(ang) * rOut, cy + Math.sin(ang) * rOut)
                ctx.lineWidth = major ? Math.max(1.8, r * 0.042) : Math.max(0.9, r * 0.019)
                ctx.lineCap = "butt"
                ctx.strokeStyle = major ? fg : muted
                ctx.stroke()
            }

            // Crisp geometric 12, 3, 6, 9 numerals
            if (!root.compact) {
                ctx.fillStyle = fg
                ctx.font = `500 ${Math.max(10, Math.round(r * 0.225))}px "${root.style ? root.style.bodyFontFamily : "Onest"}", sans-serif`
                ctx.textAlign = "center"
                ctx.textBaseline = "middle"
                const nr = r * 0.61
                ctx.fillText("12", cx, cy - nr)
                ctx.fillText("3",  cx + nr, cy)
                ctx.fillText("6",  cx, cy + nr)
                ctx.fillText("9",  cx - nr, cy)
            }

            // Hour & minute stem + black-filled white-rimmed capsule hands
            const hAng = (root.hourVal * 30 - 90) * Math.PI / 180
            drawCapsuleHand(ctx, cx, cy, hAng, r * 0.19, r * 0.54, r * 0.112, root.compact, fg)

            const mAng = (root.minVal * 6 - 90) * Math.PI / 180
            drawCapsuleHand(ctx, cx, cy, mAng, r * 0.19, r * 0.88, r * 0.104, root.compact, fg)

            // Full-radius crisp red second hand
            if (root.showSecondHand) {
                const sAng = (root.secVal * 6 - 90) * Math.PI / 180
                ctx.beginPath()
                ctx.moveTo(cx - Math.cos(sAng) * (r * 0.21), cy - Math.sin(sAng) * (r * 0.21))
                ctx.lineTo(cx + Math.cos(sAng) * (r * 0.92), cy + Math.sin(sAng) * (r * 0.92))
                ctx.lineWidth = Math.max(1.2, r * 0.032)
                ctx.lineCap = "butt"
                ctx.strokeStyle = root.pal.handAccent
                ctx.stroke()
            }

            // Red outer hub + solid black center pin
            ctx.beginPath()
            ctx.arc(cx, cy, Math.max(2.2, r * 0.084), 0, Math.PI * 2)
            ctx.fillStyle = root.pal.handAccent
            ctx.fill()
            ctx.beginPath()
            ctx.arc(cx, cy, Math.max(1.3, r * 0.050), 0, Math.PI * 2)
            ctx.fillStyle = "#08080A"
            ctx.fill()
        }
    }
}

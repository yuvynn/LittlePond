import QtQuick
import "../PondShared"

Item {
    id: root

    CustomCatalog { id: catalog }

    property PondStyle style: null
    property var telemetry: null
    property var config: ({})
    property bool compact: false

    readonly property var pal: catalog.getColorPreset(config.color || "white")
    readonly property bool showSecondHand: config.showSecondHand !== false
    readonly property bool sweep: (config.movement || "tick") === "sweep"
    readonly property string dialLeft: config.dialLeft || "gpu"
    readonly property string dialRight: config.dialRight || "cpu"
    readonly property string dialBottom: config.dialBottom || "ram"

    readonly property real secVal: telemetry ? (sweep ? telemetry.smoothSeconds : telemetry.seconds) : 0
    readonly property real minVal: telemetry ? (telemetry.minutes + secVal / 60.0) : 0
    readonly property real hourVal: telemetry ? ((telemetry.hours % 12) + minVal / 60.0) : 0
    readonly property real leftVal: telemetry ? telemetry.metricValue(dialLeft) : 40
    readonly property real rightVal: telemetry ? telemetry.metricValue(dialRight) : 25
    readonly property real bottomVal: telemetry ? telemetry.metricValue(dialBottom) : 65

    onSecValChanged: dialCanvas.requestPaint()
    onLeftValChanged: dialCanvas.requestPaint()
    onRightValChanged: dialCanvas.requestPaint()
    onBottomValChanged: dialCanvas.requestPaint()
    onPalChanged: dialCanvas.requestPaint()
    onShowSecondHandChanged: dialCanvas.requestPaint()
    onCompactChanged: dialCanvas.requestPaint()
    onWidthChanged: dialCanvas.requestPaint()
    onHeightChanged: dialCanvas.requestPaint()

    Canvas {
        id: dialCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        // Signature Chronograph lollipop hand: thin black stem + thick white rounded capsule with crisp black border
        function drawChronoHand(ctx, cx, cy, angleRad, stemEnd, tipEnd, pillWidth, compactMode, inkCol) {
            ctx.save()
            ctx.translate(cx, cy)
            ctx.rotate(angleRad)

            if (compactMode) {
                ctx.beginPath()
                ctx.moveTo(0, 0)
                ctx.lineTo(tipEnd, 0)
                ctx.lineWidth = Math.max(1.8, pillWidth * 0.6)
                ctx.lineCap = "round"
                ctx.strokeStyle = inkCol
                ctx.stroke()
                ctx.restore()
                return
            }

            // Thin black stem from center to capsule start
            ctx.beginPath()
            ctx.moveTo(0, 0)
            ctx.lineTo(stemEnd + 2, 0)
            ctx.lineWidth = Math.max(1.8, pillWidth * 0.34)
            ctx.lineCap = "round"
            ctx.strokeStyle = "#0B0B0D"
            ctx.stroke()

            // Rounded white capsule pill with crisp black border
            const len = Math.max(4, tipEnd - stemEnd)
            const halfW = pillWidth / 2
            ctx.beginPath()
            ctx.roundedRect(stemEnd, -halfW, len, pillWidth, halfW, halfW)
            ctx.fillStyle = "#FFFFFF"
            ctx.fill()
            ctx.lineWidth = Math.max(1.4, pillWidth * 0.24)
            ctx.strokeStyle = "#0B0B0D"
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
            // Equal 11.5% spacing on left, right, top, and bottom matching design close-up
            const r = root.compact ? (size * 0.42) : (size * 0.385)
            if (r <= 6) return

            ctx.clearRect(0, 0, w, h)

            const bezelFill = root.pal.dialBg
            const inkColor = root.pal.dialFg
            const handRed = root.pal.handAccent

            if (!root.compact) {
                // Hollow outer bezel ring ONLY (inner center remains transparent showing frosted card!)
                const innerR = r * 0.715
                const ringMidR = (r + innerR) * 0.5
                ctx.beginPath()
                ctx.arc(cx, cy, ringMidR, 0, Math.PI * 2)
                ctx.lineWidth = r - innerR
                ctx.strokeStyle = bezelFill
                ctx.stroke()

                // Crisp serif Roman numerals with exact orientation from design
                const romans = [
                    { txt: "XII",  deg: 0,    rot: 0 },
                    { txt: "I",    deg: 30,   rot: 30 },
                    { txt: "II",   deg: 60,   rot: 60 },
                    { txt: "III",  deg: 90,   rot: 90 },
                    { txt: "IIII", deg: 120,  rot: 120 },
                    { txt: "V",    deg: 150,  rot: 150 },
                    { txt: "VI",   deg: 180,  rot: 0 },
                    { txt: "VII",  deg: 210,  rot: 30 },
                    { txt: "VIII", deg: 240,  rot: 60 },
                    { txt: "IX",   deg: 270,  rot: -90 },
                    { txt: "X",    deg: 300,  rot: -60 },
                    { txt: "XI",   deg: 330,  rot: -30 }
                ]
                ctx.fillStyle = inkColor
                ctx.font = `400 ${Math.max(8, Math.round(r * 0.215))}px "Times New Roman", Georgia, serif`
                ctx.textAlign = "center"
                ctx.textBaseline = "middle"
                const numR = r * 0.858
                for (let i = 0; i < romans.length; i++) {
                    const item = romans[i]
                    const rad = (item.deg - 90) * Math.PI / 180
                    ctx.save()
                    ctx.translate(cx + Math.cos(rad) * numR, cy + Math.sin(rad) * numR)
                    ctx.rotate(item.rot * Math.PI / 180)
                    ctx.fillText(item.txt, 0, 0.5)
                    ctx.restore()
                }

                // 3 Distinct Subdials (each with its exact tick style from design close-up!)
                const subR = r * 0.218
                const subs = [
                    { x: cx - r * 0.37, y: cy + r * 0.005, val: root.leftVal,   kind: "dash",   needle: "#0B0B0D", hollowPivot: true },
                    { x: cx + r * 0.37, y: cy + r * 0.005, val: root.rightVal,  kind: "circle", needle: handRed,   hollowPivot: false },
                    { x: cx,            y: cy + r * 0.435, val: root.bottomVal, kind: "dot",    needle: handRed,   hollowPivot: false }
                ]

                for (let s = 0; s < subs.length; s++) {
                    const sd = subs[s]
                    ctx.beginPath()
                    ctx.arc(sd.x, sd.y, subR, 0, Math.PI * 2)
                    ctx.fillStyle = "#FFFFFF"
                    ctx.fill()
                    ctx.lineWidth = Math.max(1.2, r * 0.024)
                    ctx.strokeStyle = "#0B0B0D"
                    ctx.stroke()

                    for (let d = 0; d < 12; d++) {
                        const a = (d * 30 - 90) * Math.PI / 180
                        if (sd.kind === "dash") {
                            ctx.beginPath()
                            ctx.moveTo(sd.x + Math.cos(a) * (subR * 0.68), sd.y + Math.sin(a) * (subR * 0.68))
                            ctx.lineTo(sd.x + Math.cos(a) * (subR * 0.85), sd.y + Math.sin(a) * (subR * 0.85))
                            ctx.lineWidth = Math.max(0.9, r * 0.016)
                            ctx.strokeStyle = "#121215"
                            ctx.stroke()
                        } else if (sd.kind === "circle") {
                            ctx.beginPath()
                            ctx.arc(sd.x + Math.cos(a) * (subR * 0.77), sd.y + Math.sin(a) * (subR * 0.77), Math.max(0.85, subR * 0.075), 0, Math.PI * 2)
                            ctx.fillStyle = "#FFFFFF"
                            ctx.fill()
                            ctx.lineWidth = Math.max(0.65, r * 0.011)
                            ctx.strokeStyle = "#121215"
                            ctx.stroke()
                        } else {
                            ctx.beginPath()
                            ctx.arc(sd.x + Math.cos(a) * (subR * 0.79), sd.y + Math.sin(a) * (subR * 0.79), Math.max(0.65, subR * 0.055), 0, Math.PI * 2)
                            ctx.fillStyle = "#121215"
                            ctx.fill()
                        }
                    }

                    // Subdial needle
                    const nAng = ((sd.val / 100.0) * 300 - 150 - 90) * Math.PI / 180
                    ctx.beginPath()
                    ctx.moveTo(sd.x, sd.y)
                    ctx.lineTo(sd.x + Math.cos(nAng) * (subR * 0.56), sd.y + Math.sin(nAng) * (subR * 0.56))
                    ctx.lineWidth = Math.max(1.2, r * 0.022)
                    ctx.lineCap = "round"
                    ctx.strokeStyle = sd.needle
                    ctx.stroke()

                    ctx.beginPath()
                    ctx.arc(sd.x, sd.y, Math.max(1.5, subR * 0.14), 0, Math.PI * 2)
                    if (sd.hollowPivot) {
                        ctx.fillStyle = "#FFFFFF"
                        ctx.fill()
                        ctx.lineWidth = Math.max(0.9, r * 0.016)
                        ctx.strokeStyle = "#0B0B0D"
                        ctx.stroke()
                    } else {
                        ctx.fillStyle = sd.needle
                        ctx.fill()
                    }
                }
            } else {
                // Compact mode clean ring
                ctx.beginPath()
                ctx.arc(cx, cy, r, 0, Math.PI * 2)
                ctx.fillStyle = bezelFill
                ctx.fill()
                for (let i = 0; i < 12; i++) {
                    const ang = (i * 30 - 90) * Math.PI / 180
                    ctx.beginPath()
                    ctx.moveTo(cx + Math.cos(ang) * (r * 0.74), cy + Math.sin(ang) * (r * 0.74))
                    ctx.lineTo(cx + Math.cos(ang) * (r * 0.90), cy + Math.sin(ang) * (r * 0.90))
                    ctx.lineWidth = (i % 3 === 0) ? 1.5 : 0.8
                    ctx.strokeStyle = inkColor
                    ctx.stroke()
                }
            }

            // Hour & minute lollipop capsule hands
            const hAng = (root.hourVal * 30 - 90) * Math.PI / 180
            drawChronoHand(ctx, cx, cy, hAng, r * 0.18, r * 0.56, r * 0.115, root.compact, inkColor)

            const mAng = (root.minVal * 6 - 90) * Math.PI / 180
            drawChronoHand(ctx, cx, cy, mAng, r * 0.18, r * 0.89, r * 0.105, root.compact, inkColor)

            // Red chronograph spear second hand (flat tail + thin shaft + diamond spear tip)
            if (root.showSecondHand) {
                const sAng = (root.secVal * 6 - 90) * Math.PI / 180
                ctx.save()
                ctx.translate(cx, cy)
                ctx.rotate(sAng + Math.PI / 2)

                // Shaft from short flat tail to spear base
                ctx.beginPath()
                ctx.moveTo(0, r * 0.17)
                ctx.lineTo(0, -r * 0.70)
                ctx.lineWidth = Math.max(1.2, r * 0.032)
                ctx.lineCap = "butt"
                ctx.strokeStyle = handRed
                ctx.stroke()

                // Elongated red diamond spearhead at tip
                ctx.beginPath()
                ctx.moveTo(0, -r * 0.94)
                ctx.lineTo(r * 0.064, -r * 0.72)
                ctx.lineTo(0, -r * 0.59)
                ctx.lineTo(-r * 0.064, -r * 0.72)
                ctx.closePath()
                ctx.fillStyle = handRed
                ctx.fill()

                ctx.restore()
            }

            // Center pivot: solid red outer ring + solid black inner dot
            ctx.beginPath()
            ctx.arc(cx, cy, Math.max(2.2, r * 0.082), 0, Math.PI * 2)
            ctx.fillStyle = handRed
            ctx.fill()
            ctx.beginPath()
            ctx.arc(cx, cy, Math.max(1.3, r * 0.048), 0, Math.PI * 2)
            ctx.fillStyle = "#08080A"
            ctx.fill()
        }
    }
}

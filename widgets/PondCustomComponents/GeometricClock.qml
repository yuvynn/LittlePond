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
    readonly property bool hour24: !!config.hour24
    readonly property bool sweep: (config.movement || "sweep") === "sweep"

    readonly property int hoursRaw: telemetry ? telemetry.hours : 2
    readonly property int minsRaw: telemetry ? telemetry.minutes : 13
    readonly property real secVal: telemetry ? (sweep ? telemetry.smoothSeconds : telemetry.seconds) : 0

    readonly property string timeStr: {
        const h = hour24 ? hoursRaw : ((hoursRaw % 12) === 0 ? 12 : (hoursRaw % 12))
        const m = minsRaw < 10 ? ("0" + minsRaw) : String(minsRaw)
        return `${h}:${m}`
    }

    onSecValChanged: geoCanvas.requestPaint()
    onMinsRawChanged: geoCanvas.requestPaint()
    onPalChanged: geoCanvas.requestPaint()
    onCompactChanged: geoCanvas.requestPaint()
    onWidthChanged: geoCanvas.requestPaint()
    onHeightChanged: geoCanvas.requestPaint()

    Canvas {
        id: geoCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        function drawSquare(ctx, cx, cy, halfDiag, rotRad, stroke, lw) {
            ctx.beginPath()
            for (let i = 0; i < 4; i++) {
                const a = rotRad + i * (Math.PI / 2)
                const x = cx + Math.cos(a) * halfDiag
                const y = cy + Math.sin(a) * halfDiag
                if (i === 0) ctx.moveTo(x, y)
                else ctx.lineTo(x, y)
            }
            ctx.closePath()
            ctx.lineWidth = lw
            ctx.strokeStyle = stroke
            ctx.stroke()
        }

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            const size = Math.min(w, h)
            const cx = w / 2
            const cy = h / 2
            if (size <= 16) return

            ctx.clearRect(0, 0, w, h)

            const accent = root.pal.accent

            if (root.compact) {
                const rc = size * 0.43
                // Compact: outer faint circle + 24 ticks + bright rotated square
                ctx.beginPath()
                ctx.arc(cx, cy, rc, 0, Math.PI * 2)
                ctx.lineWidth = 0.75
                ctx.strokeStyle = Qt.alpha(accent, 0.22)
                ctx.stroke()

                for (let i = 0; i < 24; i++) {
                    const a = (i * 15 - 90) * Math.PI / 180
                    ctx.beginPath()
                    ctx.moveTo(cx + Math.cos(a) * (rc * 0.80), cy + Math.sin(a) * (rc * 0.80))
                    ctx.lineTo(cx + Math.cos(a) * (rc * 0.92), cy + Math.sin(a) * (rc * 0.92))
                    ctx.lineWidth = 0.9
                    ctx.strokeStyle = Qt.alpha(accent, 0.65)
                    ctx.stroke()
                }

                const rot = (root.secVal / 60.0) * (Math.PI / 2) + 0.42
                drawSquare(ctx, cx, cy, rc * 0.66, rot, Qt.alpha(accent, 0.85), 1.1)
                return
            }

            // Exact measured proportions from Sacred Geometry reference (relative to card size)
            const rOuter   = size * 0.375
            const rTickOut = size * 0.344
            const rTickIn  = size * 0.318
            const rMid     = size * 0.294
            const rInner   = rMid / Math.SQRT2   // ~0.208 * size: exact inscribed circle of outer square & circumcircle of inner square

            const faintStroke = Qt.alpha(accent, 0.22)
            const faintLw = Math.max(0.85, size * 0.0058)

            // 1. Outer hairline circle framing the tick ring
            ctx.beginPath()
            ctx.arc(cx, cy, rOuter, 0, Math.PI * 2)
            ctx.lineWidth = faintLw
            ctx.strokeStyle = faintStroke
            ctx.stroke()

            // 2. 60 crisp radial ticks between rTickIn and rTickOut
            ctx.lineWidth = Math.max(1.15, size * 0.0085)
            ctx.lineCap = "butt"
            ctx.strokeStyle = Qt.alpha(accent, 0.72)
            for (let i = 0; i < 60; i++) {
                const a = (i * 6 - 90) * Math.PI / 180
                ctx.beginPath()
                ctx.moveTo(cx + Math.cos(a) * rTickIn, cy + Math.sin(a) * rTickIn)
                ctx.lineTo(cx + Math.cos(a) * rTickOut, cy + Math.sin(a) * rTickOut)
                ctx.stroke()
            }

            // 3. Middle hairline circle inside the ticks
            ctx.beginPath()
            ctx.arc(cx, cy, rMid, 0, Math.PI * 2)
            ctx.lineWidth = faintLw
            ctx.strokeStyle = faintStroke
            ctx.stroke()

            // Unified rotation angle (matches reference tilt ~ -66 deg at rest, rotating smoothly with seconds)
            const theta = -Math.PI / 2 + 0.42 + (root.secVal / 60.0) * (Math.PI / 2)

            // 4. Outer faint square inscribed in rMid (rotated +45 deg so sides are tangent to rInner at inner square corners)
            drawSquare(ctx, cx, cy, rMid, theta + Math.PI / 4, faintStroke, faintLw)

            // 5. Inner faint circle inscribed in outer square & passing through all 4 corners of focal square
            ctx.beginPath()
            ctx.arc(cx, cy, rInner, 0, Math.PI * 2)
            ctx.lineWidth = faintLw
            ctx.strokeStyle = faintStroke
            ctx.stroke()

            // 6. 4 faint radial connector segments from each focal square corner (rInner) outward to rMid
            ctx.lineWidth = faintLw
            ctx.strokeStyle = faintStroke
            for (let k = 0; k < 4; k++) {
                const a = theta + k * (Math.PI / 2)
                ctx.beginPath()
                ctx.moveTo(cx + Math.cos(a) * rInner, cy + Math.sin(a) * rInner)
                ctx.lineTo(cx + Math.cos(a) * rMid, cy + Math.sin(a) * rMid)
                ctx.stroke()
            }

            // 7. Bright crisp focal inner square inscribed in rInner
            drawSquare(ctx, cx, cy, rInner, theta, Qt.alpha(accent, 0.82), Math.max(1.3, size * 0.0095))
        }
    }

    Text {
        anchors.centerIn: parent
        text: root.timeStr
        color: root.pal.accent
        renderType: Text.QtRendering
        font.family: root.style ? root.style.bodyFontFamily : "Onest"
        font.pixelSize: root.compact ? 10 : Math.max(12, Math.round(Math.min(root.width, root.height) * 0.092))
        font.weight: Font.Medium
    }
}

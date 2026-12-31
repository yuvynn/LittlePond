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

    readonly property real val1: telemetry ? telemetry.metricValue(slot1) : 34
    readonly property real val2: telemetry ? telemetry.metricValue(slot2) : 28
    readonly property real val3: telemetry ? telemetry.metricValue(slot3) : 40
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0

    function slotColor(key: string): color {
        return (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(key, pal.accent) : pal.accent
    }

    function slotLowAlert(key: string): bool {
        return (telemetry && typeof telemetry.metricHasLowAlert === "function") ? telemetry.metricHasLowAlert(key) : false
    }

    onVal1Changed: cubesCanvas.requestPaint()
    onVal2Changed: cubesCanvas.requestPaint()
    onVal3Changed: cubesCanvas.requestPaint()
    onBatStateChanged: cubesCanvas.requestPaint()
    onSlot1Changed: cubesCanvas.requestPaint()
    onSlot2Changed: cubesCanvas.requestPaint()
    onSlot3Changed: cubesCanvas.requestPaint()
    onPalChanged: cubesCanvas.requestPaint()
    onCompactChanged: cubesCanvas.requestPaint()
    onWidthChanged: cubesCanvas.requestPaint()
    onHeightChanged: cubesCanvas.requestPaint()

    Canvas {
        id: cubesCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        function drawIsoCube(ctx, cx, bottomY, rx, ry, fullH, frac, accent, isCylinder) {
            const clampedFrac = Math.max(0.08, Math.min(0.96, frac))
            const fillH = Math.max(3, fullH * clampedFrac)
            const topY = bottomY - fullH
            const fillTopY = bottomY - fillH
            const wireCol = Qt.alpha(accent, 0.82)
            const fillCol = Qt.alpha(accent, 0.90)
            const lw = Math.max(1.25, rx * 0.105)

            if (isCylinder) {
                // 1. Unfilled upper wireframe shell (stops cleanly at liquid surface)
                ctx.strokeStyle = wireCol
                ctx.lineWidth = lw
                ctx.lineCap = "butt"
                ctx.beginPath()
                ctx.moveTo(cx - rx, topY); ctx.lineTo(cx - rx, fillTopY)
                ctx.moveTo(cx + rx, topY); ctx.lineTo(cx + rx, fillTopY)
                ctx.stroke()

                ctx.beginPath()
                ctx.ellipse(cx - rx, topY - ry, rx * 2, ry * 2)
                ctx.stroke()

                // 2. Seamless flat solid liquid fill (side body + bottom oval + top oval)
                ctx.fillStyle = fillCol
                ctx.fillRect(cx - rx, fillTopY, rx * 2, bottomY - fillTopY)
                ctx.beginPath()
                ctx.ellipse(cx - rx, bottomY - ry, rx * 2, ry * 2)
                ctx.fill()
                ctx.beginPath()
                ctx.ellipse(cx - rx, fillTopY - ry, rx * 2, ry * 2)
                ctx.fill()

                // 3. Single crisp black front half-ellipse arc separating top liquid oval from front wall (parametric, zero glitch)
                ctx.beginPath()
                const steps = 36
                for (let s = 0; s <= steps; s++) {
                    const ang = (s / steps) * Math.PI
                    const px = cx + Math.cos(ang) * (rx - lw * 0.25)
                    const py = fillTopY + Math.sin(ang) * ry
                    if (s === 0) ctx.moveTo(px, py)
                    else ctx.lineTo(px, py)
                }
                ctx.lineWidth = lw * 1.05
                ctx.lineCap = "round"
                ctx.strokeStyle = "#08080A"
                ctx.stroke()
                return
            }

            // Isometric Cube:
            // 1. Unfilled upper wireframe (top diamond + 3 visible front edges down to liquid level)
            ctx.strokeStyle = wireCol
            ctx.lineWidth = lw
            ctx.lineJoin = "miter"
            ctx.lineCap = "butt"
            ctx.beginPath()
            ctx.moveTo(cx, topY - ry)
            ctx.lineTo(cx + rx, topY)
            ctx.lineTo(cx, topY + ry)
            ctx.lineTo(cx - rx, topY)
            ctx.closePath()
            ctx.stroke()

            ctx.beginPath()
            ctx.moveTo(cx - rx, topY); ctx.lineTo(cx - rx, fillTopY)
            ctx.moveTo(cx + rx, topY); ctx.lineTo(cx + rx, fillTopY)
            ctx.moveTo(cx, topY + ry); ctx.lineTo(cx, fillTopY + ry)
            ctx.stroke()

            // 2. Solid flat filled front 2 faces (no translucent roof diamond, matching reference 1:1)
            ctx.fillStyle = fillCol
            ctx.beginPath()
            ctx.moveTo(cx - rx, fillTopY)
            ctx.lineTo(cx, fillTopY + ry)
            ctx.lineTo(cx + rx, fillTopY)
            ctx.lineTo(cx + rx, bottomY)
            ctx.lineTo(cx, bottomY + ry)
            ctx.lineTo(cx - rx, bottomY)
            ctx.closePath()
            ctx.fill()

            // 3. Single crisp pure-black center vertical ridge inside the filled region
            ctx.beginPath()
            ctx.moveTo(cx, fillTopY + ry)
            ctx.lineTo(cx, bottomY + ry)
            ctx.lineWidth = lw * 1.05
            ctx.lineCap = "butt"
            ctx.strokeStyle = "#08080A"
            ctx.stroke()
        }

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            ctx.clearRect(0, 0, w, h)
            if (w <= 16 || h <= 16) return

            if (root.compact) {
                const col1 = root.slotColor(root.slot1)
                if (root.slotLowAlert(root.slot1)) {
                    ctx.beginPath()
                    ctx.roundedRect(3, 3, w - 6, h - 6, 11, 11)
                    ctx.fillStyle = Qt.alpha(col1, 0.15)
                    ctx.fill()
                }
                const crx = Math.min(11.5, w * 0.25)
                const cry = crx * 0.555
                const cfullH = crx * 1.80
                drawIsoCube(ctx, w / 2, h * 0.5 + cfullH * 0.5 - cry * 0.1, crx, cry, cfullH, root.val1 / 100.0, col1, false)
                return
            }

            // Exact proportions measured from close-up reference (cx at 24%, 50%, 76%)
            const cubeRx = Math.min(w * 0.089, h * 0.178)
            const cubeRy = cubeRx * 0.555
            const cubeFullH = cubeRx * 1.81
            const cubeBottomY = h * 0.635 - cubeRy

            const cylRx = cubeRx * 0.88
            const cylRy = cylRx * 0.575
            const cylFullH = cubeFullH * 0.985
            const cylBottomY = h * 0.638 - cylRy

            const col1 = root.slotColor(root.slot1)
            const col2 = root.slotColor(root.slot2)
            const col3 = root.slotColor(root.slot3)
            const cxs = [w * 0.238, w * 0.500, w * 0.762]
            const keys = [root.slot1, root.slot2, root.slot3]
            const cols = [col1, col2, col3]
            const colBoxW = w * 0.26
            for (let i = 0; i < 3; i++) {
                if (root.slotLowAlert(keys[i])) {
                    ctx.beginPath()
                    ctx.roundedRect(cxs[i] - colBoxW * 0.5, 5, colBoxW, h - 10, 8, 8)
                    ctx.fillStyle = Qt.alpha(cols[i], 0.15)
                    ctx.fill()
                }
            }

            drawIsoCube(ctx, w * 0.238, cubeBottomY, cubeRx, cubeRy, cubeFullH, root.val1 / 100.0, col1, false)
            drawIsoCube(ctx, w * 0.500, cylBottomY,  cylRx,  cylRy,  cylFullH,  root.val2 / 100.0, col2, true)
            drawIsoCube(ctx, w * 0.762, cubeBottomY, cubeRx, cubeRy, cubeFullH, root.val3 / 100.0, col3, false)
        }
    }

    // Crisp QML labels aligned directly below each vessel (matching reference 72.5%..81%)
    Repeater {
        model: root.compact ? 0 : 3
        delegate: Text {
            required property int index
            readonly property string slotKey: index === 0 ? root.slot1 : (index === 1 ? root.slot2 : root.slot3)
            readonly property real cxFrac: index === 0 ? 0.238 : (index === 1 ? 0.500 : 0.762)
            x: Math.round(root.width * cxFrac - implicitWidth * 0.5)
            y: Math.round(root.height * 0.765 - implicitHeight * 0.5)
            text: root.telemetry ? root.telemetry.metricLabel(slotKey) : slotKey.toUpperCase()
            color: root.slotColor(slotKey)
            opacity: 0.94
            renderType: Text.QtRendering
            font.family: root.style ? root.style.bodyFontFamily : "Onest"
            font.pixelSize: Math.max(9, Math.round(root.height * 0.14))
            font.weight: Font.Medium
            font.letterSpacing: 0.3
        }
    }
}

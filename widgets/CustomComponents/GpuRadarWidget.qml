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
    readonly property string metricKey: config.metric || "gpu"
    readonly property real value: telemetry ? telemetry.metricValue(metricKey) : 60
    readonly property string labelStr: telemetry ? telemetry.metricLabel(metricKey) : "GPU"
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0
    readonly property color activeAccent: (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(metricKey, pal.accent) : pal.accent
    readonly property bool lowBatAlert: (telemetry && typeof telemetry.metricHasLowAlert === "function") ? telemetry.metricHasLowAlert(metricKey) : false

    onValueChanged: radarCanvas.requestPaint()
    onBatStateChanged: radarCanvas.requestPaint()
    onMetricKeyChanged: radarCanvas.requestPaint()
    onPalChanged: radarCanvas.requestPaint()
    onCompactChanged: radarCanvas.requestPaint()
    onWidthChanged: radarCanvas.requestPaint()
    onHeightChanged: radarCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: root.compact ? 11 : 14
        visible: root.lowBatAlert
        color: Qt.alpha(root.activeAccent, 0.15)
    }

    Text {
        visible: !root.compact
        x: 11
        y: 8
        text: root.labelStr
        color: (root.metricKey === "battery" && root.batState > 0)
            ? Qt.alpha(root.activeAccent, 0.95)
            : Qt.alpha(root.style ? root.style.text : "#FFFFFF", 0.90)
        font.family: root.style ? root.style.bodyFontFamily : "Onest"
        font.pixelSize: 12
        font.weight: Font.Medium
    }

    Text {
        visible: !root.compact
        anchors.right: parent.right
        anchors.rightMargin: 11
        y: 8
        text: String(Math.round(root.value))
        color: (root.metricKey === "battery" && root.batState > 0)
            ? Qt.alpha(root.activeAccent, 0.95)
            : Qt.alpha(root.style ? root.style.text : "#FFFFFF", 0.90)
        font.family: root.style ? root.style.bodyFontFamily : "Onest"
        font.pixelSize: 12
        font.weight: Font.Medium
    }

    Canvas {
        id: radarCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            ctx.clearRect(0, 0, w, h)
            if (w <= 10 || h <= 10) return

            const accent = root.activeAccent
            const lineCol = "rgba(255,255,255,0.52)"

            if (root.compact) {
                const cx = w / 2
                const cy = h / 2
                const r = Math.min(w, h) / 2 - 7
                ctx.beginPath()
                ctx.arc(cx, cy, r, Math.PI * 0.75, Math.PI * 2.25)
                ctx.lineWidth = 3.2
                ctx.lineCap = "round"
                ctx.strokeStyle = "rgba(255,255,255,0.18)"
                ctx.stroke()

                const frac = Math.max(0.02, Math.min(1, root.value / 100.0))
                ctx.beginPath()
                ctx.arc(cx, cy, r, Math.PI * 0.75, Math.PI * 0.75 + Math.PI * 1.5 * frac)
                ctx.lineWidth = 3.2
                ctx.lineCap = "round"
                ctx.strokeStyle = accent
                ctx.stroke()
                return
            }

            // Exact Image 5 Row 3 Left Radar Gauge:
            // 4 concentric semicircles + SINGLE vertical center spoke + bold outer progress sweep + 3 bottom dots
            const cx = w / 2
            const baseY = h - 11
            const maxR = Math.min(w * 0.435, h - 22)
            const bandInner = maxR * 0.74
            const innerCore = maxR * 0.25
            const frac = Math.max(0.02, Math.min(1, root.value / 100.0))

            // Bold outer progress arc fill
            const sweepEnd = Math.PI + Math.PI * frac
            ctx.beginPath()
            ctx.arc(cx, baseY, maxR, Math.PI, sweepEnd, false)
            ctx.arc(cx, baseY, bandInner, sweepEnd, Math.PI, true)
            ctx.closePath()
            ctx.fillStyle = Qt.alpha(accent, 0.92)
            ctx.fill()

            // 4 concentric semicircles
            const rings = [1.0, 0.74, 0.50, 0.25]
            for (let i = 0; i < rings.length; i++) {
                ctx.beginPath()
                ctx.arc(cx, baseY, maxR * rings[i], Math.PI, Math.PI * 2, false)
                ctx.lineWidth = 1.0
                ctx.strokeStyle = lineCol
                ctx.stroke()
            }

            // Horizontal baseline across the two wings (outside innerCore)
            ctx.beginPath()
            ctx.moveTo(cx - maxR, baseY)
            ctx.lineTo(cx - innerCore, baseY)
            ctx.moveTo(cx + innerCore, baseY)
            ctx.lineTo(cx + maxR, baseY)
            ctx.lineWidth = 1.0
            ctx.strokeStyle = lineCol
            ctx.stroke()

            // Single crisp vertical center spoke from innermost dome to top of outer arc
            ctx.beginPath()
            ctx.moveTo(cx, baseY - innerCore)
            ctx.lineTo(cx, baseY - maxR)
            ctx.lineWidth = 1.0
            ctx.strokeStyle = lineCol
            ctx.stroke()

            // 3 tiny status dots along bottom center inside innermost dome
            const filledCount = root.value >= 75 ? 3 : (root.value >= 35 ? 2 : 1)
            for (let d = 0; d < 3; d++) {
                const dx = cx + (d - 1) * 7.5
                const dy = baseY - 2.5
                ctx.beginPath()
                ctx.arc(dx, dy, 1.9, 0, Math.PI * 2)
                if (d < filledCount) {
                    ctx.fillStyle = accent
                    ctx.fill()
                } else {
                    ctx.strokeStyle = "rgba(255,255,255,0.75)"
                    ctx.lineWidth = 1.0
                    ctx.stroke()
                }
            }
        }
    }

    Text {
        visible: root.compact
        anchors.centerIn: parent
        text: String(Math.round(root.value))
        color: (root.metricKey === "battery" && root.batState > 0)
            ? root.activeAccent
            : (root.style ? root.style.text : "#FFFFFF")
        font.family: root.style ? root.style.monoFontFamily : "Consolas"
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }
}

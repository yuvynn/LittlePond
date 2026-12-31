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
    readonly property bool hour24: !!config.hour24
    readonly property string metricKey: config.metric || "battery"

    readonly property int hoursRaw: telemetry ? telemetry.hours : 7
    readonly property int minsRaw: telemetry ? telemetry.minutes : 21
    readonly property int secsRaw: telemetry ? telemetry.seconds : 0
    readonly property real metricVal: telemetry ? telemetry.metricValue(metricKey) : 80
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0

    readonly property string timeStr: {
        const h = hour24 ? hoursRaw : ((hoursRaw % 12) === 0 ? 12 : (hoursRaw % 12))
        const m = minsRaw < 10 ? ("0" + minsRaw) : String(minsRaw)
        return `${h}:${m}`
    }

    onSecsRawChanged: orbitCanvas.requestPaint()
    onMinsRawChanged: orbitCanvas.requestPaint()
    onMetricValChanged: orbitCanvas.requestPaint()
    onBatStateChanged: orbitCanvas.requestPaint()
    onMetricKeyChanged: orbitCanvas.requestPaint()
    onPalChanged: orbitCanvas.requestPaint()
    onCompactChanged: orbitCanvas.requestPaint()
    onWidthChanged: orbitCanvas.requestPaint()
    onHeightChanged: orbitCanvas.requestPaint()

    Canvas {
        id: orbitCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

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

            const ticks = root.compact ? 24 : 60
            for (let i = 0; i < ticks; i++) {
                const ang = (i * (360 / ticks) - 90) * Math.PI / 180
                const major = (i % (root.compact ? 6 : 5) === 0)
                const r1 = r * (major ? 0.81 : 0.855)
                const r2 = r * 0.96
                ctx.beginPath()
                ctx.moveTo(cx + Math.cos(ang) * r1, cy + Math.sin(ang) * r1)
                ctx.lineTo(cx + Math.cos(ang) * r2, cy + Math.sin(ang) * r2)
                ctx.lineWidth = major ? 1.6 : 0.9
                ctx.strokeStyle = major ? "rgba(255,255,255,0.92)" : "rgba(255,255,255,0.34)"
                ctx.stroke()
            }

            if (!root.compact) {
                const dotR = r * 0.625
                ctx.beginPath()
                ctx.arc(cx, cy - dotR, Math.max(3.4, r * 0.088), 0, Math.PI * 2)
                ctx.fillStyle = root.style ? root.style.accent : "#CBA6F7"
                ctx.fill()

                ctx.beginPath()
                ctx.arc(cx, cy + dotR, Math.max(1.9, r * 0.040), 0, Math.PI * 2)
                ctx.fillStyle = (root.metricKey === "battery" && root.telemetry && typeof root.telemetry.metricColor === "function")
                    ? root.telemetry.metricColor("battery", "#FFFFFF")
                    : (root.metricVal > 20 ? "#B0FF4F" : "#FF6B6B")
                ctx.fill()
            }

            const centerR = root.compact ? r * 0.68 : r * 0.42
            ctx.beginPath()
            ctx.arc(cx, cy, centerR, 0, Math.PI * 2)
            ctx.fillStyle = root.pal.dialBg
            ctx.fill()
        }
    }

    Text {
        anchors.centerIn: parent
        text: root.timeStr
        color: root.pal.dialFg
        font.family: root.style ? root.style.bodyFontFamily : "Onest"
        font.pixelSize: root.compact ? 10 : Math.max(12, Math.round(Math.min(root.width, root.height) * 0.108))
        font.weight: Font.Medium
    }
}

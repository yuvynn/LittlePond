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
    readonly property real value: telemetry ? telemetry.metricValue(metricKey) : 100
    readonly property int batState: (telemetry && ("batteryVisualState" in telemetry)) ? telemetry.batteryVisualState : 0
    readonly property color activeAccent: (telemetry && typeof telemetry.metricColor === "function") ? telemetry.metricColor(metricKey, pal.accent) : pal.accent
    readonly property bool lowBatAlert: (telemetry && typeof telemetry.metricHasLowAlert === "function") ? telemetry.metricHasLowAlert(metricKey) : false

    onValueChanged: ribbonCanvas.requestPaint()
    onBatStateChanged: ribbonCanvas.requestPaint()
    onMetricKeyChanged: ribbonCanvas.requestPaint()
    onPalChanged: ribbonCanvas.requestPaint()
    onCompactChanged: ribbonCanvas.requestPaint()
    onWidthChanged: ribbonCanvas.requestPaint()
    onHeightChanged: ribbonCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: root.compact ? 11 : 13
        visible: root.lowBatAlert
        color: Qt.alpha(root.activeAccent, 0.15)
    }

    Canvas {
        id: ribbonCanvas
        anchors.fill: parent
        antialiasing: true

        Component.onCompleted: requestPaint()

        function sampleCubic(p0, p1, p2, p3, steps) {
            const out = []
            for (let i = 0; i <= steps; i++) {
                const t = i / steps
                const u = 1 - t
                const x = u*u*u*p0.x + 3*u*u*t*p1.x + 3*u*t*t*p2.x + t*t*t*p3.x
                const y = u*u*u*p0.y + 3*u*u*t*p1.y + 3*u*t*t*p2.y + t*t*t*p3.y
                out.push({ x: x, y: y })
            }
            return out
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
                const r = Math.min(w, h) / 2 - 7
                ctx.beginPath()
                ctx.arc(cx, cy, r, 0, Math.PI * 2)
                ctx.lineWidth = 3
                ctx.strokeStyle = "rgba(255,255,255,0.18)"
                ctx.stroke()

                ctx.beginPath()
                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * frac)
                ctx.lineWidth = 3
                ctx.lineCap = "round"
                ctx.strokeStyle = root.activeAccent
                ctx.stroke()
                return
            }

            // Exact Image 5 Row 2 Right calligraphic ribbon:
            // Starts at top-left rim of "100%" pill, hugs tight around left/bottom of pill,
            // sweeps up-right to wide right arc, loops down-left into graceful infinity knot & tail!
            const sx = w / 156.0
            const sy = h / 56.0
            const c1 = sampleCubic(
                { x: 24 * sx, y: 12 * sy },
                { x: 8 * sx,  y: 22 * sy },
                { x: 14 * sx, y: 47 * sy },
                { x: 46 * sx, y: 41 * sy }, 32
            )
            const c2 = sampleCubic(
                { x: 46 * sx, y: 41 * sy },
                { x: 74 * sx, y: 35 * sy },
                { x: 120 * sx, y: 12 * sy },
                { x: 136 * sx, y: 18 * sy }, 32
            )
            const c3 = sampleCubic(
                { x: 136 * sx, y: 18 * sy },
                { x: 145 * sx, y: 24 * sy },
                { x: 112 * sx, y: 46 * sy },
                { x: 84 * sx,  y: 38 * sy }, 28
            )
            const c4 = sampleCubic(
                { x: 84 * sx,  y: 38 * sy },
                { x: 76 * sx,  y: 34 * sy },
                { x: 96 * sx,  y: 26 * sy },
                { x: 142 * sx, y: 44 * sy }, 24
            )
            const pts = c1.concat(c2.slice(1), c3.slice(1), c4.slice(1))

            // Full muted track
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i < pts.length; i++)
                ctx.lineTo(pts[i].x, pts[i].y)
            ctx.lineWidth = 2.6
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = "rgba(255,255,255,0.22)"
            ctx.stroke()

            // Active luminous progress stroke (wraps tightly from pill edge out along ribbon)
            const activeCount = Math.max(6, Math.round(pts.length * Math.min(1, frac * 0.30 + (frac > 0.3 ? (frac - 0.3) * 1.0 : 0))))
            ctx.beginPath()
            ctx.moveTo(pts[0].x, pts[0].y)
            for (let i = 1; i < Math.min(pts.length, activeCount); i++)
                ctx.lineTo(pts[i].x, pts[i].y)
            ctx.lineWidth = 2.9
            ctx.strokeStyle = root.activeAccent
            ctx.stroke()
        }
    }

    // Crisp solid black oval pill ("100%") nested inside left curve (exact Image 5 look)
    Rectangle {
        visible: !root.compact
        x: 20
        y: 10
        width: Math.max(42, badgeText.implicitWidth + 14)
        height: 21
        radius: 10.5
        color: "#0E0E10"
        border.width: 1.2
        border.color: Qt.alpha(root.activeAccent, 0.85)

        Text {
            id: badgeText
            anchors.centerIn: parent
            text: `${Math.round(root.value)}%`
            color: (root.metricKey === "battery" && root.batState > 0) ? root.activeAccent : "#FFFFFF"
            font.family: root.style ? root.style.bodyFontFamily : "Onest"
            font.pixelSize: 10
            font.weight: Font.Medium
        }
    }

    Text {
        visible: root.compact
        anchors.centerIn: parent
        text: `${Math.round(root.value)}`
        color: (root.metricKey === "battery" && root.batState > 0)
            ? root.activeAccent
            : (root.style ? root.style.text : "#FFFFFF")
        font.family: root.style ? root.style.monoFontFamily : "Consolas"
        font.pixelSize: 10
        font.weight: Font.DemiBold
    }
}

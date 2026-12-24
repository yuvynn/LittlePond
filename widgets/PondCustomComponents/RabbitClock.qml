import QtQuick
import QtQuick.Effects
import "../PondShared"

Item {
    id: root

    CustomCatalog { id: catalog }

    property PondStyle style: null
    property var telemetry: null
    property var config: ({})
    property bool compact: false

    readonly property var pal: catalog.getColorPreset(config.color || "gold")
    readonly property bool hour24: !!config.hour24

    readonly property var nowDate: telemetry ? telemetry.now : new Date()
    readonly property int hoursRaw: nowDate ? nowDate.getHours() : 12
    readonly property int minsRaw: nowDate ? nowDate.getMinutes() : 32
    readonly property int dayNum: nowDate ? nowDate.getDate() : 12
    readonly property int monthIdx: nowDate ? nowDate.getMonth() : 10

    readonly property string ampmStr: hoursRaw >= 12 ? "pm" : "am"
    readonly property string monthAbbr: {
        const arr = ["ja", "fe", "mr", "ap", "my", "jn", "jl", "au", "sp", "oc", "nv", "dc"]
        return arr[Math.max(0, Math.min(11, monthIdx))]
    }
    readonly property string hourStr: {
        const h = hour24 ? hoursRaw : ((hoursRaw % 12) === 0 ? 12 : (hoursRaw % 12))
        return h < 10 ? ("0" + h) : String(h)
    }
    readonly property string minStr: minsRaw < 10 ? ("0" + minsRaw) : String(minsRaw)

    readonly property real artSize: Math.max(28, Math.min(width, height))
    readonly property color inkCol: (config.color || "gold") === "gold" ? "#2C1D0E" : pal.dialFg
    readonly property string serifFont: "Palatino Linotype"

    // 1:1 traced Baroque medallion frame & sleeping rabbit SVG (viewBox 764x764 includes exact card margins)
    Image {
        id: artImg
        anchors.centerIn: parent
        width: root.artSize
        height: root.artSize
        source: Qt.resolvedUrl("rabbit-art.svg?v=2")
        sourceSize: Qt.size(Math.round(root.artSize * 2), Math.round(root.artSize * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        visible: (root.config.color || "gold") === "gold"
    }

    // Optional theme recolor when user picks non-gold swatch
    MultiEffect {
        anchors.fill: artImg
        source: artImg
        visible: (root.config.color || "gold") !== "gold"
        colorization: 0.55
        colorizationColor: root.pal.ring
    }

    // Inner text container aligned 1:1 to the 764x764 traced SVG coordinate frame
    Item {
        anchors.centerIn: parent
        width: root.artSize
        height: root.artSize

        // Top italic "am" / "pm" (reference center ~50%, 19.5%)
        Text {
            visible: !root.compact
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.198 - implicitHeight * 0.5)
            text: root.ampmStr
            color: root.inkCol
            renderType: Text.QtRendering
            font.family: root.serifFont
            font.italic: true
            font.pixelSize: Math.max(8, Math.round(parent.height * 0.084))
        }

        // Left italic 2-letter month ("nv") (reference center 27.5%, 47.4%)
        Text {
            visible: !root.compact
            x: Math.round(parent.width * 0.275 - implicitWidth * 0.5)
            y: Math.round(parent.height * 0.474 - implicitHeight * 0.5)
            text: root.monthAbbr
            color: root.inkCol
            renderType: Text.QtRendering
            font.family: root.serifFont
            font.italic: true
            font.pixelSize: Math.max(8, Math.round(parent.height * 0.078))
        }

        // Right italic day number ("12") (reference center 73.7%, 47.4%)
        Text {
            visible: !root.compact
            x: Math.round(parent.width * 0.737 - implicitWidth * 0.5)
            y: Math.round(parent.height * 0.474 - implicitHeight * 0.5)
            text: String(root.dayNum)
            color: root.inkCol
            renderType: Text.QtRendering
            font.family: root.serifFont
            font.italic: true
            font.pixelSize: Math.max(8, Math.round(parent.height * 0.072))
        }

        // Stacked calligraphic italic hour ("12") over minute ("32") — ends cleanly above rabbit ears (~60.9%)
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.compact
                ? Math.round(parent.height * 0.36 - implicitHeight * 0.5)
                : Math.round(parent.height * 0.398 - implicitHeight * 0.5)
            text: root.hourStr
            color: root.inkCol
            renderType: Text.QtRendering
            font.family: root.serifFont
            font.italic: true
            font.pixelSize: root.compact ? 10 : Math.max(15, Math.round(parent.height * 0.172))
            font.letterSpacing: -0.5
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.compact
                ? Math.round(parent.height * 0.53 - implicitHeight * 0.5)
                : Math.round(parent.height * 0.526 - implicitHeight * 0.5)
            text: root.minStr
            color: root.inkCol
            renderType: Text.QtRendering
            font.family: root.serifFont
            font.italic: true
            font.pixelSize: root.compact ? 10 : Math.max(15, Math.round(parent.height * 0.172))
            font.letterSpacing: -0.5
        }
    }
}

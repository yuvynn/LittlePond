import QtQuick
import QtQuick.Effects
import Yasb
import "../PondShared"

// Minimalist Vinyl/CD Disc Media component:
// - Rest state: cropped rotating CD disc at top with frosted hub rings, artist, title, thin progress bar, and static timer
// - Hover state: circular disc smoothly expands into full-bleed rounded album cover (unrotated)
// - Left-click toggles play/pause, scroll switches active media source, right-click opens editor
Item {
    id: root

    function _loadCatalog() {
        const comp = Qt.createComponent(Qt.resolvedUrl("CustomCatalog.qml?rev=20261225_01"))
        if (comp.status === Component.Ready)
            return comp.createObject(root)
        return fallbackCatalog
    }

    CustomCatalog { id: fallbackCatalog }
    readonly property var catalog: _loadCatalog()

    property PondStyle style: null
    property var telemetry: null
    property var config: ({})
    property bool compact: false
    property bool previewMode: false
    property bool editMode: false

    signal editRequested()

    readonly property bool handlesOwnInput: true
    readonly property string colorId: (config && config.color) ? config.color : "white"
    readonly property var pal: catalog.getColorPreset(colorId)
    readonly property bool hideEmpty: (config && ("hideEmpty" in config)) ? !!config.hideEmpty : true

    NowPlaying {
        id: player
        positionInterval: 1000
    }

    readonly property bool hasPlayer: player.available
        && (player.playing || (player.title || "").trim() !== "" || (player.artist || "").trim() !== "")
    readonly property bool shown: previewMode || !hideEmpty || hasPlayer

    // Smooth 1-second timer interpolation for players whose SMTC position ticks sparsely
    property real smoothPos: 0
    property string lastTrackSig: ""

    readonly property string currentTrackSig: `${player.title || ""}|${player.artist || ""}|${Math.round(player.duration || 0)}`

    onCurrentTrackSigChanged: {
        lastTrackSig = currentTrackSig
        smoothPos = Math.max(0, Number(player.position || 0))
    }

    Connections {
        target: player
        function onPositionChanged() {
            const p = Math.max(0, Number(player.position || 0))
            if (!player.playing || Math.abs(p - root.smoothPos) >= 1.5 || p < root.smoothPos)
                root.smoothPos = p
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: !root.previewMode && root.hasPlayer && player.playing
        onTriggered: {
            const dur = Math.max(0, Number(player.duration || 0))
            const next = root.smoothPos + 1
            root.smoothPos = dur > 0 ? Math.min(dur, next) : next
        }
    }

    function formatClock(sec: real): string {
        const s = Math.max(0, Math.floor(Number(sec || 0)))
        const m = Math.floor(s / 60)
        const rem = s % 60
        return `${m}:${rem < 10 ? "0" + rem : rem}`
    }

    readonly property bool useSampleData: previewMode && !hasPlayer
    readonly property string displayArtist: useSampleData
        ? "Travis Scott"
        : (hasPlayer ? (player.artist || player.appName || "") : "")
    readonly property string displayTitle: useSampleData
        ? "Highest in the room"
        : (hasPlayer ? (player.title || player.appName || "Playing") : "Nothing playing")
    readonly property real liveDuration: useSampleData ? 146 : Math.max(0, Number(player.duration || 0))
    readonly property real livePosition: useSampleData ? 76 : (hasPlayer ? Math.max(0, smoothPos) : 0)
    readonly property real progressFrac: liveDuration > 0.5 ? Math.max(0, Math.min(1, livePosition / liveDuration)) : 0
    readonly property string elapsedStr: formatClock(livePosition)
    readonly property string durationStr: liveDuration > 0.5 ? formatClock(liveDuration) : "--:--"

    // Surface & text tokens per color preset ("white" matches matte light-gray MOCEAN design)
    readonly property bool isLightPreset: colorId === "white"
    readonly property bool isDarkGlass: colorId === "dark"
    readonly property color surfaceColor: {
        if (isLightPreset) return "#E1E1E3"
        if (isDarkGlass) return previewMode ? "#1F2024" : "transparent"
        return pal.dialBg
    }
    readonly property color titleColor: isLightPreset ? "#161618" : pal.dialFg
    readonly property color artistColor: isLightPreset ? "#6E6E74" : Qt.alpha(pal.dialFg, 0.54)
    readonly property color trackColor: isLightPreset ? Qt.rgba(0.09, 0.09, 0.10, 0.14) : Qt.alpha(pal.dialFg, 0.16)
    readonly property color fillColor: isLightPreset ? "#6A6A70" : pal.accent
    readonly property color totalTimeColor: isLightPreset ? "#828288" : Qt.alpha(pal.dialFg, 0.46)

    readonly property real cardRadius: previewMode
        ? Math.min(22, Math.round(Math.min(width, height) * 0.11))
        : (style ? (compact ? style.cardRadius : style.cardExpandedRadius) : (compact ? 12 : 16))

    readonly property bool isHovered: !editMode && (cardHover.hovered || (liveArea.visible && liveArea.containsMouse))
    property real hoverProgress: isHovered ? 1.0 : 0.0
    Behavior on hoverProgress {
        NumberAnimation {
            duration: 340
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.19, 1, 0.22, 1, 1, 1]
        }
    }

    // Continuous clockwise disc rotation while playing; eases back to upright 0° on hover
    property real discAngle: 0
    readonly property bool shouldSpin: !isHovered && !editMode && (useSampleData || (hasPlayer && player.playing))

    Timer {
        id: spinTimer
        interval: 32
        repeat: true
        running: root.shouldSpin && root.visible && root.opacity > 0.01
        onTriggered: root.discAngle = (root.discAngle + 0.72) % 360
    }

    onIsHoveredChanged: {
        if (isHovered) {
            // Unwind cleanly to nearest 0 / 360 so album cover lands upright
            const norm = ((discAngle % 360) + 360) % 360
            unwindAnim.from = norm
            unwindAnim.to = norm > 180 ? 360 : 0
            unwindAnim.restart()
        } else {
            unwindAnim.stop()
            discAngle = ((discAngle % 360) + 360) % 360
        }
    }

    NumberAnimation {
        id: unwindAnim
        target: root
        property: "discAngle"
        duration: 320
        easing.type: Easing.OutCubic
        onFinished: root.discAngle = 0
    }

    HoverHandler {
        id: cardHover
        enabled: !root.editMode
    }

    WheelHandler {
        enabled: !root.previewMode && !root.editMode && root.hasPlayer
            && (!("sessionCount" in player) || player.sessionCount > 1)
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const delta = event.angleDelta.y || event.angleDelta.x
            if (delta !== 0) {
                event.accepted = true
                player.switchSession(delta > 0 ? -1 : 1)
            }
        }
    }

    // Clipped rounded card viewport
    Item {
        id: clippedCard
        anchors.fill: parent
        scale: liveArea.pressed ? 0.975 : 1.0
        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: cardClipMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Rectangle {
            id: cardClipMask
            anchors.fill: parent
            radius: root.cardRadius
            color: "#FFFFFF"
            visible: false
            layer.enabled: true
        }

        // Card matte background surface
        Rectangle {
            anchors.fill: parent
            color: root.surfaceColor
        }

        // Subtle ambient shadow cast under the protruding CD disc (fades out on hover)
        Canvas {
            id: discShadowCanvas
            anchors.fill: parent
            visible: !root.compact && opacity > 0.005
            opacity: Math.max(0, 1 - root.hoverProgress * 1.4)
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (width <= 8 || height <= 8) return
                const cx = width * 0.5
                const discD = width * 0.85
                const cy = -discD * 0.43 + discD * 0.5 + height * 0.055
                const r = discD * 0.53
                const grad = ctx.createRadialGradient(cx, cy, r * 0.55, cx, cy, r * 1.18)
                grad.addColorStop(0.0, root.isLightPreset ? "rgba(0,0,0,0.22)" : "rgba(0,0,0,0.36)")
                grad.addColorStop(0.65, root.isLightPreset ? "rgba(0,0,0,0.08)" : "rgba(0,0,0,0.14)")
                grad.addColorStop(1.0, "rgba(0,0,0,0.0)")
                ctx.fillStyle = grad
                ctx.fillRect(0, 0, width, height)
            }
        }

        // Lower-half metadata stack (NO equalizer bar, NO rolling digit animation)
        Column {
            id: metaCol
            visible: !root.compact && opacity > 0.005
            x: Math.round(parent.width * 0.08)
            width: Math.round(parent.width * 0.84)
            y: Math.round(parent.height * 0.545 + root.hoverProgress * 10)
            spacing: Math.max(2, Math.round(parent.height * 0.018))
            opacity: Math.max(0, 1 - root.hoverProgress * 1.65)

            // Artist
            Text {
                width: parent.width
                visible: text !== ""
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.displayArtist
                color: root.artistColor
                renderType: Text.QtRendering
                font.family: root.style ? root.style.bodyFontFamily : "Onest"
                font.weight: Font.Normal
                font.pixelSize: Math.max(9, Math.round(root.height * 0.068))
            }

            // Track title
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.displayTitle
                color: root.titleColor
                renderType: Text.QtRendering
                font.family: root.style ? root.style.bodyFontFamily : "Onest"
                font.weight: Font.DemiBold
                font.pixelSize: Math.max(11, Math.round(root.height * 0.082))
            }

            // Spacer above progress bar
            Item { width: 1; height: Math.max(3, Math.round(root.height * 0.025)) }

            // Centered thin progress bar
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.round(root.width * 0.44)
                height: Math.max(2, Math.round(root.height * 0.019))
                radius: height / 2
                color: root.trackColor
                antialiasing: true

                Rectangle {
                    width: Math.max(height, Math.round(parent.width * root.progressFrac))
                    height: parent.height
                    radius: parent.radius
                    color: root.fillColor
                    visible: root.progressFrac > 0.001
                    antialiasing: true

                    Behavior on width {
                        NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
                    }
                }
            }

            // Static elapsed / total timestamp (no rolling digits)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 3
                visible: root.useSampleData || root.hasPlayer

                Text {
                    text: root.elapsedStr
                    color: root.titleColor
                    renderType: Text.QtRendering
                    font.family: root.style ? root.style.bodyFontFamily : "Onest"
                    font.weight: Font.DemiBold
                    font.pixelSize: Math.max(9, Math.round(root.height * 0.066))
                }

                Text {
                    text: `/ ${root.durationStr}`
                    color: root.totalTimeColor
                    renderType: Text.QtRendering
                    font.family: root.style ? root.style.bodyFontFamily : "Onest"
                    font.weight: Font.Normal
                    font.pixelSize: Math.max(9, Math.round(root.height * 0.066))
                }
            }
        }

        // Morphing CD Disc -> Full-Bleed Rounded Album Cover
        Item {
            id: artBox

            readonly property real restSize: root.compact
                ? Math.round(Math.min(clippedCard.width, clippedCard.height) * 0.78)
                : Math.round(clippedCard.width * 0.85)
            readonly property real restX: (clippedCard.width - restSize) * 0.5
            readonly property real restY: root.compact
                ? (clippedCard.height - restSize) * 0.5
                : (-restSize * 0.43)

            readonly property real hp: root.hoverProgress
            x: restX + (0 - restX) * hp
            y: restY + (0 - restY) * hp
            width: restSize + (clippedCard.width - restSize) * hp
            height: restSize + (clippedCard.height - restSize) * hp
            readonly property real currentRadius: (restSize * 0.5) + (root.cardRadius - restSize * 0.5) * hp

            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: artMorphMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Rectangle {
                id: artMorphMask
                anchors.fill: parent
                radius: artBox.currentRadius
                color: "#FFFFFF"
                visible: false
                layer.enabled: true
            }

            // Rotating artwork container (scales slightly during rotation so square corners never clip inside circle)
            Item {
                id: artRotor
                anchors.centerIn: parent
                width: Math.max(parent.width, parent.height)
                height: width
                rotation: root.discAngle

                // Stylish fallback cover when no thumbnail is loaded (or sample preview)
                Rectangle {
                    anchors.fill: parent
                    visible: coverImg.status !== Image.Ready
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#1A220F" }
                        GradientStop { position: 0.42; color: "#2D3816" }
                        GradientStop { position: 0.72; color: "#584452" }
                        GradientStop { position: 1.0; color: "#7B4F6B" }
                    }

                    // Subtle diagonal atmospheric light streak matching sample vibe
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.62
                        width: parent.width * 0.9
                        height: parent.height * 0.34
                        radius: height * 0.5
                        color: "#C589A8"
                        opacity: 0.35
                    }

                    Image {
                        anchors.centerIn: parent
                        width: Math.round(parent.width * 0.26)
                        height: width
                        visible: !root.useSampleData
                        source: Qt.resolvedUrl("../PondShared/assets/media/music-note.svg")
                        sourceSize: Qt.size(48, 48)
                        opacity: 0.55
                    }
                }

                Image {
                    id: coverImg
                    anchors.fill: parent
                    source: root.hasPlayer ? player.thumbnail : ""
                    sourceSize: Qt.size(256, 256)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    mipmap: true
                }
            }

            // Concentric frosted CD center hub rings (fade out cleanly on hover)
            Item {
                id: cdHub
                anchors.centerIn: parent
                width: Math.round(artBox.restSize * 0.31)
                height: width
                opacity: Math.max(0, 1 - root.hoverProgress * 1.75)
                visible: opacity > 0.005

                // Outer translucent silver hub halo
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.rgba(0.86, 0.87, 0.90, 0.58)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.72)
                    antialiasing: true
                }

                // Inner metallic ring
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.66)
                    height: width
                    radius: width / 2
                    color: Qt.rgba(0.68, 0.70, 0.75, 0.72)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.55)
                    antialiasing: true
                }

                // Spindle center hole
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.34)
                    height: width
                    radius: width / 2
                    color: root.isLightPreset ? "#E1E1E3" : "#18191C"
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.22)
                    antialiasing: true
                }
            }

            // Subtle crisp rim around CD disc edge at rest
            Rectangle {
                anchors.fill: parent
                radius: artBox.currentRadius
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.16 * (1 - root.hoverProgress))
                antialiasing: true
            }
        }
    }

    // Live sidebar click interaction (left-click: play/pause, middle: open app, right-click: edit)
    MouseArea {
        id: liveArea
        visible: !root.previewMode && !root.editMode
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: root.hasPlayer ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.editRequested()
                return
            }
            if (!root.hasPlayer)
                return
            if (mouse.button === Qt.MiddleButton)
                player.openApp()
            else if (mouse.button === Qt.LeftButton && player.canPlayPause)
                player.playPause()
        }
    }
}

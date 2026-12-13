pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../PondShared"

// PondOS Media card: 40x40 rounded art, title & artist, expands on hover to reveal playback controls.
Item {
    id: pondMedia

    component Settings: QtObject {
        required property Theme theme
        property bool hideEmpty: true
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondMedia.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondMedia.theme
        overrideName: ("activePondTheme" in pondMedia.bar) ? pondMedia.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)

    readonly property bool hasPlayer: player.available
    readonly property bool shown: !settings.hideEmpty || hasPlayer
    readonly property bool revealed: hasPlayer && mediaHover.hovered

    property real expandedTargetHeight: shown ? (revealed ? 92 : 64) : 0
    property real collapsedTargetHeight: shown ? (revealed ? 116 : 48) : 0

    Behavior on expandedTargetHeight {
        enabled: pondMedia.collapseProgress === 0
        NumberAnimation { duration: pondMedia.style.expandDuration; easing.type: Easing.OutCubic }
    }
    Behavior on collapsedTargetHeight {
        enabled: pondMedia.collapseProgress === 1
        NumberAnimation { duration: pondMedia.style.expandDuration; easing.type: Easing.OutCubic }
    }

    readonly property string displayTitle: player.available
        ? (player.title || player.appName || "Playing")
        : "Nothing playing"
    readonly property string displaySubtitle: player.available
        ? [player.album, player.artist].filter(s => s && s.length > 0).join(" \u00b7 ")
        : ""

    implicitWidth: cardWidth
    implicitHeight: shown ? style.lerp(expandedTargetHeight, collapsedTargetHeight, heightProgress) : 0
    width: implicitWidth
    height: implicitHeight
    visible: height > 0

    NowPlaying {
        id: player
        positionInterval: 1000
    }

    HoverHandler {
        id: mediaHover
        cursorShape: Qt.PointingHandCursor
    }

    WheelHandler {
        enabled: pondMedia.hasPlayer && mediaHover.hovered
            && (!("sessionCount" in player) || player.sessionCount > 1)
            && (!("sessions" in player) || !player.sessions || player.sessions.length > 1)
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const delta = event.angleDelta.y || event.angleDelta.x
            if (delta !== 0) {
                event.accepted = true
                player.switchSession(delta > 0 ? -1 : 1)
            }
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondMedia.cardWidth
        height: parent.height
        style: pondMedia.style
        classicColor: pondMedia.revealed ? pondMedia.style.sidebarButtonHover : pondMedia.style.sidebarBackground
        animateClassicColor: true
        collapseWidthProgress: pondMedia.widthProgress

        // Album cover (scales smoothly 40 -> 32 between expanded & collapsed)
        Item {
            id: artwork

            readonly property real artSize: pondMedia.style.lerp(40, 32, pondMedia.widthProgress)

            x: pondMedia.style.lerp(pondMedia.style.cardPadding, pondMedia.style.spaceSm, pondMedia.widthProgress)
            y: pondMedia.style.lerp(pondMedia.style.cardPadding, pondMedia.style.spaceSm, pondMedia.heightProgress)
            width: artSize
            height: artSize

            Rectangle {
                anchors.fill: parent
                radius: pondMedia.style.radiusXs
                color: pondMedia.style.sidebarBorder
                visible: thumb.status !== Image.Ready

                Image {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    source: Qt.resolvedUrl("../PondShared/assets/media/play.svg")
                    sourceSize: Qt.size(36, 36)
                    opacity: 0.45
                }
            }

            Item {
                anchors.fill: parent
                visible: thumb.status === Image.Ready
                layer.enabled: visible
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: artMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }

                Image {
                    id: thumb
                    anchors.fill: parent
                    source: player.thumbnail
                    sourceSize: Qt.size(80, 80)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }

                Rectangle {
                    id: artMask
                    anchors.fill: parent
                    radius: pondMedia.style.radiusXs
                    visible: false
                    layer.enabled: true
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: pondMedia.hasPlayer
                cursorShape: Qt.PointingHandCursor
                onClicked: player.openApp()
            }
        }

        // Metadata clipped neatly as card narrows, with marquee scroll + pause when text overflows
        Item {
            id: metaBox
            x: artwork.x + artwork.width + pondMedia.style.spaceSm
            y: artwork.y
            width: Math.max(0, card.width - x - pondMedia.style.cardPadding)
            height: 38
            clip: true

            component MarqueeText: Item {
                id: mq
                property string text: ""
                property color textColor: pondMedia.style.sidebarForeground
                property real textOpacity: 1.0
                property int pixelSize: 13
                property int fontWeight: Font.Normal
                property real scrollOffset: 0

                readonly property real overflow: Math.max(0, mqLabel.implicitWidth - width)
                readonly property bool shouldScroll: overflow > 1 && width > 8 && pondMedia.hasPlayer && pondMedia.widthProgress < 0.25

                height: mqLabel.implicitHeight
                clip: true

                onTextChanged: {
                    mqAnim.restart()
                    scrollOffset = 0
                }
                onShouldScrollChanged: {
                    if (!shouldScroll)
                        scrollOffset = 0
                }

                Text {
                    id: mqLabel
                    x: -mq.scrollOffset
                    text: mq.text
                    textFormat: Text.PlainText
                    color: mq.textColor
                    opacity: mq.textOpacity
                    font.family: pondMedia.style.bodyFontFamily
                    font.weight: mq.fontWeight
                    font.pixelSize: mq.pixelSize
                }

                SequentialAnimation {
                    id: mqAnim
                    running: mq.shouldScroll
                    loops: Animation.Infinite

                    PauseAnimation { duration: 1800 }
                    NumberAnimation {
                        target: mq
                        property: "scrollOffset"
                        from: 0
                        to: mq.overflow
                        duration: Math.max(1200, Math.round(mq.overflow * 28))
                        easing.type: Easing.InOutSine
                    }
                    PauseAnimation { duration: 1400 }
                    NumberAnimation {
                        target: mq
                        property: "scrollOffset"
                        to: 0
                        duration: Math.max(1000, Math.round(mq.overflow * 22))
                        easing.type: Easing.InOutSine
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 1

                MarqueeText {
                    width: parent.width
                    text: pondMedia.displayTitle
                    textColor: pondMedia.style.sidebarForeground
                    fontWeight: Font.Medium
                    pixelSize: pondMedia.style.fontBody
                }

                MarqueeText {
                    width: parent.width
                    visible: text !== ""
                    text: pondMedia.displaySubtitle
                    textColor: pondMedia.style.sidebarForeground
                    textOpacity: 0.5
                    fontWeight: Font.Normal
                    pixelSize: pondMedia.style.fontCaption
                }
            }
        }

        // Playback controls revealed on hover (horizontal when expanded, vertical when collapsed)
        Item {
            x: pondMedia.style.lerp(40, 14, pondMedia.widthProgress)
            y: pondMedia.style.lerp(56, 48, pondMedia.heightProgress)
            width: pondMedia.style.lerp(76, 20, pondMedia.widthProgress)
            height: Math.max(0, card.height - pondMedia.style.lerp(64, 48, pondMedia.heightProgress))
            clip: true
            enabled: pondMedia.revealed

            component MediaBtn: Item {
                id: mbtn
                property string iconName
                property string hoverIconName: iconName
                property bool available: true
                property real restingOpacity: 0.9
                signal clicked

                width: 20
                height: 20

                Image {
                    anchors.fill: parent
                    source: Qt.resolvedUrl(`../PondShared/assets/media/${mHover.hovered ? mbtn.hoverIconName : mbtn.iconName}.svg`)
                    sourceSize: Qt.size(40, 40)
                    fillMode: Image.PreserveAspectFit
                    opacity: mbtn.available ? (mHover.hovered ? 1.0 : mbtn.restingOpacity) : 0.35
                    Behavior on opacity { NumberAnimation { duration: pondMedia.style.controlDuration; easing.type: Easing.OutCubic } }
                }

                HoverHandler { id: mHover; enabled: mbtn.available; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: mbtn.available; onTapped: mbtn.clicked() }
            }

            MediaBtn {
                x: pondMedia.style.lerp(4, 0, pondMedia.widthProgress)
                y: pondMedia.style.lerp(4, 0, pondMedia.heightProgress)
                iconName: "previous"
                hoverIconName: "previous-hover"
                available: player.canPrevious
                onClicked: player.previous()
            }

            MediaBtn {
                x: pondMedia.style.lerp(28, 0, pondMedia.widthProgress)
                y: pondMedia.style.lerp(4, 20, pondMedia.heightProgress)
                iconName: player.playing ? "pause" : "play"
                hoverIconName: player.playing ? "pause" : "play-hover"
                restingOpacity: player.playing ? 0.5 : 1.0
                available: player.canPlayPause
                onClicked: player.playPause()
            }

            MediaBtn {
                x: pondMedia.style.lerp(52, 0, pondMedia.widthProgress)
                y: pondMedia.style.lerp(4, 40, pondMedia.heightProgress)
                iconName: "next"
                hoverIconName: "next-hover"
                available: player.canNext
                onClicked: player.next()
            }
        }
    }
}

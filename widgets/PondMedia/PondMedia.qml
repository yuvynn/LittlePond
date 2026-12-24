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

    readonly property var essEntry: ("essentialConfigMap" in bar && bar.essentialConfigMap && ("PondMedia" in bar.essentialConfigMap))
        ? bar.essentialConfigMap.PondMedia : null
    readonly property var essCfg: essEntry ? essEntry.config : null
    readonly property bool isEnabledOnBar: essEntry ? !!essEntry.present : true
    readonly property bool cfgHideEmpty: (essCfg && ("hideEmpty" in essCfg)) ? !!essCfg.hideEmpty : settings.hideEmpty
    readonly property bool showInCompactCfg: (essCfg && ("showInCompact" in essCfg)) ? (essCfg.showInCompact !== false) : true
    readonly property bool inEditMode: ("sidebarEditMode" in bar) ? !!bar.sidebarEditMode : false
    readonly property bool beingDragged: ("customDragMovingId" in bar) && bar.customDragMovingId === "ess_PondMedia"

    readonly property bool hasPlayer: player.available
        && (player.playing || (player.title || "").trim() !== "" || (player.artist || "").trim() !== "")
    readonly property var mediaApp: audio.apps.find(entry => (player.appId !== "" && entry.appId === player.appId)
        || (player.process !== "" && entry.process.toLowerCase() === player.process.toLowerCase())) ?? null
    readonly property string appIcon: resolveAppIcon()

    function resolveAppIcon() {
        if (!player.available)
            return ""
        if (mediaApp && mediaApp.icon)
            return mediaApp.icon

        const apps = appLibrary.apps || []
        const rev = appLibrary.iconRevision
        const aid = (player.appId || "").toLowerCase()
        const aname = (player.appName || "").toLowerCase()
        const proc = (player.process || "").toLowerCase().replace(/\.exe$/, "")

        const formatIcon = raw => {
            if (!raw) return ""
            return raw.startsWith("image://icon/") ? raw.replace(/\/\d+$/, "/" + rev) : raw
        }

        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            if (!a || !a.icon) continue
            const id = (a.id || "").toLowerCase()
            const name = (a.name || "").toLowerCase()
            if ((aid && id === aid) || (aname && name === aname) || (proc && (id === proc || name === proc)))
                return formatIcon(a.icon)
        }
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            if (!a || !a.icon) continue
            const id = (a.id || "").toLowerCase()
            const name = (a.name || "").toLowerCase()
            if ((aname && (name.includes(aname) || aname.includes(name)))
                || (proc && (id.includes(proc) || name.includes(proc))))
                return formatIcon(a.icon)
        }
        return ""
    }
    readonly property bool isAutoIdleEdit: isEnabledOnBar && inEditMode && !hasPlayer && cfgHideEmpty
    readonly property bool shown: isEnabledOnBar && (!cfgHideEmpty || hasPlayer || inEditMode)
    readonly property bool revealed: hasPlayer && mediaHover.hovered

    property real expandedTargetHeight: shown ? (isAutoIdleEdit ? 48 : (revealed ? 92 : 64)) : 0
    property real collapsedTargetHeight: shown ? (showInCompactCfg ? (isAutoIdleEdit ? 48 : (revealed ? 116 : 48)) : 0) : 0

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
        ? (player.artist || "")
        : ""

    readonly property real liveHeight: shown ? style.lerp(expandedTargetHeight, collapsedTargetHeight, heightProgress) : 0
    implicitWidth: cardWidth
    implicitHeight: liveHeight
    width: implicitWidth
    height: liveHeight
    visible: isEnabledOnBar && height > 0.5
    enabled: isEnabledOnBar
    opacity: beingDragged ? 0 : (showInCompactCfg ? 1 : (1 - heightProgress))

    NowPlaying {
        id: player
        positionInterval: 1000
    }

    AudioOutput {
        id: audio
    }

    LaunchpadApps {
        id: appLibrary
    }

    HoverHandler {
        id: mediaHover
        cursorShape: Qt.PointingHandCursor
    }

    WheelHandler {
        enabled: pondMedia.hasPlayer && mediaHover.hovered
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

        // Subtle label shown only during Edit Mode when Media is idle & hidden
        Text {
            visible: pondMedia.isAutoIdleEdit
            anchors.centerIn: parent
            width: Math.max(0, parent.width - 16)
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: pondMedia.widthProgress >= 0.5 ? "Med" : "Media (auto)"
            color: pondMedia.style.sidebarForeground
            opacity: 0.65
            font.family: pondMedia.style.bodyFontFamily
            font.pixelSize: 11
        }

        // Album cover (scales smoothly 40 -> 32 between expanded & collapsed)
        Item {
            id: artwork
            visible: !pondMedia.isAutoIdleEdit

            readonly property real artSize: pondMedia.style.lerp(40, 32, pondMedia.widthProgress)

            x: pondMedia.style.lerp(pondMedia.style.cardPadding, pondMedia.style.spaceSm, pondMedia.widthProgress)
            y: pondMedia.style.lerp(pondMedia.style.cardPadding, pondMedia.style.spaceSm, pondMedia.heightProgress)
            width: artSize
            height: artSize

            Rectangle {
                anchors.fill: parent
                radius: pondMedia.style.radiusXs
                color: pondMedia.style.drawerFill
                visible: thumb.status !== Image.Ready

                Image {
                    id: noCoverNote
                    anchors.centerIn: parent
                    width: Math.round(artwork.artSize * 0.45)
                    height: width
                    source: Qt.resolvedUrl("../PondShared/assets/media/music-note.svg")
                    sourceSize: Qt.size(36, 36)
                    visible: false
                }

                MultiEffect {
                    anchors.fill: noCoverNote
                    source: noCoverNote
                    colorization: 1.0
                    colorizationColor: pondMedia.style.sidebarForeground
                    opacity: 0.55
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

            // Circular media source app badge straddling the bottom-center edge of the cover
            Item {
                id: sourceBadge

                readonly property real badgeSize: Math.round(pondMedia.style.lerp(16, 14, pondMedia.widthProgress))

                x: Math.round((parent.width - width) / 2)
                y: Math.round(parent.height - height / 2)
                width: badgeSize
                height: badgeSize
                z: 3
                visible: pondMedia.hasPlayer && sourceIcon.status === Image.Ready

                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: sourceBadgeMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1
                    }

                    Image {
                        id: sourceIcon
                        anchors.fill: parent
                        source: pondMedia.appIcon
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                    }

                    Rectangle {
                        id: sourceBadgeMask
                        anchors.fill: parent
                        radius: width / 2
                        visible: false
                        layer.enabled: true
                    }
                }
            }
        }

        // Metadata clipped neatly as card narrows, with marquee scroll + pause when text overflows
        Item {
            id: metaBox
            visible: !pondMedia.isAutoIdleEdit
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
                readonly property bool fadeActive: overflow > 1 && width > 16 && pondMedia.widthProgress < 0.25
                readonly property real leftFade: fadeActive ? Math.min(1, Math.max(0, scrollOffset / 8)) : 0
                readonly property real rightFade: fadeActive ? Math.min(1, Math.max(0, (overflow - scrollOffset) / 8)) : 0
                readonly property real fadeFraction: Math.min(0.28, 22 / Math.max(1, width))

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

                Item {
                    id: mqViewport
                    anchors.fill: parent
                    clip: true
                    layer.enabled: mq.fadeActive
                    layer.effect: MultiEffect {
                        autoPaddingEnabled: false
                        maskEnabled: true
                        maskSource: fadeMask
                        maskThresholdMin: 0.01
                        maskSpreadAtMin: 0.99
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

                    Rectangle {
                        id: fadeMask
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 1.0 - mq.leftFade) }
                            GradientStop { position: mq.fadeFraction; color: "#FFFFFF" }
                            GradientStop { position: 1.0 - mq.fadeFraction; color: "#FFFFFF" }
                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 1.0 - mq.rightFade) }
                        }
                    }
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

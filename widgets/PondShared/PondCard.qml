import QtQuick

// Base sidebar card container with unified surface fill, translucent outline,
// hover transition, and optional collapse-width corner radius interpolation.
Rectangle {
    id: root

    required property PondStyle style
    default property alias bodyData: innerContent.data
    property bool contentClipped: true
    property bool interactiveHover: true
    property color classicColor: style.sidebarBackground
    property bool animateClassicColor: false
    property real collapseWidthProgress: -1

    readonly property bool cardHovered: cardHover.hovered

    color: style.translucent
        ? (interactiveHover && cardHovered ? style.sidebarCardHoverFill : style.sidebarCardFill)
        : classicColor
    border.width: style.translucent ? 1 : 0
    border.color: style.sidebarCardOutline
    radius: (collapseWidthProgress >= 0 && style.translucent)
        ? style.lerp(style.cardExpandedRadius, style.cardRadius, collapseWidthProgress)
        : style.cardRadius
    antialiasing: true

    Behavior on color {
        enabled: root.style.translucent || root.animateClassicColor
        ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
    }

    Item {
        id: innerContent
        anchors.fill: parent
        clip: root.contentClipped
    }

    HoverHandler {
        id: cardHover
    }
}

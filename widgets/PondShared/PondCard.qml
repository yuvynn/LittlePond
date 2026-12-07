import QtQuick

Rectangle {
    id: root

    required property PondStyle style
    default property alias bodyData: innerContent.data
    property bool contentClipped: true
    property bool interactiveHover: true
    property color classicColor: style.sidebarBackground
    property bool animateClassicColor: false

    readonly property bool cardHovered: cardHover.hovered

    color: style.translucent
        ? (interactiveHover && cardHovered ? style.sidebarCardHoverFill : style.sidebarCardFill)
        : classicColor
    border.width: style.translucent ? 1 : 0
    border.color: style.sidebarCardOutline
    radius: style.cardRadius
    antialiasing: true

    Behavior on color {
        enabled: root.style.translucent || root.animateClassicColor
        ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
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

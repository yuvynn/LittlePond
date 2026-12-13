import QtQuick

// Shared interactive list/setting row container with standardized hover & border states.
Rectangle {
    id: root

    required property PondStyle style
    default property alias content: rowBody.data

    property int rowHeight: style.rowHeight
    property int rowRadius: style.rowRadius
    property bool bordered: false
    property bool clickable: true
    property bool selected: false
    property color restFill: bordered ? style.drawerFill : "transparent"
    property color hoverFill: bordered ? style.drawerHover : style.drawerRowHover
    property color selectedFill: style.selectFill
    property color borderColor: style.outline

    readonly property bool hovered: rowHover.hovered && clickable && enabled

    signal clicked

    implicitHeight: rowHeight
    height: rowHeight
    radius: rowRadius
    color: selected ? selectedFill : (hovered ? hoverFill : restFill)
    border.width: bordered ? 1 : 0
    border.color: borderColor
    antialiasing: true

    Behavior on color {
        ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
    }

    Item {
        id: rowBody
        anchors.fill: parent
    }

    HoverHandler {
        id: rowHover
        enabled: root.clickable && root.enabled
        cursorShape: root.clickable && root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        enabled: root.clickable && root.enabled
        onTapped: root.clicked()
    }
}

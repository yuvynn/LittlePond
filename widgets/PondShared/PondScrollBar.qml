import QtQuick
import QtQuick.Controls

// Shared 4px minimal vertical scrollbar aligned along a modal's right edge.
// Bind `flickable` to sync with a ListView, GridView, or Flickable.
ScrollBar {
    id: root

    required property PondStyle style
    property Flickable flickable: null
    property real edgeMargin: 6
    property real verticalInset: 30

    orientation: Qt.Vertical
    x: parent ? parent.width - edgeMargin : 0
    y: verticalInset
    z: 2
    width: 4
    height: parent ? Math.max(0, parent.height - verticalInset * 2) : 0
    padding: 0
    size: flickable ? flickable.visibleArea.heightRatio : 1
    visible: size < 0.999

    background: Item {}

    contentItem: Rectangle {
        implicitWidth: 4
        radius: 2
        color: Qt.alpha(root.style.text, root.pressed ? 0.32 : (root.hovered ? 0.22 : 0.14))

        Behavior on color {
            ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
        }
    }

    Binding on position {
        value: root.flickable ? root.flickable.visibleArea.yPosition : 0
        when: root.flickable !== null && !root.pressed
        restoreMode: Binding.RestoreNone
    }

    onPositionChanged: {
        if (pressed && flickable && size > 0)
            flickable.contentY = flickable.originY - flickable.topMargin + position * flickable.height / size
    }
}

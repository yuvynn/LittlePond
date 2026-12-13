import QtQuick

// Shared top scroll-fade gradient shown when a stacked popup list has scrolled down.
Rectangle {
    id: root

    required property PondStyle style
    property bool shown: false

    height: 16
    opacity: shown ? 1 : 0
    visible: opacity > 0.001

    gradient: Gradient {
        GradientStop { position: 0.0; color: root.style.scrollShadeColor }
        GradientStop { position: 1.0; color: "transparent" }
    }

    Behavior on opacity {
        NumberAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
    }
}

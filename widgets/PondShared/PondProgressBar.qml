import QtQuick

// Shared horizontal progress / status bar with optional smooth fill animation.
Rectangle {
    id: root

    required property PondStyle style
    property real value: 0 // 0..1
    property int barHeight: 3
    property real barRadius: barHeight / 2
    property real minFillWidth: 0
    property color trackColor: style.sidebarSliderTrack
    property color fillColor: style.text
    property bool animated: true
    property int animationDuration: style.progressDuration

    readonly property real clampedValue: style.clamp01(value)

    implicitHeight: barHeight
    height: barHeight
    radius: barRadius
    color: trackColor
    antialiasing: true

    Rectangle {
        height: parent.height
        width: root.clampedValue <= 0 ? root.minFillWidth
            : Math.max(root.minFillWidth, parent.width * root.clampedValue)
        radius: root.barRadius
        color: root.fillColor
        antialiasing: true

        Behavior on width {
            enabled: root.animated
            NumberAnimation { duration: root.animationDuration; easing.type: Easing.OutCubic }
        }
        Behavior on color {
            enabled: root.animated
            ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
        }
    }
}

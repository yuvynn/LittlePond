pragma ComponentBehavior: Bound

import QtQuick

// PondOS Minimap Terminal Indicator (matching shell/minimap/TerminalIndicator.qml)
// Variants: 1 = Square, 2 = Hourglass, 3 = Sprout (4 frames), 4 = Flower
// States: "working" (animated), "unread" / "attention" (orange), "read" (green/ready)
Item {
    id: root

    property string dotState: "read"
    property int loaderVariant: 1
    property int animationFrame: 0
    readonly property int variant: Math.max(1, Math.min(4, loaderVariant))
    readonly property int workingFrameCount: variant === 3 ? 4 : 2
    readonly property bool animating: visible && dotState === "working"
    readonly property bool orange: dotState === "unread" || dotState === "attention"

    implicitWidth: 24
    implicitHeight: 24
    width: implicitWidth
    height: implicitHeight

    onAnimatingChanged: animationFrame = 0
    onLoaderVariantChanged: {
        animationFrame = 0
        if (animating)
            frameTimer.restart()
    }

    Timer {
        id: frameTimer
        interval: 500
        repeat: true
        running: root.animating
        onTriggered: root.animationFrame = (root.animationFrame + 1) % root.workingFrameCount
    }

    Rectangle {
        id: square
        anchors.centerIn: parent
        visible: root.variant === 1
        width: 14
        height: 14
        radius: 2
        antialiasing: true
        rotation: root.orange || (root.dotState === "working" && root.animationFrame === 1) ? 45 : 0
        color: root.dotState === "working" ? "#CBA6F7"
            : root.orange ? "#FF9F67" : "#CBE25B"

        Behavior on rotation {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
        Behavior on color {
            ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
        }
    }

    // Keep SVG frames loaded so animation only toggles visibility (low memory & zero flicker)
    Repeater {
        model: root.variant === 1 ? 0 : root.workingFrameCount + 2

        delegate: Image {
            required property int index
            anchors.centerIn: parent
            visible: root.dotState === "working"
                ? index === root.animationFrame
                : index === root.workingFrameCount + (root.orange ? 0 : 1)
            width: root.variant === 2 ? 22 : 24
            height: width
            sourceSize: Qt.size(48, 48)
            fillMode: Image.PreserveAspectFit
            smooth: true
            source: Qt.resolvedUrl(
                "../Shared/assets/terminal-loaders/"
                + ["square", "hourglass", "sprout", "flower"][root.variant - 1]
                + "-"
                + (index < root.workingFrameCount
                    ? "working-" + (index + 1)
                    : (index === root.workingFrameCount ? "unread" : "read"))
                + ".svg"
            )
        }
    }
}

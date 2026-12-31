pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// PondOS circular install/uninstall progress & status indicator (matching shell/installs/Indicator.qml)
Item {
    id: root

    required property PondStyle style
    property string status: "installing" // "installing" | "installed" | "uninstalling" | "uninstalled" | "failed"
    property real progress: -1           // < 0 means indeterminate spinner, 0..1 determinate arc
    property real spinAngle: 0

    readonly property bool active: status === "installing" || status === "uninstalling"
    readonly property bool done: status === "installed" || status === "uninstalled"
    readonly property bool failed: status === "failed"
    readonly property bool indeterminate: active && progress < 0

    implicitWidth: 18
    implicitHeight: 18
    width: implicitWidth
    height: implicitHeight

    NumberAnimation on spinAngle {
        running: root.visible && root.indeterminate
        from: 0
        to: 360
        duration: 1100
        loops: Animation.Infinite
    }

    // Track ring + arc while installing / uninstalling
    Shape {
        anchors.fill: parent
        visible: root.active
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Qt.alpha(root.style.text, 0.18)
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: 9
                centerY: 9
                radiusX: 7
                radiusY: 7
                startAngle: 0
                sweepAngle: 360
            }
        }

        ShapePath {
            strokeColor: root.style.accent
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: 9
                centerY: 9
                radiusX: 7
                radiusY: 7
                startAngle: root.indeterminate ? (root.spinAngle - 90) : -90
                sweepAngle: root.indeterminate ? 105 : Math.max(12, Math.min(360, root.progress * 360))
            }
        }
    }

    // Completed check icon
    Image {
        anchors.centerIn: parent
        width: 14
        height: 14
        visible: root.done
        source: Qt.resolvedUrl("assets/installs/check.svg")
        sourceSize: Qt.size(28, 28)
        fillMode: Image.PreserveAspectFit
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: "#cef058"
        }
    }

    // Failed cross icon
    Image {
        anchors.centerIn: parent
        width: 13
        height: 13
        visible: root.failed
        source: Qt.resolvedUrl("assets/installs/cross.svg")
        sourceSize: Qt.size(26, 26)
        fillMode: Image.PreserveAspectFit
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: root.style.errorText
        }
    }
}

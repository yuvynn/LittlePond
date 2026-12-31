import QtQuick
import QtQuick.Shapes

// Shared 24x24 animated checkbox matching PondOS form controls.
Rectangle {
    id: root

    required property PondStyle style
    property bool checked: false

    signal toggled

    implicitWidth: 24
    implicitHeight: 24
    width: 24
    height: 24
    radius: style.radiusSm
    color: cbHover.hovered ? style.checkHover : style.checkFill
    antialiasing: true

    Behavior on color {
        ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
    }

    Shape {
        anchors.centerIn: parent
        width: 20
        height: 20
        visible: root.checked
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.style.checkMark
            strokeWidth: 2
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            startX: 4; startY: 10
            PathLine { x: 8.5; y: 14.5 }
            PathLine { x: 16; y: 6 }
        }
    }

    HoverHandler {
        id: cbHover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.toggled()
    }
}

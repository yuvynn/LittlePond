import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: root

    required property PondStyle style
    property string accessibleLabel: "Close"
    signal clicked

    implicitWidth: 40
    implicitHeight: 40
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: accessibleLabel
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: root.style.rowRadius
        color: closeHover.hovered ? root.style.closeHover : root.style.closeFill
        border.width: root.style.translucent && !closeHover.hovered ? 0 : 1
        border.color: closeHover.hovered ? root.style.closeHoverBorder : root.style.closeBorder
        antialiasing: true

        Behavior on color {
            ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
        }
        Behavior on border.color {
            ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
        }

        // Gradient-fading PanelBorder when translucent and resting
        Shape {
            anchors.fill: parent
            opacity: 0.4
            visible: root.style.translucent && !closeHover.hovered && width > 1 && height > 1
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 1
                fillColor: "transparent"
                strokeGradient: LinearGradient {
                    y2: bg.height
                    GradientStop { position: 0; color: root.style.closeBorder }
                    GradientStop { position: 1; color: Qt.alpha(root.style.closeBorder, 0) }
                }
                PathRectangle {
                    x: 0.5
                    y: 0.5
                    width: Math.max(0, bg.width - 1)
                    height: Math.max(0, bg.height - 1)
                    radius: 11.5
                }
            }
        }

        Image {
            id: glyphImg
            anchors.centerIn: parent
            width: 20
            height: 20
            source: Qt.resolvedUrl("assets/wifi/close.svg")
            sourceSize: Qt.size(40, 40)
            layer.enabled: root.style.translucent && (closeHover.hovered || !Qt.colorEqual(root.style.closeGlyph, "#FFFFFF"))
            layer.effect: MultiEffect {
                colorization: 1
                colorizationColor: closeHover.hovered ? root.style.closeHoverGlyph : root.style.closeGlyph
            }
        }
    }

    HoverHandler {
        id: closeHover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.clicked()
    }
}

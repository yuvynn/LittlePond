pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

// PondOS panel surface matching PanelBackground.qml + PanelBorder.qml + CardLayer.qml:
// - Uses theme gradient stops when defined (or solid panelSurface/modalSurface when null)
// - Paints the vertical gradient-fading outline (opacity 0.4 -> 0 at bottom) when translucent
// - Paints a crisp 1px border when non-translucent (Unthemed)
Rectangle {
    id: root

    required property PondStyle style
    property bool modalMode: false
    property bool useCalendarGradient: false
    property bool stacked: false
    property real backingAmount: 0
    property real borderRadius: style.panelRadius
    property color customBorderColor: modalMode ? style.modalBorder : style.panelBorder
    property var stops: modalMode ? style.modalStops
        : useCalendarGradient ? style.calendarStops : style.panelStops

    readonly property bool hasGradient: !stacked && stops && stops.length > 0
    readonly property color solidFill: modalMode ? style.modalSurface : style.panelSurface
    readonly property color unthemedBackFill: Qt.rgba(
        style.lerp(style.surface.r, style.backSurface.r, backingAmount),
        style.lerp(style.surface.g, style.backSurface.g, backingAmount),
        style.lerp(style.surface.b, style.backSurface.b, backingAmount),
        1
    )

    radius: borderRadius
    color: stacked || hasGradient ? "transparent"
        : style.translucent ? solidFill : unthemedBackFill
    border.width: stacked || style.translucent ? 0 : 1
    border.color: customBorderColor
    antialiasing: true
    clip: true

    function stopAt(idx: int): var {
        if (!stops || stops.length === 0)
            return { position: idx === 0 ? 0.0 : 1.0, color: "transparent" }
        const clamped = Math.min(idx, stops.length - 1)
        return stops[clamped]
    }

    Gradient {
        id: dynamicGradient
        orientation: Gradient.Vertical
        GradientStop { position: root.stopAt(0).position; color: root.stopAt(0).color }
        GradientStop { position: root.stopAt(1).position; color: root.stopAt(1).color }
        GradientStop { position: root.stopAt(2).position; color: root.stopAt(2).color }
        GradientStop { position: root.stopAt(3).position; color: root.stopAt(3).color }
        GradientStop { position: root.stopAt(4).position; color: root.stopAt(4).color }
    }

    Rectangle {
        anchors.fill: parent
        z: -1
        visible: root.hasGradient
        radius: root.radius
        antialiasing: true
        gradient: dynamicGradient
    }

    // PondOS PanelBorder: outline fades out towards the bottom edge when translucent
    Shape {
        anchors.fill: parent
        z: 10
        opacity: 0.4
        visible: root.style.translucent && !root.stacked && width > 1 && height > 1
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 1
            fillColor: "transparent"
            strokeGradient: LinearGradient {
                y2: root.height
                GradientStop { position: 0; color: root.customBorderColor }
                GradientStop { position: 1; color: Qt.alpha(root.customBorderColor, 0) }
            }
            PathRectangle {
                x: 0.5
                y: 0.5
                width: Math.max(0, root.width - 1)
                height: Math.max(0, root.height - 1)
                radius: Math.max(0, root.radius - 0.5)
            }
        }
    }
}

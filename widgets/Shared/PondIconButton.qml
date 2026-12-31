import QtQuick

// Shared square/rounded icon button with unified hover feedback and optional tinting.
// Variants:
//   - "subtle"  : Transparent rest, drawerRowHover on hover (32px, r: 8)
//   - "filled"  : drawerFill rest, controlHover on hover (28-32px, r: 8)
//   - "ghost"   : No background pill, opacity-only hover (e.g. audio mixer / pagination)
//   - "compact" : 24px compact nav icon button (r: 6, subtleHoverStrong on hover)
Rectangle {
    id: root

    required property PondStyle style
    property string variant: "subtle"
    property url iconSource: ""
    property int size: variant === "compact" ? style.iconButtonCompactSize : style.iconButtonSize
    property real iconSize: variant === "compact" ? 16 : 16
    property real iconWidth: iconSize
    property real iconHeight: iconSize
    property real iconRotation: 0
    property int buttonRadius: variant === "compact" ? style.radiusSm : style.radiusMd
    property bool tinted: true
    property bool forceTint: false
    property color iconTint: style.text
    property real restIconOpacity: variant === "ghost" ? 0.7 : 0.85
    property real hoverIconOpacity: 1.0
    property bool selected: false

    property color restFill: variant === "filled" ? style.drawerFill : "transparent"
    property color hoverFill: variant === "filled" ? style.controlHover
        : variant === "compact" ? style.subtleHoverStrong
        : variant === "ghost" ? "transparent"
        : style.drawerRowHover
    property color selectedFill: style.drawerHover

    readonly property bool hovered: iconHover.hovered && enabled

    signal clicked

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
    radius: buttonRadius
    color: selected ? selectedFill : (hovered ? hoverFill : restFill)
    opacity: enabled ? 1.0 : 0.35
    antialiasing: true

    Behavior on color {
        ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
    }

    PondIcon {
        anchors.centerIn: parent
        style: root.style
        source: root.iconSource
        iconWidth: root.iconWidth
        iconHeight: root.iconHeight
        iconRotation: root.iconRotation
        tintColor: root.iconTint
        tinted: root.tinted
        forceTint: root.forceTint
        opacity: (root.hovered || root.selected) ? root.hoverIconOpacity : root.restIconOpacity

        Behavior on opacity {
            NumberAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
        }
    }

    HoverHandler {
        id: iconHover
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        enabled: root.enabled
        onTapped: root.clicked()
    }
}

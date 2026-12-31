import QtQuick

// Shared interactive button following a base + variant modifier architecture.
// Variants:
//   - "primary"       : Full-pill CTA (48px height, radius 24, accent fill, 15px Medium)
//   - "secondary"     : Standard action button (40px height, radius 10, drawerFill, 13px Medium)
//   - "compact"       : Modal header action (36px height, radius 8, bordered, 12px Medium)
//   - "compactAccent" : Accent modal header action (36px height, radius 8, accent tint, 12px Medium)
//   - "ghost"         : Inline transparent action (40px height, radius 10, hover controlHover, 13px Medium)
Rectangle {
    id: root

    required property PondStyle style
    property string variant: "secondary"
    property string text: ""
    property url iconSource: ""
    property int iconSize: 16
    property bool iconTinted: true
    property real disabledOpacity: 0.4

    // Optional per-instance overrides
    property int buttonRadius: variant === "primary" ? style.radiusPill
        : (variant === "compact" || variant === "compactAccent") ? style.radiusMd
        : style.radiusLg
    property int labelPixelSize: variant === "primary" ? style.fontButton
        : (variant === "compact" || variant === "compactAccent") ? style.fontCaption
        : style.fontBody
    property int labelWeight: Font.Medium
    property real labelOpacity: variant === "secondary" ? 0.85 : 1.0
    // property bool bordered: variant === "compact" || variant === "compactAccent"

    property color restFill: variant === "primary" ? style.accent
        : variant === "compactAccent" ? Qt.alpha(style.accent, 0.22)
        : variant === "ghost" ? "transparent"
        : style.drawerFill
    property color hoverFill: variant === "primary" ? style.accentHover
        : variant === "compactAccent" ? Qt.alpha(style.accent, 0.34)
        : variant === "secondary" ? style.drawerHover
        : style.controlHover
    property color textColor: variant === "primary" ? style.accentText
        : variant === "compactAccent" ? style.accent
        : style.text
    property color borderColor: variant === "compactAccent" ? Qt.alpha(style.accent, 0.45) : style.outline

    readonly property bool hovered: btnHover.hovered && enabled

    signal clicked

    implicitWidth: Math.max(
        variant === "compact" || variant === "compactAccent" ? 76 : 90,
        contentRow.implicitWidth + (variant === "compact" || variant === "compactAccent" ? 24 : 28)
    )
    implicitHeight: variant === "primary" ? style.buttonPrimaryHeight
        : (variant === "compact" || variant === "compactAccent") ? style.buttonCompactHeight
        : style.buttonSecondaryHeight
    radius: buttonRadius
    color: hovered ? hoverFill : restFill
    // border.width: bordered ? 1 : 0
    // border.color: borderColor
    opacity: enabled ? 1.0 : disabledOpacity
    antialiasing: true

    Behavior on color {
        ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: root.iconSource.toString().length > 0 && root.text.length > 0 ? 6 : 0

        PondIcon {
            visible: root.iconSource.toString().length > 0
            anchors.verticalCenter: parent.verticalCenter
            style: root.style
            size: root.iconSize
            source: root.iconSource
            tintColor: root.textColor
            tinted: root.iconTinted
            forceTint: root.iconTinted
        }

        Text {
            visible: root.text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.textColor
            opacity: root.labelOpacity
            font.family: root.style.bodyFontFamily
            font.weight: root.labelWeight
            font.pixelSize: root.labelPixelSize
        }
    }

    HoverHandler {
        id: btnHover
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        enabled: root.enabled
        onTapped: root.clicked()
    }
}

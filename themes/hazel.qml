import QtQuick
import Yasb.Themes

// PondOS Hazel theme for YASB 3.0 (matched to bflycomputer/pond-interface shell/themes/Hazel.qml)
Theme {
    id: theme

    readonly property string pondName: "hazel"
    readonly property bool pondTranslucent: true
    readonly property string pondBodyFontFamily: "Segoe UI Variable"
    readonly property string pondTitleFontFamily: "IBM Plex Serif"
    readonly property string pondMonoFontFamily: "Consolas"

    readonly property color pondText: "#FFF7E9"
    readonly property color pondAccent: "#CBA6F7"
    readonly property color pondPanelSurface: Qt.alpha("#202020", 0.8)
    readonly property color pondModalSurface: Qt.alpha("#292929", 0.8)
    readonly property color pondPanelBorder: Qt.alpha("#FFEFB7", 0.4)
    readonly property color pondModalBorder: Qt.alpha("#FFEFB7", 0.25)

    readonly property var pondPanelStops: [
        { position: 0.0, color: Qt.alpha("#1C1A0C", 0.9) },
        { position: 0.75, color: Qt.alpha("#2C271B", 0.9) },
        { position: 1.0, color: Qt.alpha("#403522", 0.9) }
    ]
    readonly property var pondCalendarStops: pondPanelStops
    readonly property var pondModalStops: pondPanelStops
    readonly property var pondCardHoverStops: []

    readonly property color pondTodayFill: "#D1C9FF"
    readonly property color pondWeekFill: Qt.rgba(1, 1, 1, 0.06)
    readonly property color pondSliderFill: "#FFF7E9"
    readonly property color pondSliderBubble: "#D1D1D1"
    readonly property color pondDrawerSliderTrack: Qt.alpha("#F9EFFF", 0.1)
    readonly property real pondDrawerToggleAlpha: 0.12

    readonly property color pondDrawerFill: Qt.alpha("#FFF0C5", 0.08)
    readonly property color pondDrawerHover: Qt.alpha("#FFF0C5", 0.3)
    readonly property color pondDrawerRowHover: Qt.alpha("#FFF0C5", 0.08)
    readonly property color pondFieldFocus: pondDrawerFill
    readonly property color pondSelectFill: Qt.alpha("#FFF0C5", 0.15)
    readonly property color pondCheckFill: Qt.rgba(0, 0, 0, 0.2)
    readonly property color pondCheckHover: Qt.rgba(0, 0, 0, 0.3)
    readonly property color pondCheckMark: "#D9D9D9"

    readonly property color pondCloseFill: "#3D3322"
    readonly property color pondCloseHover: pondAccent
    readonly property color pondCloseBorder: Qt.alpha("#FFEFB7", 0.25)
    readonly property color pondCloseHoverBorder: "#D8B9FD"
    readonly property color pondCloseGlyph: "#FFF3E0"
    readonly property color pondCloseHoverGlyph: "#38224D"

    readonly property real pondOverlayOpacity: 0.8
    readonly property color pondMenuCard: Qt.alpha("#615F4F", 0.5)
    readonly property color pondMenuControl: Qt.alpha("#615F4F", 0.5)
    readonly property color pondMenuCardHover: Qt.alpha("#806B46", 0.9)
    readonly property color pondMenuCardBorder: Qt.rgba(1, 1, 1, 0.4)
    readonly property color pondMenuCardHoverBorder: Qt.alpha("#FFEFB7", 0.4)
    readonly property color pondTrayHover: pondMenuControl
    readonly property color pondSessionControl: Qt.rgba(1, 1, 1, 0.15)

    readonly property color pondNotificationHover: pondDrawerFill
    readonly property color pondNotificationText: "#F8F9F9"
    readonly property color pondNotificationTitle: pondText
    readonly property color pondNotificationCloseFill: "#FFF0C5"
    readonly property color pondNotificationCloseHover: pondAccent
    readonly property color pondDismissGlyph: "#22254D"
    readonly property color pondDismissHoverGlyph: "#22254D"
    readonly property color pondInlineFill: Qt.alpha("#F9EFFF", 0.1)
    readonly property color pondInlineHoverFill: Qt.tint(Qt.alpha("#F9EFFF", 0.1), Qt.rgba(1, 1, 1, 0.04))

    readonly property color pondSidebarForeground: "#F8F9F9"
    readonly property color pondSidebarBackground: "#1D1D1D"
    readonly property color pondSidebarBorder: "#303030"
    readonly property color pondSidebarCardFill: Qt.rgba(0, 0, 0, 0.12)
    readonly property color pondSidebarCardHoverFill: Qt.tint(Qt.rgba(0, 0, 0, 0.12), Qt.rgba(1, 1, 1, 0.04))
    readonly property color pondSidebarCardOutline: Qt.alpha("#F9EFFF", 0.1)
    readonly property color pondSidebarInnerOutline: Qt.rgba(1, 1, 1, 0.20)
    readonly property color pondClockChipBorder: Qt.rgba(1, 1, 1, 0.20)
    readonly property color pondSidebarDivider: Qt.alpha("#F9EFFF", 0.1)
    readonly property color pondSidebarSliderTrack: Qt.rgba(1, 1, 1, 0.20)
    readonly property color pondSidebarButtonSelected: Qt.alpha("#F9EFFF", 0.1)
    readonly property color pondSidebarButtonHover: Qt.alpha("#F9EFFF", 0.1)
    readonly property color pondSidebarButtonRest: Qt.alpha("#F9EFFF", 0.0)
    readonly property color pondWorkspaceActive: Qt.rgba(1, 1, 1, 0.04)
    readonly property color pondWorkspaceCollapsedActive: Qt.rgba(1, 1, 1, 0.08)
    readonly property color pondWorkspaceActiveRing: Qt.alpha("#F9EFFF", 0.1)
    readonly property color pondWorkspaceHover: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondWorkspaceOutline: Qt.alpha("#F9EFFF", 0.1)
    readonly property color pondWorkspacePlaceholder: Qt.rgba(1, 1, 1, 0.30)

    colors {
        text: "#FFF7E9"
        textSecondary: Qt.alpha("#FFF7E9", 0.72)
        textTertiary: Qt.alpha("#FFF7E9", 0.50)
        textDisabled: Qt.alpha("#FFF7E9", 0.32)
        textOnAccent: "#4F3D64"
        background: "#1C1A0C"
        backgroundSecondary: "#131313"
        card: Qt.rgba(0, 0, 0, 0.12)
        cardBorder: Qt.alpha("#F9EFFF", 0.1)
        border: Qt.alpha("#FFEFB7", 0.4)
        divider: Qt.alpha("#F9EFFF", 0.1)
        hover: Qt.alpha("#FFF0C5", 0.08)
        pressed: Qt.alpha("#FFF0C5", 0.15)
        selected: Qt.alpha("#FFF0C5", 0.15)
        control: Qt.alpha("#FFF0C5", 0.08)
        controlHover: Qt.alpha("#FFF0C5", 0.3)
        controlPressed: Qt.alpha("#FFF0C5", 0.05)
        controlBorder: Qt.alpha("#FFEFB7", 0.25)
        smoke: Qt.alpha("#101010", 0.8)
        accent: "#CBA6F7"
        success: "#CBE25B"
        warning: "#FFE51D"
        critical: "#FB9B89"
    }

    bar {
        background: Qt.rgba(0, 0, 0, 0.12)
        border: Qt.alpha("#F9EFFF", 0.1)
        font.family: "Segoe UI Variable"
        font.pixelSize: 13
        iconFont.family: "Segoe Fluent Icons"
        iconFont.pixelSize: 16
    }

    popup {
        background: Qt.alpha("#1C1A0C", 0.9)
        border: Qt.alpha("#FFEFB7", 0.4)
        radius: 16
        gap: 10
        openDuration: 220
        closeDuration: 180
        font.family: "Segoe UI Variable"
        iconFont.family: "Segoe Fluent Icons"
    }

    menu {
        background: "#221B15"
        border: "#45372B"
        radius: 12
        font.family: "Segoe UI Variable"
        font.pixelSize: 13
        openDuration: 150
    }
}

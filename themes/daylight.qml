import QtQuick
import Yasb.Themes

// PondOS Daylight theme for YASB 3.0 (matched to bflycomputer/pond-interface shell/themes/Daylight.qml)
Theme {
    id: theme

    readonly property string pondName: "daylight"
    readonly property bool pondTranslucent: true
    readonly property string pondBodyFontFamily: "Segoe UI Variable"
    readonly property string pondTitleFontFamily: "IBM Plex Serif"
    readonly property string pondMonoFontFamily: "Consolas"

    readonly property color pondText: "#FFFFFF"
    readonly property color pondAccent: "#CBA6F7"
    readonly property color pondPanelSurface: Qt.alpha("#202020", 0.8)
    readonly property color pondModalSurface: Qt.alpha("#292929", 0.8)
    readonly property color pondPanelBorder: Qt.alpha("#2F2F2F", 0.8)
    readonly property color pondModalBorder: pondPanelBorder

    readonly property var pondPanelStops: []
    readonly property var pondCalendarStops: []
    readonly property var pondModalStops: []
    readonly property var pondCardHoverStops: []

    readonly property color pondTodayFill: pondAccent
    readonly property color pondWeekFill: Qt.rgba(1, 1, 1, 0.06)
    readonly property color pondSliderFill: "#E7E7E7"
    readonly property color pondSliderBubble: "#D1D1D1"
    readonly property color pondDrawerSliderTrack: Qt.alpha("#F9EFFF", 0.1)
    readonly property real pondDrawerToggleAlpha: 0.12

    readonly property color pondDrawerFill: Qt.rgba(1, 1, 1, 0.08)
    readonly property color pondDrawerHover: Qt.rgba(1, 1, 1, 0.12)
    readonly property color pondDrawerRowHover: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondFieldFocus: pondDrawerFill
    readonly property color pondSelectFill: Qt.rgba(1, 1, 1, 0.12)
    readonly property color pondCheckFill: Qt.rgba(0, 0, 0, 0.2)
    readonly property color pondCheckHover: Qt.rgba(0, 0, 0, 0.3)
    readonly property color pondCheckMark: "#D9D9D9"

    readonly property color pondCloseFill: "#323232"
    readonly property color pondCloseHover: pondAccent
    readonly property color pondCloseBorder: Qt.alpha("#575757", 0.5)
    readonly property color pondCloseHoverBorder: Qt.alpha("#684098", 0.5)
    readonly property color pondCloseGlyph: "#FFFFFF"
    readonly property color pondCloseHoverGlyph: "#38224D"

    readonly property real pondOverlayOpacity: 0.8
    readonly property color pondMenuCard: Qt.alpha("#494949", 0.5)
    readonly property color pondMenuControl: Qt.alpha("#56575E", 0.5)
    readonly property color pondMenuCardHover: Qt.alpha("#707070", 0.5)
    readonly property color pondMenuCardBorder: "transparent"
    readonly property color pondMenuCardHoverBorder: "transparent"
    readonly property color pondTrayHover: pondMenuControl
    readonly property color pondSessionControl: Qt.rgba(1, 1, 1, 0.15)

    readonly property color pondNotificationHover: pondDrawerFill
    readonly property color pondNotificationText: "#F8F9F9"
    readonly property color pondNotificationTitle: pondText
    readonly property color pondNotificationCloseFill: "#D1C9FF"
    readonly property color pondNotificationCloseHover: pondAccent
    readonly property color pondDismissGlyph: "#38224D"
    readonly property color pondDismissHoverGlyph: "#000000"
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
        text: "#FFFFFF"
        textSecondary: Qt.alpha("#FFFFFF", 0.74)
        textTertiary: Qt.alpha("#FFFFFF", 0.50)
        textDisabled: Qt.alpha("#FFFFFF", 0.32)
        textOnAccent: "#4F3D64"
        background: "#202020"
        backgroundSecondary: "#131313"
        card: Qt.rgba(0, 0, 0, 0.12)
        cardBorder: Qt.alpha("#F9EFFF", 0.1)
        border: Qt.alpha("#2F2F2F", 0.8)
        divider: Qt.alpha("#F9EFFF", 0.1)
        hover: Qt.rgba(1, 1, 1, 0.10)
        pressed: Qt.rgba(1, 1, 1, 0.16)
        selected: Qt.rgba(1, 1, 1, 0.12)
        control: Qt.rgba(1, 1, 1, 0.08)
        controlHover: Qt.rgba(1, 1, 1, 0.12)
        controlPressed: Qt.rgba(1, 1, 1, 0.05)
        controlBorder: Qt.rgba(1, 1, 1, 0.18)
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
        background: Qt.alpha("#202020", 0.8)
        border: Qt.alpha("#2F2F2F", 0.8)
        radius: 16
        gap: 10
        openDuration: 220
        closeDuration: 180
        font.family: "Segoe UI Variable"
        iconFont.family: "Segoe Fluent Icons"
    }

    menu {
        background: "#191A1B"
        border: "#3A3A3A"
        radius: 12
        font.family: "Segoe UI Variable"
        font.pixelSize: 13
        openDuration: 150
    }
}

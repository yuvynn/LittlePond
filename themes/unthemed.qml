import QtQuick
import Yasb.Themes

// PondOS Unthemed theme for YASB 3.0 (matched to bflycomputer/pond-interface shell/themes/Unthemed.qml)
Theme {
    id: theme

    readonly property string pondName: "unthemed"
    readonly property bool pondTranslucent: false
    readonly property string pondBodyFontFamily: "Segoe UI Variable"
    readonly property string pondTitleFontFamily: "IBM Plex Serif"
    readonly property string pondMonoFontFamily: "Consolas"

    readonly property color pondText: "#FFFFFF"
    readonly property color pondAccent: "#CBA6F7"
    readonly property color pondPanelSurface: "#1D1D1D"
    readonly property color pondModalSurface: "#1D1D1D"
    readonly property color pondPanelBorder: Qt.alpha("#3D3D3D", 0.8)
    readonly property color pondModalBorder: pondPanelBorder

    readonly property var pondPanelStops: []
    readonly property var pondCalendarStops: []
    readonly property var pondModalStops: []
    readonly property var pondCardHoverStops: []

    readonly property color pondTodayFill: "#D1C9FF"
    readonly property color pondWeekFill: Qt.rgba(1, 1, 1, 0.06)
    readonly property color pondSliderFill: "#E7E7E7"
    readonly property color pondSliderBubble: "#D1D1D1"
    readonly property color pondDrawerSliderTrack: Qt.rgba(1, 1, 1, 0.07)
    readonly property real pondDrawerToggleAlpha: 0.06

    readonly property color pondDrawerFill: Qt.rgba(1, 1, 1, 0.05)
    readonly property color pondDrawerHover: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondDrawerRowHover: Qt.rgba(1, 1, 1, 0.06)
    readonly property color pondFieldFocus: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondSelectFill: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondCheckFill: "#262626"
    readonly property color pondCheckHover: "#303030"
    readonly property color pondCheckMark: "#CBA6F7"

    readonly property color pondCloseFill: "#262626"
    readonly property color pondCloseHover: "#303030"
    readonly property color pondCloseBorder: Qt.alpha("#3D3D3D", 0.5)
    readonly property color pondCloseHoverBorder: pondCloseBorder
    readonly property color pondCloseGlyph: "#FFFFFF"
    readonly property color pondCloseHoverGlyph: "#38224D"

    readonly property real pondOverlayOpacity: 0.7
    readonly property color pondMenuCard: "#1D1D1D"
    readonly property color pondMenuControl: "#1D1D1D"
    readonly property color pondMenuCardHover: Qt.tint("#1D1D1D", Qt.rgba(1, 1, 1, 0.06))
    readonly property color pondMenuCardBorder: "transparent"
    readonly property color pondMenuCardHoverBorder: "transparent"
    readonly property color pondTrayHover: Qt.rgba(1, 1, 1, 0.06)
    readonly property color pondSessionControl: Qt.rgba(1, 1, 1, 0.07)

    readonly property color pondNotificationHover: Qt.rgba(1, 1, 1, 0.06)
    readonly property color pondNotificationText: "#F8F9F9"
    readonly property color pondNotificationTitle: "#F8F9F9"
    readonly property color pondNotificationCloseFill: "#303030"
    readonly property color pondNotificationCloseHover: "#3D3D3D"
    readonly property color pondDismissGlyph: "#38224D"
    readonly property color pondDismissHoverGlyph: "#000000"
    readonly property color pondInlineFill: "#242424"
    readonly property color pondInlineHoverFill: "#313131"

    readonly property color pondSidebarForeground: "#F8F9F9"
    readonly property color pondSidebarBackground: "#1D1D1D"
    readonly property color pondSidebarBorder: "#303030"
    readonly property color pondSidebarCardFill: Qt.rgba(0, 0, 0, 0.10)
    readonly property color pondSidebarCardHoverFill: Qt.tint(Qt.rgba(0, 0, 0, 0.10), Qt.rgba(1, 1, 1, 0.04))
    readonly property color pondSidebarCardOutline: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondSidebarInnerOutline: "#303030"
    readonly property color pondClockChipBorder: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondSidebarDivider: "#383838"
    readonly property color pondSidebarSliderTrack: Qt.rgba(1, 1, 1, 0.07)
    readonly property color pondSidebarButtonSelected: "#303030"
    readonly property color pondSidebarButtonHover: "#262626"
    readonly property color pondSidebarButtonRest: Qt.rgba(38 / 255, 38 / 255, 38 / 255, 0)
    readonly property color pondWorkspaceActive: "#262626"
    readonly property color pondWorkspaceCollapsedActive: "#262626"
    readonly property color pondWorkspaceActiveRing: "#303030"
    readonly property color pondWorkspaceHover: "#303030"
    readonly property color pondWorkspaceOutline: "#303030"
    readonly property color pondWorkspacePlaceholder: "#303030"

    colors {
        text: "#FFFFFF"
        textSecondary: Qt.alpha("#FFFFFF", 0.72)
        textTertiary: Qt.alpha("#FFFFFF", 0.50)
        textDisabled: Qt.alpha("#FFFFFF", 0.32)
        textOnAccent: "#4F3D64"
        background: "#1D1D1D"
        backgroundSecondary: "#131313"
        card: "#1D1D1D"
        cardBorder: "transparent"
        border: "#3D3D3D"
        divider: "#383838"
        hover: "#262626"
        pressed: "#303030"
        selected: Qt.rgba(1, 1, 1, 0.10)
        control: Qt.rgba(1, 1, 1, 0.05)
        controlHover: Qt.rgba(1, 1, 1, 0.10)
        controlPressed: Qt.rgba(1, 1, 1, 0.04)
        controlBorder: "#303030"
        smoke: Qt.alpha("#101010", 0.7)
        accent: "#CBA6F7"
        success: "#CBE25B"
        warning: "#FFE51D"
        critical: "#FB9B89"
    }

    bar {
        background: "#1D1D1D"
        border: "#303030"
        font.family: "Segoe UI Variable"
        font.pixelSize: 13
        iconFont.family: "Segoe Fluent Icons"
        iconFont.pixelSize: 16
    }

    popup {
        background: "#1D1D1D"
        border: Qt.alpha("#3D3D3D", 0.8)
        radius: 16
        gap: 10
        openDuration: 220
        closeDuration: 180
        font.family: "Segoe UI Variable"
        iconFont.family: "Segoe Fluent Icons"
    }

    menu {
        background: "#1D1D1D"
        border: "#3D3D3D"
        radius: 12
        font.family: "Segoe UI Variable"
        font.pixelSize: 13
        openDuration: 150
    }
}

import QtQuick
import Yasb.Themes

// PondOS Wind (Dark) theme for YASB 3.0 — Windows 11 Acrylic / Mica Dark
Theme {
    id: theme

    readonly property string pondName: "wind"
    readonly property bool pondTranslucent: true
    readonly property string pondBodyFontFamily: "Onest"
    readonly property string pondTitleFontFamily: "ABC Gramercy Variable Unlicensed Trial"
    readonly property string pondMonoFontFamily: "Consolas"

    readonly property color pondText: "#FFFFFF"
    readonly property color pondAccent: "#96B8B0"
    readonly property color pondPanelSurface: Qt.rgba(34 / 255, 32 / 255, 31 / 255, 0.74)
    readonly property color pondModalSurface: Qt.rgba(38 / 255, 36 / 255, 35 / 255, 0.80)
    readonly property color pondPanelBorder: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondModalBorder: pondPanelBorder

    readonly property var pondPanelStops: []
    readonly property var pondCalendarStops: []
    readonly property var pondModalStops: []
    readonly property var pondCardHoverStops: []

    readonly property color pondTodayFill: "#96B8B0"
    readonly property color pondWeekFill: Qt.rgba(1, 1, 1, 0.05)
    readonly property color pondSliderFill: "#E7E7E7"
    readonly property color pondSliderBubble: "#D1D1D1"
    readonly property color pondDrawerSliderTrack: Qt.rgba(1, 1, 1, 0.10)
    readonly property real pondDrawerToggleAlpha: 0.10

    readonly property color pondDrawerFill: Qt.rgba(1, 1, 1, 0.055)
    readonly property color pondDrawerHover: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondDrawerRowHover: Qt.rgba(1, 1, 1, 0.07)
    readonly property color pondFieldFocus: Qt.rgba(1, 1, 1, 0.09)
    readonly property color pondSelectFill: Qt.rgba(1, 1, 1, 0.08)
    readonly property color pondCheckFill: Qt.rgba(0, 0, 0, 0.22)
    readonly property color pondCheckHover: Qt.rgba(0, 0, 0, 0.34)
    readonly property color pondCheckMark: "#96B8B0"

    readonly property color pondCloseFill: "#2C2B2A"
    readonly property color pondCloseHover: "#96B8B0"
    readonly property color pondCloseBorder: "#3F3D3B"
    readonly property color pondCloseHoverBorder: "#96B8B0"
    readonly property color pondCloseGlyph: "#FFFFFF"
    readonly property color pondCloseHoverGlyph: "#1A2220"

    readonly property real pondOverlayOpacity: 0.78
    readonly property color pondMenuCard: Qt.rgba(44 / 255, 42 / 255, 40 / 255, 0.65)
    readonly property color pondMenuControl: Qt.rgba(58 / 255, 56 / 255, 54 / 255, 0.60)
    readonly property color pondMenuCardHover: Qt.rgba(72 / 255, 70 / 255, 68 / 255, 0.68)
    readonly property color pondMenuCardBorder: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondMenuCardHoverBorder: "#96B8B0"
    readonly property color pondTrayHover: pondMenuControl
    readonly property color pondSessionControl: Qt.rgba(1, 1, 1, 0.12)

    readonly property color pondNotificationHover: pondDrawerFill
    readonly property color pondNotificationText: "#F5F5F5"
    readonly property color pondNotificationTitle: "#FFFFFF"
    readonly property color pondNotificationCloseFill: "#96B8B0"
    readonly property color pondNotificationCloseHover: "#ACC9C2"
    readonly property color pondDismissGlyph: "#1A2220"
    readonly property color pondDismissHoverGlyph: "#0F1413"
    readonly property color pondInlineFill: Qt.rgba(1, 1, 1, 0.07)
    readonly property color pondInlineHoverFill: Qt.rgba(1, 1, 1, 0.11)

    readonly property color pondSidebarForeground: "#FFFFFF"
    readonly property color pondSidebarBackground: "#202020"
    readonly property color pondSidebarBorder: Qt.rgba(1, 1, 1, 0.08)
    readonly property color pondSidebarCardFill: Qt.rgba(34 / 255, 32 / 255, 31 / 255, 0.64)
    readonly property color pondSidebarCardHoverFill: Qt.rgba(46 / 255, 44 / 255, 42 / 255, 0.72)
    readonly property color pondSidebarCardOutline: Qt.rgba(1, 1, 1, 0.09)
    readonly property color pondSidebarInnerOutline: Qt.rgba(1, 1, 1, 0.16)
    readonly property color pondClockChipBorder: Qt.rgba(1, 1, 1, 0.14)
    readonly property color pondSidebarDivider: Qt.rgba(1, 1, 1, 0.08)
    readonly property color pondSidebarSliderTrack: Qt.rgba(1, 1, 1, 0.16)
    readonly property color pondSidebarButtonSelected: Qt.rgba(1, 1, 1, 0.10)
    readonly property color pondSidebarButtonHover: Qt.rgba(1, 1, 1, 0.08)
    readonly property color pondSidebarButtonRest: "transparent"
    readonly property color pondWorkspaceActive: Qt.rgba(1, 1, 1, 0.06)
    readonly property color pondWorkspaceCollapsedActive: Qt.rgba(1, 1, 1, 0.09)
    readonly property color pondWorkspaceActiveRing: Qt.rgba(1, 1, 1, 0.14)
    readonly property color pondWorkspaceHover: Qt.rgba(1, 1, 1, 0.09)
    readonly property color pondWorkspaceOutline: Qt.rgba(1, 1, 1, 0.12)
    readonly property color pondWorkspacePlaceholder: Qt.rgba(1, 1, 1, 0.28)

    colors {
        text: "#FFFFFF"
        textSecondary: Qt.alpha("#FFFFFF", 0.72)
        textTertiary: Qt.alpha("#FFFFFF", 0.48)
        textDisabled: Qt.alpha("#FFFFFF", 0.30)
        textOnAccent: "#1A2220"
        background: "#202020"
        backgroundSecondary: "#1C1C1C"
        card: Qt.rgba(34 / 255, 32 / 255, 31 / 255, 0.64)
        cardBorder: Qt.rgba(1, 1, 1, 0.09)
        border: Qt.rgba(1, 1, 1, 0.10)
        divider: Qt.rgba(1, 1, 1, 0.08)
        hover: Qt.rgba(1, 1, 1, 0.08)
        pressed: Qt.rgba(1, 1, 1, 0.14)
        selected: Qt.rgba(1, 1, 1, 0.10)
        control: Qt.rgba(1, 1, 1, 0.055)
        controlHover: Qt.rgba(1, 1, 1, 0.10)
        controlPressed: Qt.rgba(1, 1, 1, 0.04)
        controlBorder: Qt.rgba(1, 1, 1, 0.10)
        smoke: Qt.alpha("#141414", 0.75)
        accent: "#96B8B0"
        success: "#6CCB5F"
        warning: "#FCE100"
        critical: "#FF99A4"
    }

    bar {
        background: Qt.rgba(34 / 255, 32 / 255, 31 / 255, 0.64)
        border: Qt.rgba(1, 1, 1, 0.09)
        font.family: "Onest"
        font.pixelSize: 13
        iconFont.family: "Segoe Fluent Icons"
        iconFont.pixelSize: 16
    }

    popup {
        background: Qt.rgba(34 / 255, 32 / 255, 31 / 255, 0.74)
        border: Qt.rgba(1, 1, 1, 0.10)
        radius: 16
        gap: 10
        openDuration: 220
        closeDuration: 180
        font.family: "Onest"
        iconFont.family: "Segoe Fluent Icons"
    }

    menu {
        background: Qt.rgba(36 / 255, 34 / 255, 33 / 255, 0.88)
        border: Qt.rgba(1, 1, 1, 0.10)
        radius: 12
        font.family: "Onest"
        font.pixelSize: 13
        openDuration: 150
    }
}

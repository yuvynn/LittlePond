import QtQuick
import Yasb.Themes

// PondOS Wind (Light) theme for YASB 3.0 — Windows 11 Acrylic / Mica Light
Theme {
    id: theme

    readonly property string pondName: "wind-light"
    readonly property bool pondTranslucent: true
    readonly property string pondBodyFontFamily: "Onest"
    readonly property string pondTitleFontFamily: "ABC Gramercy Variable Unlicensed Trial"
    readonly property string pondMonoFontFamily: "Consolas"

    readonly property color pondText: "#1A1A1A"
    readonly property color pondAccent: "#426059"
    readonly property color pondPanelSurface: Qt.rgba(246 / 255, 242 / 255, 240 / 255, 0.80)
    readonly property color pondModalSurface: Qt.rgba(249 / 255, 246 / 255, 244 / 255, 0.86)
    readonly property color pondPanelBorder: Qt.rgba(0, 0, 0, 0.08)
    readonly property color pondModalBorder: pondPanelBorder

    readonly property var pondPanelStops: []
    readonly property var pondCalendarStops: []
    readonly property var pondModalStops: []
    readonly property var pondCardHoverStops: []

    readonly property color pondTodayFill: "#426059"
    readonly property color pondWeekFill: Qt.rgba(0, 0, 0, 0.04)
    readonly property color pondSliderFill: "#426059"
    readonly property color pondSliderBubble: "#FFFFFF"
    readonly property color pondDrawerSliderTrack: Qt.rgba(0, 0, 0, 0.10)
    readonly property real pondDrawerToggleAlpha: 0.12

    readonly property color pondDrawerFill: Qt.rgba(1, 1, 1, 0.62)
    readonly property color pondDrawerHover: Qt.rgba(1, 1, 1, 0.86)
    readonly property color pondDrawerRowHover: Qt.rgba(0, 0, 0, 0.045)
    readonly property color pondFieldFocus: Qt.rgba(1, 1, 1, 0.90)
    readonly property color pondSelectFill: Qt.rgba(1, 1, 1, 0.72)
    readonly property color pondCheckFill: Qt.rgba(0, 0, 0, 0.06)
    readonly property color pondCheckHover: Qt.rgba(0, 0, 0, 0.10)
    readonly property color pondCheckMark: "#426059"

    readonly property color pondCloseFill: "#F2EEEC"
    readonly property color pondCloseHover: "#426059"
    readonly property color pondCloseBorder: "#DCD7D4"
    readonly property color pondCloseHoverBorder: "#426059"
    readonly property color pondCloseGlyph: "#1A1A1A"
    readonly property color pondCloseHoverGlyph: "#FFFFFF"

    readonly property real pondOverlayOpacity: 0.65
    readonly property color pondMenuCard: Qt.rgba(250 / 255, 248 / 255, 247 / 255, 0.82)
    readonly property color pondMenuControl: Qt.rgba(1, 1, 1, 0.72)
    readonly property color pondMenuCardHover: Qt.rgba(1, 1, 1, 0.92)
    readonly property color pondMenuCardBorder: Qt.rgba(0, 0, 0, 0.08)
    readonly property color pondMenuCardHoverBorder: "#426059"
    readonly property color pondTrayHover: pondMenuControl
    readonly property color pondSessionControl: Qt.rgba(0, 0, 0, 0.06)

    readonly property color pondNotificationHover: Qt.rgba(0, 0, 0, 0.045)
    readonly property color pondNotificationText: "#1A1A1A"
    readonly property color pondNotificationTitle: "#141414"
    readonly property color pondNotificationCloseFill: "#426059"
    readonly property color pondNotificationCloseHover: "#334C46"
    readonly property color pondDismissGlyph: "#FFFFFF"
    readonly property color pondDismissHoverGlyph: "#FFFFFF"
    readonly property color pondInlineFill: Qt.rgba(0, 0, 0, 0.05)
    readonly property color pondInlineHoverFill: Qt.rgba(0, 0, 0, 0.08)

    readonly property color pondSidebarForeground: "#1A1A1A"
    readonly property color pondSidebarBackground: "#F3EFED"
    readonly property color pondSidebarBorder: Qt.rgba(0, 0, 0, 0.08)
    readonly property color pondSidebarCardFill: Qt.rgba(246 / 255, 242 / 255, 240 / 255, 0.68)
    readonly property color pondSidebarCardHoverFill: Qt.rgba(1, 1, 1, 0.82)
    readonly property color pondSidebarCardOutline: Qt.rgba(0, 0, 0, 0.08)
    readonly property color pondSidebarInnerOutline: Qt.rgba(0, 0, 0, 0.14)
    readonly property color pondClockChipBorder: Qt.rgba(0, 0, 0, 0.12)
    readonly property color pondSidebarDivider: Qt.rgba(0, 0, 0, 0.08)
    readonly property color pondSidebarSliderTrack: Qt.rgba(0, 0, 0, 0.14)
    readonly property color pondSidebarButtonSelected: Qt.rgba(0, 0, 0, 0.08)
    readonly property color pondSidebarButtonHover: Qt.rgba(0, 0, 0, 0.05)
    readonly property color pondSidebarButtonRest: "transparent"
    readonly property color pondWorkspaceActive: Qt.rgba(0, 0, 0, 0.05)
    readonly property color pondWorkspaceCollapsedActive: Qt.rgba(0, 0, 0, 0.08)
    readonly property color pondWorkspaceActiveRing: Qt.rgba(0, 0, 0, 0.14)
    readonly property color pondWorkspaceHover: Qt.rgba(0, 0, 0, 0.06)
    readonly property color pondWorkspaceOutline: Qt.rgba(0, 0, 0, 0.12)
    readonly property color pondWorkspacePlaceholder: Qt.rgba(0, 0, 0, 0.28)

    colors {
        text: "#1A1A1A"
        textSecondary: Qt.alpha("#1A1A1A", 0.72)
        textTertiary: Qt.alpha("#1A1A1A", 0.48)
        textDisabled: Qt.alpha("#1A1A1A", 0.32)
        textOnAccent: "#FFFFFF"
        background: "#F3EFED"
        backgroundSecondary: "#EAE5E2"
        card: Qt.rgba(246 / 255, 242 / 255, 240 / 255, 0.68)
        cardBorder: Qt.rgba(0, 0, 0, 0.08)
        border: Qt.rgba(0, 0, 0, 0.08)
        divider: Qt.rgba(0, 0, 0, 0.08)
        hover: Qt.rgba(0, 0, 0, 0.05)
        pressed: Qt.rgba(0, 0, 0, 0.09)
        selected: Qt.rgba(0, 0, 0, 0.07)
        control: Qt.rgba(1, 1, 1, 0.62)
        controlHover: Qt.rgba(1, 1, 1, 0.86)
        controlPressed: Qt.rgba(0, 0, 0, 0.04)
        controlBorder: Qt.rgba(0, 0, 0, 0.08)
        smoke: Qt.alpha("#E8E3E0", 0.75)
        accent: "#426059"
        success: "#0F7B0F"
        warning: "#9D5D00"
        critical: "#C42B1C"
    }

    bar {
        background: Qt.rgba(246 / 255, 242 / 255, 240 / 255, 0.68)
        border: Qt.rgba(0, 0, 0, 0.08)
        font.family: "Onest"
        font.pixelSize: 13
        iconFont.family: "Segoe Fluent Icons"
        iconFont.pixelSize: 16
    }

    popup {
        background: Qt.rgba(246 / 255, 242 / 255, 240 / 255, 0.80)
        border: Qt.rgba(0, 0, 0, 0.08)
        radius: 16
        gap: 10
        openDuration: 220
        closeDuration: 180
        font.family: "Onest"
        iconFont.family: "Segoe Fluent Icons"
    }

    menu {
        background: Qt.rgba(249 / 255, 246 / 255, 244 / 255, 0.90)
        border: Qt.rgba(0, 0, 0, 0.08)
        radius: 12
        font.family: "Onest"
        font.pixelSize: 13
        openDuration: 150
    }
}

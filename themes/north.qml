import QtQuick
import Yasb.Themes

// PondOS North theme for YASB 3.0 (matched to bflycomputer/pond-interface shell/themes/North.qml)
Theme {
    id: theme

    readonly property string pondName: "north"
    readonly property bool pondTranslucent: true
    readonly property string pondBodyFontFamily: "Segoe UI Variable"
    readonly property string pondTitleFontFamily: "IBM Plex Serif"
    readonly property string pondMonoFontFamily: "Consolas"

    readonly property color pondText: "#FFFFFF"
    readonly property color pondAccent: "#CBA6F7"
    readonly property color pondPanelSurface: Qt.alpha("#202020", 0.8)
    readonly property color pondModalSurface: Qt.alpha("#292929", 0.8)
    readonly property color pondPanelBorder: Qt.alpha("#99DAEE", 0.6)
    readonly property color pondModalBorder: Qt.alpha("#99DAEE", 0.25)

    readonly property var pondPanelStops: [
        { position: 0.0, color: Qt.alpha("#102025", 0.8) },
        { position: 1.0, color: Qt.alpha("#081015", 0.8) }
    ]
    readonly property var pondCalendarStops: [
        { position: 0.0, color: Qt.alpha("#102025", 0.7) },
        { position: 1.0, color: Qt.alpha("#081015", 0.7) }
    ]
    readonly property var pondModalStops: [
        { position: 0.0, color: Qt.alpha("#111B21", 0.8) },
        { position: 1.0, color: Qt.alpha("#3D565E", 0.8) }
    ]
    readonly property var pondCardHoverStops: [
        { position: 0.0, color: Qt.alpha("#538FA3", 0.5) },
        { position: 0.7, color: Qt.alpha("#4A575E", 0.5) },
        { position: 1.0, color: Qt.alpha("#56575E", 0.5) }
    ]

    readonly property color pondTodayFill: "#D1C9FF"
    readonly property color pondWeekFill: Qt.rgba(1, 1, 1, 0.06)
    readonly property color pondSliderFill: "#E7E7E7"
    readonly property color pondSliderBubble: "#D1D1D1"
    readonly property color pondDrawerSliderTrack: Qt.alpha("#F9EFFF", 0.1)
    readonly property real pondDrawerToggleAlpha: 0.12

    readonly property color pondDrawerFill: Qt.alpha("#E0F1FB", 0.15)
    readonly property color pondDrawerHover: Qt.alpha("#E0F1FB", 0.3)
    readonly property color pondDrawerRowHover: Qt.alpha("#E0F1FB", 0.1)
    readonly property color pondFieldFocus: pondDrawerFill
    readonly property color pondSelectFill: pondDrawerFill
    readonly property color pondCheckFill: Qt.rgba(0, 0, 0, 0.2)
    readonly property color pondCheckHover: Qt.rgba(0, 0, 0, 0.3)
    readonly property color pondCheckMark: "#D9D9D9"

    readonly property color pondCloseFill: "#182B31"
    readonly property color pondCloseHover: pondAccent
    readonly property color pondCloseBorder: Qt.alpha("#99DAEE", 0.6)
    readonly property color pondCloseHoverBorder: "#D8B9FD"
    readonly property color pondCloseGlyph: "#E0F1FB"
    readonly property color pondCloseHoverGlyph: "#38224D"

    readonly property real pondOverlayOpacity: 0.8
    readonly property color pondMenuCard: Qt.alpha("#56575E", 0.5)
    readonly property color pondMenuControl: Qt.alpha("#56575E", 0.5)
    readonly property color pondMenuCardHover: Qt.alpha("#707070", 0.5)
    readonly property color pondMenuCardBorder: Qt.rgba(1, 1, 1, 0.6)
    readonly property color pondMenuCardHoverBorder: pondMenuCardBorder
    readonly property color pondTrayHover: pondMenuControl
    readonly property color pondSessionControl: Qt.rgba(1, 1, 1, 0.15)

    readonly property color pondNotificationHover: pondDrawerFill
    readonly property color pondNotificationText: "#F8F9F9"
    readonly property color pondNotificationTitle: pondText
    readonly property color pondNotificationCloseFill: "#B4C7E8"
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
        text: "#FFFFFF"
        textSecondary: Qt.alpha("#FFFFFF", 0.74)
        textTertiary: Qt.alpha("#FFFFFF", 0.50)
        textDisabled: Qt.alpha("#FFFFFF", 0.34)
        textOnAccent: "#4F3D64"
        background: "#102025"
        backgroundSecondary: "#131313"
        card: Qt.rgba(0, 0, 0, 0.12)
        cardBorder: Qt.alpha("#F9EFFF", 0.1)
        border: Qt.alpha("#99DAEE", 0.6)
        divider: Qt.alpha("#F9EFFF", 0.1)
        hover: Qt.alpha("#E0F1FB", 0.1)
        pressed: Qt.alpha("#E0F1FB", 0.15)
        selected: Qt.alpha("#E0F1FB", 0.15)
        control: Qt.alpha("#E0F1FB", 0.15)
        controlHover: Qt.alpha("#E0F1FB", 0.3)
        controlPressed: Qt.alpha("#E0F1FB", 0.08)
        controlBorder: Qt.alpha("#99DAEE", 0.25)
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
        background: Qt.alpha("#102025", 0.8)
        border: Qt.alpha("#99DAEE", 0.6)
        radius: 16
        gap: 10
        openDuration: 220
        closeDuration: 180
        font.family: "Segoe UI Variable"
        iconFont.family: "Segoe Fluent Icons"
    }

    menu {
        background: "#0F171A"
        border: "#29383E"
        radius: 12
        font.family: "Segoe UI Variable"
        font.pixelSize: 13
        openDuration: 150
    }
}

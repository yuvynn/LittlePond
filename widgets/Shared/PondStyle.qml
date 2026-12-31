import QtQuick
import Yasb.Themes
import "WinAccent"

// ============================================================================
// PondStyle — Single Source of Truth for LittlePond (YASB 3.0 / Qt Quick)
// Sections:
//   1. Theme Resolution & Typography Families
//   2. Standardized Typography Scale
//   3. Standardized Spacing, Padding & Layout Scale
//   4. Standardized Corner Radius Scale
//   5. Standardized Control Dimensions
//   6. Motion & Animation Scale
//   7. Semantic Color Tokens & Elevation Shadows
//   8. Theme Palettes & Math Helpers
// ============================================================================
QtObject {
    id: style

    required property Theme theme
    property string overrideName: ""

    readonly property var raw: theme
    readonly property string pondName: overrideName.length > 0 ? overrideName : (raw && raw.pondName ? raw.pondName : "daylight")
    readonly property bool isLight: pondName === "wind-light"
    readonly property bool isWind: pondName === "wind" || pondName === "wind-dark" || pondName === "wind-light"
    readonly property color windAccent: isLight ? WinAccentState.accentLight : WinAccentState.accentDark
    readonly property var pal: paletteFor(pondName)

    // ------------------------------------------------------------------------
    // 1. Theme Mode & Typography Families
    // ------------------------------------------------------------------------
    readonly property bool translucent: pal.translucent
    readonly property string bodyFontFamily: raw && raw.pondBodyFontFamily ? raw.pondBodyFontFamily : (theme && theme.popup ? theme.popup.font.family : "Onest")
    readonly property string titleFontFamily: raw && raw.pondTitleFontFamily ? raw.pondTitleFontFamily : "ABC Gramercy Variable Unlicensed Trial"
    readonly property string monoFontFamily: raw && raw.pondMonoFontFamily ? raw.pondMonoFontFamily : "Consolas"

    // ------------------------------------------------------------------------
    // 2. Standardized Typography Scale (font.pixelSize)
    // ------------------------------------------------------------------------
    readonly property int fontMicro: 10
    readonly property int fontSmall: 11
    readonly property int fontCaption: 12
    readonly property int fontBody: 13
    readonly property int fontSubhead: 14
    readonly property int fontButton: 15
    readonly property int fontSectionTitle: 20
    readonly property int fontModalTitle: 32
    readonly property real modalTitleLetterSpacing: -0.64

    // ------------------------------------------------------------------------
    // 3. Standardized Spacing, Padding & Layout Scale
    // ------------------------------------------------------------------------
    readonly property int spaceXs: 4
    readonly property int spaceSm: 8
    readonly property int spaceMd: 12
    readonly property int spaceLg: 16
    readonly property int spaceXl: 20
    readonly property int cardPadding: 12
    readonly property int cardGap: 6
    readonly property int popupGap: 10
    readonly property int panelPadding: 20
    readonly property int stackInset: 8
    readonly property int modalPadding: 20
    readonly property int modalContentPadding: 30
    readonly property int modalRowPadding: 16

    // ------------------------------------------------------------------------
    // 4. Standardized Corner Radius Scale
    // ------------------------------------------------------------------------
    readonly property int radiusXs: 4
    readonly property int radiusSm: 6
    readonly property int radiusMd: 8
    readonly property int radiusLg: 10
    readonly property int cardExpandedRadius: 12
    readonly property int cardRadius: 16
    readonly property int panelRadius: 16
    readonly property int stackRowRadius: concentricRadius(panelRadius, stackInset)
    readonly property int modalRadius: 32
    readonly property int rowRadius: concentricRadius(modalRadius, modalPadding)
    readonly property int radiusPill: 24

    // ------------------------------------------------------------------------
    // 5. Standardized Control Dimensions
    // ------------------------------------------------------------------------
    readonly property int cardExpandedWidth: 156
    readonly property int cardCollapsedWidth: 48
    readonly property int panelWidth: 316
    readonly property int modalWidth: 580
    readonly property int rowWidth: 300
    readonly property int rowHeight: 44
    readonly property int compactRowHeight: 40
    readonly property int audioRowHeight: compactRowHeight
    readonly property int modalRowHeight: 52
    readonly property int modalCompactRowHeight: 48
    readonly property int fieldWidth: 276
    readonly property int fieldHeight: 44
    readonly property int buttonPrimaryHeight: 48
    readonly property int buttonSecondaryHeight: 40
    readonly property int buttonCompactHeight: 36
    readonly property int iconButtonSize: 32
    readonly property int iconButtonCompactSize: 24
    readonly property int segmentedHeight: 34

    // ------------------------------------------------------------------------
    // 6. Motion & Animation Scale
    // ------------------------------------------------------------------------
    readonly property int openDuration: 220
    readonly property int closeDuration: 180
    readonly property int pageDuration: 350
    readonly property int controlDuration: 120
    readonly property int expandDuration: 160
    readonly property int progressDuration: 250
    readonly property real popupClosedScale: 0.90

    // ------------------------------------------------------------------------
    // 7. Semantic Color Tokens & Elevation Shadows
    // ------------------------------------------------------------------------
    readonly property color text: pal.text
    readonly property color accent: isWind ? windAccent : pal.accent
    readonly property color accentHover: Qt.lighter(accent, 1.06)
    readonly property color accentText: isWind ? WinAccentState.contrastOn(accent) : (isLight ? "#FFFFFF" : "#4F3D64")

    readonly property color surface: pal.surface
    readonly property color backSurface: pal.backSurface
    readonly property color border: pal.border
    readonly property color panelSurface: pal.panelSurface
    readonly property color modalSurface: pal.modalSurface
    readonly property color panelBorder: pal.panelBorder
    readonly property color modalBorder: pal.modalBorder
    readonly property color menuSurface: pal.menuSurface
    readonly property color menuBorder: pal.menuBorder
    readonly property color menuRowHover: pal.menuRowHover
    readonly property color errorText: pal.errorText
    readonly property color outline: isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.10)
    readonly property color subtleBorder: isLight ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.15)
    readonly property color subtleSurface: isLight ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.08)
    readonly property color subtleHover: isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.12)
    readonly property color subtleHoverStrong: isLight ? Qt.rgba(0, 0, 0, 0.11) : Qt.rgba(1, 1, 1, 0.15)
    readonly property color scrollShadeColor: isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(0, 0, 0, 0.20)

    readonly property var panelStops: pal.panelStops
    readonly property var calendarStops: pal.calendarStops
    readonly property var modalStops: pal.modalStops
    readonly property var cardHoverStops: pal.cardHoverStops

    readonly property color todayFill: isWind ? accent : pal.todayFill
    readonly property color weekFill: isLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.06)

    readonly property color drawerFill: pal.drawerFill
    readonly property color drawerHover: pal.drawerHover
    readonly property color drawerRowHover: pal.drawerRowHover
    readonly property color drawerSliderTrack: pal.drawerSliderTrack
    readonly property real drawerToggleAlpha: pal.drawerToggleAlpha
    readonly property color selectFill: pal.selectFill
    readonly property color controlHover: pal.controlHover
    readonly property color fieldFocus: pal.fieldFocus
    readonly property color checkFill: pal.checkFill
    readonly property color checkHover: pal.checkHover
    readonly property color checkMark: isWind ? accent : pal.checkMark

    readonly property color closeFill: pal.closeFill
    readonly property color closeHover: isWind ? accent : pal.closeHover
    readonly property color closeBorder: pal.closeBorder
    readonly property color closeHoverBorder: isWind ? accent : pal.closeHoverBorder
    readonly property color closeGlyph: pal.closeGlyph
    readonly property color closeHoverGlyph: isWind ? accentText : pal.closeHoverGlyph

    readonly property real overlayOpacity: pal.overlayOpacity
    readonly property color menuCard: pal.menuCard
    readonly property color menuControl: pal.menuControl
    readonly property color menuCardHover: pal.menuCardHover
    readonly property color menuCardBorder: pal.menuCardBorder
    readonly property color menuCardHoverBorder: isWind ? accent : pal.menuCardHoverBorder
    readonly property color trayHover: pal.trayHover
    readonly property color sessionControl: pal.sessionControl

    readonly property color notificationHover: pal.notificationHover
    readonly property color notificationText: pal.notificationText
    readonly property color notificationTitle: pal.notificationTitle
    readonly property color notificationCloseFill: isWind ? accent : pal.notificationCloseFill
    readonly property color notificationCloseHover: isWind ? Qt.lighter(accent, 1.08) : pal.notificationCloseHover
    readonly property color dismissGlyph: isWind ? accentText : pal.dismissGlyph
    readonly property color dismissHoverGlyph: isWind ? accentText : pal.dismissHoverGlyph
    readonly property color notificationDivider: isLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.1)
    readonly property color inlineFill: pal.inlineFill
    readonly property color inlineHoverFill: pal.inlineHoverFill

    readonly property color sidebarForeground: pal.sidebarForeground
    readonly property color sidebarMuted: Qt.alpha(sidebarForeground, isLight ? 0.55 : 0.60)
    readonly property color sidebarBackground: pal.sidebarBackground
    readonly property color sidebarBorder: pal.sidebarBorder
    readonly property color sidebarCardFill: pal.sidebarCardFill
    readonly property color sidebarCardHoverFill: pal.sidebarCardHoverFill
    readonly property color sidebarCardOutline: pal.sidebarCardOutline
    readonly property color sidebarInnerOutline: pal.sidebarInnerOutline
    readonly property color clockChipBorder: pal.clockChipBorder
    readonly property color sidebarDivider: pal.sidebarDivider
    readonly property color sidebarSliderTrack: pal.sidebarSliderTrack
    readonly property color sidebarButtonSelected: pal.sidebarButtonSelected
    readonly property color sidebarButtonHover: pal.sidebarButtonHover
    readonly property color sidebarButtonRest: pal.sidebarButtonRest

    readonly property color workspaceActive: pal.workspaceActive
    readonly property color workspaceCollapsedActive: pal.workspaceCollapsedActive
    readonly property color workspaceActiveRing: pal.workspaceActiveRing
    readonly property color workspaceHover: pal.workspaceHover
    readonly property color workspaceOutline: pal.workspaceOutline
    readonly property color workspacePlaceholder: pal.workspacePlaceholder

    readonly property color sliderTrack: isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.07)
    readonly property color sliderFill: (isWind && isLight) ? accent : pal.sliderFill
    readonly property color sliderBubble: pal.sliderBubble
    readonly property color enabledSurface: "#0C3723"
    readonly property color enabledMark: "#B0FF4F"
    readonly property color chargeGreen: "#CBE25B"
    readonly property color balancedAccent: "#D1C9FF"
    readonly property color lowAmber: "#FFE51D"
    readonly property color dangerRed: "#EF5350"
    readonly property color recRed: "#FA6D80"

    readonly property var frontShadows: [
        { x: 0, y: -21, blur: 33.5, alpha: 0.06 },
        { x: 0, y: 23, blur: 27.5, alpha: 0.08 },
        { x: 0, y: -6, blur: 24.5, alpha: 0.12 },
        { x: 0, y: -2, blur: 23, alpha: 0.16 },
        { x: 0, y: 6, blur: 10, alpha: 0.19 }
    ]
    readonly property var backShadows: [
        { x: 0, y: -21, blur: 67, alpha: 0.06 },
        { x: 0, y: 23, blur: 55, alpha: 0.08 },
        { x: 0, y: -6, blur: 49, alpha: 0.12 },
        { x: 0, y: -2, blur: 46, alpha: 0.16 },
        { x: 0, y: 6, blur: 20, alpha: 0.19 }
    ]
    readonly property var controlShadows: [
        { x: 0, y: 97, blur: 33.5, alpha: 0.04 },
        { x: 0, y: 47, blur: 27.5, alpha: 0.06 },
        { x: 0, y: 12, blur: 24.5, alpha: 0.10 },
        { x: 0, y: 11, blur: 23, alpha: 0.13 },
        { x: 0, y: 9, blur: 10, alpha: 0.15 }
    ]

    // ------------------------------------------------------------------------
    // 8. Theme Palettes & Math Helpers
    // ------------------------------------------------------------------------
    function concentricRadius(outerRadius: real, padding: real): real {
        return Math.max(0, outerRadius - padding)
    }

    function paletteFor(name: string): var {
        if (name === "north") {
            return {
                translucent: true,
                text: "#FFFFFF",
                accent: "#CBA6F7",
                errorText: "#CBA6F7",
                surface: "#102025",
                backSurface: "#131313",
                border: "#3D3D3D",
                panelSurface: "#102025",
                modalSurface: "#111B21",
                panelBorder: Qt.alpha("#99DAEE", 0.6),
                modalBorder: Qt.alpha("#99DAEE", 0.25),
                menuSurface: "#0F171A",
                menuBorder: "#29383E",
                menuRowHover: Qt.alpha("#E0F1FB", 0.15),
                panelStops: [
                    { position: 0.0, color: Qt.alpha("#102025", 0.8) },
                    { position: 1.0, color: Qt.alpha("#081015", 0.8) }
                ],
                calendarStops: [
                    { position: 0.0, color: Qt.alpha("#102025", 0.7) },
                    { position: 1.0, color: Qt.alpha("#081015", 0.7) }
                ],
                modalStops: [
                    { position: 0.0, color: Qt.alpha("#111B21", 0.8) },
                    { position: 1.0, color: Qt.alpha("#3D565E", 0.8) }
                ],
                cardHoverStops: [
                    { position: 0.0, color: Qt.alpha("#538FA3", 0.5) },
                    { position: 0.7, color: Qt.alpha("#4A575E", 0.5) },
                    { position: 1.0, color: Qt.alpha("#56575E", 0.5) }
                ],
                todayFill: "#D1C9FF",
                sliderFill: "#E7E7E7",
                sliderBubble: "#D1D1D1",
                drawerSliderTrack: Qt.alpha("#F9EFFF", 0.1),
                drawerToggleAlpha: 0.12,
                drawerFill: Qt.alpha("#E0F1FB", 0.15),
                drawerHover: Qt.alpha("#E0F1FB", 0.3),
                drawerRowHover: Qt.alpha("#E0F1FB", 0.1),
                fieldFocus: Qt.alpha("#E0F1FB", 0.15),
                selectFill: Qt.alpha("#E0F1FB", 0.15),
                controlHover: Qt.alpha("#E0F1FB", 0.3),
                checkFill: Qt.rgba(0, 0, 0, 0.2),
                checkHover: Qt.rgba(0, 0, 0, 0.3),
                checkMark: "#D9D9D9",
                closeFill: "#182B31",
                closeHover: "#CBA6F7",
                closeBorder: Qt.alpha("#99DAEE", 0.6),
                closeHoverBorder: "#D8B9FD",
                closeGlyph: "#E0F1FB",
                closeHoverGlyph: "#38224D",
                overlayOpacity: 0.8,
                menuCard: Qt.alpha("#56575E", 0.5),
                menuControl: Qt.alpha("#56575E", 0.5),
                menuCardHover: Qt.alpha("#707070", 0.5),
                menuCardBorder: Qt.rgba(1, 1, 1, 0.6),
                menuCardHoverBorder: Qt.rgba(1, 1, 1, 0.6),
                trayHover: Qt.alpha("#56575E", 0.5),
                sessionControl: Qt.rgba(1, 1, 1, 0.15),
                notificationHover: Qt.alpha("#E0F1FB", 0.15),
                notificationText: "#F8F9F9",
                notificationTitle: "#FFFFFF",
                notificationCloseFill: "#B4C7E8",
                notificationCloseHover: "#CBA6F7",
                dismissGlyph: "#22254D",
                dismissHoverGlyph: "#22254D",
                inlineFill: Qt.alpha("#F9EFFF", 0.1),
                inlineHoverFill: Qt.tint(Qt.alpha("#F9EFFF", 0.1), Qt.rgba(1, 1, 1, 0.04)),
                sidebarForeground: "#F8F9F9",
                sidebarBackground: "#1D1D1D",
                sidebarBorder: "#303030",
                sidebarCardFill: Qt.rgba(0, 0, 0, 0.12),
                sidebarCardHoverFill: Qt.tint(Qt.rgba(0, 0, 0, 0.12), Qt.rgba(1, 1, 1, 0.04)),
                sidebarCardOutline: Qt.alpha("#F9EFFF", 0.1),
                sidebarInnerOutline: Qt.rgba(1, 1, 1, 0.20),
                clockChipBorder: Qt.rgba(1, 1, 1, 0.20),
                sidebarDivider: Qt.alpha("#F9EFFF", 0.1),
                sidebarSliderTrack: Qt.rgba(1, 1, 1, 0.20),
                sidebarButtonSelected: Qt.alpha("#F9EFFF", 0.1),
                sidebarButtonHover: Qt.alpha("#F9EFFF", 0.1),
                sidebarButtonRest: Qt.alpha("#F9EFFF", 0.0),
                workspaceActive: Qt.rgba(1, 1, 1, 0.04),
                workspaceCollapsedActive: Qt.rgba(1, 1, 1, 0.08),
                workspaceActiveRing: Qt.alpha("#F9EFFF", 0.1),
                workspaceHover: Qt.rgba(1, 1, 1, 0.10),
                workspaceOutline: Qt.alpha("#F9EFFF", 0.1),
                workspacePlaceholder: Qt.rgba(1, 1, 1, 0.30)
            }
        }
        if (name === "hazel") {
            var hazelStops = [
                { position: 0.0, color: Qt.alpha("#1C1A0C", 0.9) },
                { position: 0.75, color: Qt.alpha("#2C271B", 0.9) },
                { position: 1.0, color: Qt.alpha("#403522", 0.9) }
            ]
            return {
                translucent: true,
                text: "#FFF7E9",
                accent: "#CBA6F7",
                errorText: "#CBA6F7",
                surface: "#1C1A0C",
                backSurface: "#131313",
                border: "#3D3D3D",
                panelSurface: "#1C1A0C",
                modalSurface: "#1C1A0C",
                panelBorder: Qt.alpha("#FFEFB7", 0.4),
                modalBorder: Qt.alpha("#FFEFB7", 0.25),
                menuSurface: "#221B15",
                menuBorder: "#45372B",
                menuRowHover: Qt.alpha("#FFF0C5", 0.08),
                panelStops: hazelStops,
                calendarStops: hazelStops,
                modalStops: hazelStops,
                cardHoverStops: [],
                todayFill: "#D1C9FF",
                sliderFill: "#FFF7E9",
                sliderBubble: "#D1D1D1",
                drawerSliderTrack: Qt.alpha("#F9EFFF", 0.1),
                drawerToggleAlpha: 0.12,
                drawerFill: Qt.alpha("#FFF0C5", 0.08),
                drawerHover: Qt.alpha("#FFF0C5", 0.3),
                drawerRowHover: Qt.alpha("#FFF0C5", 0.08),
                fieldFocus: Qt.alpha("#FFF0C5", 0.08),
                selectFill: Qt.alpha("#FFF0C5", 0.15),
                controlHover: Qt.alpha("#FFF0C5", 0.3),
                checkFill: Qt.rgba(0, 0, 0, 0.2),
                checkHover: Qt.rgba(0, 0, 0, 0.3),
                checkMark: "#D9D9D9",
                closeFill: "#3D3322",
                closeHover: "#CBA6F7",
                closeBorder: Qt.alpha("#FFEFB7", 0.25),
                closeHoverBorder: "#D8B9FD",
                closeGlyph: "#FFF3E0",
                closeHoverGlyph: "#38224D",
                overlayOpacity: 0.8,
                menuCard: Qt.alpha("#615F4F", 0.5),
                menuControl: Qt.alpha("#615F4F", 0.5),
                menuCardHover: Qt.alpha("#806B46", 0.9),
                menuCardBorder: Qt.rgba(1, 1, 1, 0.4),
                menuCardHoverBorder: Qt.alpha("#FFEFB7", 0.4),
                trayHover: Qt.alpha("#615F4F", 0.5),
                sessionControl: Qt.rgba(1, 1, 1, 0.15),
                notificationHover: Qt.alpha("#FFF0C5", 0.08),
                notificationText: "#F8F9F9",
                notificationTitle: "#FFF7E9",
                notificationCloseFill: "#FFF0C5",
                notificationCloseHover: "#CBA6F7",
                dismissGlyph: "#22254D",
                dismissHoverGlyph: "#22254D",
                inlineFill: Qt.alpha("#F9EFFF", 0.1),
                inlineHoverFill: Qt.tint(Qt.alpha("#F9EFFF", 0.1), Qt.rgba(1, 1, 1, 0.04)),
                sidebarForeground: "#F8F9F9",
                sidebarBackground: "#1D1D1D",
                sidebarBorder: "#303030",
                sidebarCardFill: Qt.rgba(0, 0, 0, 0.12),
                sidebarCardHoverFill: Qt.tint(Qt.rgba(0, 0, 0, 0.12), Qt.rgba(1, 1, 1, 0.04)),
                sidebarCardOutline: Qt.alpha("#F9EFFF", 0.1),
                sidebarInnerOutline: Qt.rgba(1, 1, 1, 0.20),
                clockChipBorder: Qt.rgba(1, 1, 1, 0.20),
                sidebarDivider: Qt.alpha("#F9EFFF", 0.1),
                sidebarSliderTrack: Qt.rgba(1, 1, 1, 0.20),
                sidebarButtonSelected: Qt.alpha("#F9EFFF", 0.1),
                sidebarButtonHover: Qt.alpha("#F9EFFF", 0.1),
                sidebarButtonRest: Qt.alpha("#F9EFFF", 0.0),
                workspaceActive: Qt.rgba(1, 1, 1, 0.04),
                workspaceCollapsedActive: Qt.rgba(1, 1, 1, 0.08),
                workspaceActiveRing: Qt.alpha("#F9EFFF", 0.1),
                workspaceHover: Qt.rgba(1, 1, 1, 0.10),
                workspaceOutline: Qt.alpha("#F9EFFF", 0.1),
                workspacePlaceholder: Qt.rgba(1, 1, 1, 0.30)
            }
        }
        if (name === "wisteria") {
            var wisteriaStops = [
                { position: 0.0, color: Qt.alpha("#1B1B33", 0.9) },
                { position: 0.77, color: Qt.alpha("#5B5382", 0.9) },
                { position: 0.93, color: Qt.alpha("#846D95", 0.9) },
                { position: 0.97, color: Qt.alpha("#987A9F", 0.9) },
                { position: 1.0, color: Qt.alpha("#AD87A8", 0.9) }
            ]
            return {
                translucent: true,
                text: "#FFFFFF",
                accent: "#CBA6F7",
                errorText: "#CBA6F7",
                surface: "#1B1B33",
                backSurface: "#131313",
                border: "#3D3D3D",
                panelSurface: "#1B1B33",
                modalSurface: "#1D1C37",
                panelBorder: "#453A55",
                modalBorder: "#453A55",
                menuSurface: "#271D31",
                menuBorder: "#45372B",
                menuRowHover: Qt.alpha("#F0D7FF", 0.15),
                panelStops: wisteriaStops,
                calendarStops: wisteriaStops,
                modalStops: [
                    { position: 0.0, color: Qt.alpha("#1D1C37", 0.8) },
                    { position: 0.75, color: Qt.alpha("#4B4373", 0.8) },
                    { position: 1.0, color: Qt.alpha("#A3799E", 0.8) }
                ],
                cardHoverStops: [
                    { position: 0.0, color: Qt.alpha("#515F70", 0.8) },
                    { position: 0.76, color: Qt.alpha("#7D7BA8", 0.8) },
                    { position: 1.0, color: Qt.alpha("#A28EA4", 0.8) }
                ],
                todayFill: "#D1C9FF",
                sliderFill: "#E7E7E7",
                sliderBubble: "#D1D1D1",
                drawerSliderTrack: Qt.alpha("#F9EFFF", 0.1),
                drawerToggleAlpha: 0.12,
                drawerFill: Qt.alpha("#F0D7FF", 0.15),
                drawerHover: Qt.alpha("#F0D7FF", 0.3),
                drawerRowHover: Qt.alpha("#F0D7FF", 0.1),
                fieldFocus: Qt.alpha("#F0D7FF", 0.15),
                selectFill: Qt.alpha("#F0D7FF", 0.15),
                controlHover: Qt.alpha("#F0D7FF", 0.3),
                checkFill: Qt.rgba(0, 0, 0, 0.2),
                checkHover: Qt.rgba(0, 0, 0, 0.3),
                checkMark: "#D9D9D9",
                closeFill: "#302D4B",
                closeHover: "#CBA6F7",
                closeBorder: "#453A55",
                closeHoverBorder: "#D8B9FD",
                closeGlyph: "#FFFFFF",
                closeHoverGlyph: "#38224D",
                overlayOpacity: 0.8,
                menuCard: Qt.alpha("#56575E", 0.5),
                menuControl: Qt.alpha("#56575E", 0.5),
                menuCardHover: Qt.alpha("#707070", 0.5),
                menuCardBorder: Qt.rgba(1, 1, 1, 0.6),
                menuCardHoverBorder: "#D8B9FD",
                trayHover: Qt.alpha("#56575E", 0.5),
                sessionControl: Qt.rgba(1, 1, 1, 0.15),
                notificationHover: Qt.alpha("#F0D7FF", 0.15),
                notificationText: "#F8F9F9",
                notificationTitle: "#FFFFFF",
                notificationCloseFill: "#D1C9FF",
                notificationCloseHover: "#CBA6F7",
                dismissGlyph: "#38224D",
                dismissHoverGlyph: "#22254D",
                inlineFill: Qt.alpha("#F9EFFF", 0.1),
                inlineHoverFill: Qt.tint(Qt.alpha("#F9EFFF", 0.1), Qt.rgba(1, 1, 1, 0.04)),
                sidebarForeground: "#F8F9F9",
                sidebarBackground: "#1D1D1D",
                sidebarBorder: "#303030",
                sidebarCardFill: Qt.rgba(0, 0, 0, 0.12),
                sidebarCardHoverFill: Qt.tint(Qt.rgba(0, 0, 0, 0.12), Qt.rgba(1, 1, 1, 0.04)),
                sidebarCardOutline: Qt.alpha("#F9EFFF", 0.1),
                sidebarInnerOutline: Qt.rgba(1, 1, 1, 0.20),
                clockChipBorder: Qt.rgba(1, 1, 1, 0.20),
                sidebarDivider: Qt.alpha("#F9EFFF", 0.1),
                sidebarSliderTrack: Qt.rgba(1, 1, 1, 0.20),
                sidebarButtonSelected: Qt.alpha("#F9EFFF", 0.1),
                sidebarButtonHover: Qt.alpha("#F9EFFF", 0.1),
                sidebarButtonRest: Qt.alpha("#F9EFFF", 0.0),
                workspaceActive: Qt.rgba(1, 1, 1, 0.04),
                workspaceCollapsedActive: Qt.rgba(1, 1, 1, 0.08),
                workspaceActiveRing: Qt.alpha("#F9EFFF", 0.1),
                workspaceHover: Qt.rgba(1, 1, 1, 0.10),
                workspaceOutline: Qt.alpha("#F9EFFF", 0.1),
                workspacePlaceholder: Qt.rgba(1, 1, 1, 0.30)
            }
        }
        if (name === "unthemed") {
            return {
                translucent: false,
                text: "#FFFFFF",
                accent: "#CBA6F7",
                errorText: "#CBA6F7",
                surface: "#1D1D1D",
                backSurface: "#131313",
                border: "#3D3D3D",
                panelSurface: "#1D1D1D",
                modalSurface: "#1D1D1D",
                panelBorder: Qt.alpha("#3D3D3D", 0.8),
                modalBorder: Qt.alpha("#3D3D3D", 0.8),
                menuSurface: "#1D1D1D",
                menuBorder: "#3D3D3D",
                menuRowHover: Qt.rgba(1, 1, 1, 0.06),
                panelStops: [],
                calendarStops: [],
                modalStops: [],
                cardHoverStops: [],
                todayFill: "#D1C9FF",
                sliderFill: "#E7E7E7",
                sliderBubble: "#D1D1D1",
                drawerSliderTrack: Qt.rgba(1, 1, 1, 0.07),
                drawerToggleAlpha: 0.06,
                drawerFill: Qt.rgba(1, 1, 1, 0.05),
                drawerHover: Qt.rgba(1, 1, 1, 0.10),
                drawerRowHover: Qt.rgba(1, 1, 1, 0.06),
                fieldFocus: Qt.rgba(1, 1, 1, 0.10),
                selectFill: Qt.rgba(1, 1, 1, 0.10),
                controlHover: Qt.rgba(1, 1, 1, 0.10),
                checkFill: "#262626",
                checkHover: "#303030",
                checkMark: "#CBA6F7",
                closeFill: "#262626",
                closeHover: "#303030",
                closeBorder: Qt.alpha("#3D3D3D", 0.5),
                closeHoverBorder: Qt.alpha("#3D3D3D", 0.5),
                closeGlyph: "#FFFFFF",
                closeHoverGlyph: "#38224D",
                overlayOpacity: 0.7,
                menuCard: "#1D1D1D",
                menuControl: "#1D1D1D",
                menuCardHover: Qt.tint("#1D1D1D", Qt.rgba(1, 1, 1, 0.06)),
                menuCardBorder: "transparent",
                menuCardHoverBorder: "transparent",
                trayHover: Qt.rgba(1, 1, 1, 0.06),
                sessionControl: Qt.rgba(1, 1, 1, 0.07),
                notificationHover: Qt.rgba(1, 1, 1, 0.06),
                notificationText: "#F8F9F9",
                notificationTitle: "#F8F9F9",
                notificationCloseFill: "#303030",
                notificationCloseHover: "#3D3D3D",
                dismissGlyph: "#38224D",
                dismissHoverGlyph: "#000000",
                inlineFill: "#242424",
                inlineHoverFill: "#313131",
                sidebarForeground: "#F8F9F9",
                sidebarBackground: "#1D1D1D",
                sidebarBorder: "#303030",
                sidebarCardFill: Qt.rgba(0, 0, 0, 0.10),
                sidebarCardHoverFill: Qt.tint(Qt.rgba(0, 0, 0, 0.10), Qt.rgba(1, 1, 1, 0.04)),
                sidebarCardOutline: Qt.rgba(1, 1, 1, 0.10),
                sidebarInnerOutline: "#303030",
                clockChipBorder: Qt.rgba(1, 1, 1, 0.10),
                sidebarDivider: "#383838",
                sidebarSliderTrack: Qt.rgba(1, 1, 1, 0.07),
                sidebarButtonSelected: "#303030",
                sidebarButtonHover: "#262626",
                sidebarButtonRest: Qt.rgba(38 / 255, 38 / 255, 38 / 255, 0),
                workspaceActive: "#262626",
                workspaceCollapsedActive: "#262626",
                workspaceActiveRing: "#303030",
                workspaceHover: "#303030",
                workspaceOutline: "#303030",
                workspacePlaceholder: "#303030"
            }
        }
        if (name === "wind" || name === "wind-dark") {
            return {
                translucent: true,
                text: "#FFFFFF",
                accent: "#96B8B0",
                errorText: "#FF99A4",
                surface: "#202020",
                backSurface: "#1C1C1C",
                border: Qt.rgba(1, 1, 1, 0.10),
                panelSurface: Qt.rgba(34 / 255, 32 / 255, 31 / 255, 0.74),
                modalSurface: Qt.rgba(38 / 255, 36 / 255, 35 / 255, 0.80),
                panelBorder: Qt.rgba(1, 1, 1, 0.10),
                modalBorder: Qt.rgba(1, 1, 1, 0.10),
                menuSurface: Qt.rgba(36 / 255, 34 / 255, 33 / 255, 0.88),
                menuBorder: Qt.rgba(1, 1, 1, 0.10),
                menuRowHover: Qt.rgba(1, 1, 1, 0.07),
                panelStops: [],
                calendarStops: [],
                modalStops: [],
                cardHoverStops: [],
                todayFill: "#96B8B0",
                sliderFill: "#E7E7E7",
                sliderBubble: "#D1D1D1",
                drawerSliderTrack: Qt.rgba(1, 1, 1, 0.10),
                drawerToggleAlpha: 0.10,
                drawerFill: Qt.rgba(1, 1, 1, 0.055),
                drawerHover: Qt.rgba(1, 1, 1, 0.10),
                drawerRowHover: Qt.rgba(1, 1, 1, 0.07),
                fieldFocus: Qt.rgba(1, 1, 1, 0.09),
                selectFill: Qt.rgba(1, 1, 1, 0.08),
                controlHover: Qt.rgba(1, 1, 1, 0.10),
                checkFill: Qt.rgba(0, 0, 0, 0.22),
                checkHover: Qt.rgba(0, 0, 0, 0.34),
                checkMark: "#96B8B0",
                closeFill: "#2C2B2A",
                closeHover: "#96B8B0",
                closeBorder: "#3F3D3B",
                closeHoverBorder: "#96B8B0",
                closeGlyph: "#FFFFFF",
                closeHoverGlyph: "#1A2220",
                overlayOpacity: 0.78,
                menuCard: Qt.rgba(44 / 255, 42 / 255, 40 / 255, 0.65),
                menuControl: Qt.rgba(58 / 255, 56 / 255, 54 / 255, 0.60),
                menuCardHover: Qt.rgba(72 / 255, 70 / 255, 68 / 255, 0.68),
                menuCardBorder: Qt.rgba(1, 1, 1, 0.10),
                menuCardHoverBorder: "#96B8B0",
                trayHover: Qt.rgba(58 / 255, 56 / 255, 54 / 255, 0.60),
                sessionControl: Qt.rgba(1, 1, 1, 0.12),
                notificationHover: Qt.rgba(1, 1, 1, 0.06),
                notificationText: "#F5F5F5",
                notificationTitle: "#FFFFFF",
                notificationCloseFill: "#96B8B0",
                notificationCloseHover: "#ACC9C2",
                dismissGlyph: "#1A2220",
                dismissHoverGlyph: "#0F1413",
                inlineFill: Qt.rgba(1, 1, 1, 0.07),
                inlineHoverFill: Qt.rgba(1, 1, 1, 0.11),
                sidebarForeground: "#FFFFFF",
                sidebarBackground: "#202020",
                sidebarBorder: Qt.rgba(1, 1, 1, 0.08),
                sidebarCardFill: Qt.rgba(34 / 255, 32 / 255, 31 / 255, 0.64),
                sidebarCardHoverFill: Qt.rgba(46 / 255, 44 / 255, 42 / 255, 0.72),
                sidebarCardOutline: Qt.rgba(1, 1, 1, 0.09),
                sidebarInnerOutline: Qt.rgba(1, 1, 1, 0.16),
                clockChipBorder: Qt.rgba(1, 1, 1, 0.14),
                sidebarDivider: Qt.rgba(1, 1, 1, 0.08),
                sidebarSliderTrack: Qt.rgba(1, 1, 1, 0.16),
                sidebarButtonSelected: Qt.rgba(1, 1, 1, 0.10),
                sidebarButtonHover: Qt.rgba(1, 1, 1, 0.08),
                sidebarButtonRest: "transparent",
                workspaceActive: Qt.rgba(1, 1, 1, 0.06),
                workspaceCollapsedActive: Qt.rgba(1, 1, 1, 0.09),
                workspaceActiveRing: Qt.rgba(1, 1, 1, 0.14),
                workspaceHover: Qt.rgba(1, 1, 1, 0.09),
                workspaceOutline: Qt.rgba(1, 1, 1, 0.12),
                workspacePlaceholder: Qt.rgba(1, 1, 1, 0.28)
            }
        }
        if (name === "wind-light") {
            return {
                translucent: true,
                text: "#1A1A1A",
                accent: "#426059",
                errorText: "#C42B1C",
                surface: "#F3EFED",
                backSurface: "#EAE5E2",
                border: Qt.rgba(0, 0, 0, 0.08),
                panelSurface: Qt.rgba(246 / 255, 242 / 255, 240 / 255, 0.80),
                modalSurface: Qt.rgba(249 / 255, 246 / 255, 244 / 255, 0.86),
                panelBorder: Qt.rgba(0, 0, 0, 0.08),
                modalBorder: Qt.rgba(0, 0, 0, 0.08),
                menuSurface: Qt.rgba(249 / 255, 246 / 255, 244 / 255, 0.90),
                menuBorder: Qt.rgba(0, 0, 0, 0.08),
                menuRowHover: Qt.rgba(0, 0, 0, 0.045),
                panelStops: [],
                calendarStops: [],
                modalStops: [],
                cardHoverStops: [],
                todayFill: "#426059",
                sliderFill: "#426059",
                sliderBubble: "#FFFFFF",
                drawerSliderTrack: Qt.rgba(0, 0, 0, 0.10),
                drawerToggleAlpha: 0.12,
                drawerFill: Qt.rgba(1, 1, 1, 0.62),
                drawerHover: Qt.rgba(1, 1, 1, 0.86),
                drawerRowHover: Qt.rgba(0, 0, 0, 0.045),
                fieldFocus: Qt.rgba(1, 1, 1, 0.90),
                selectFill: Qt.rgba(1, 1, 1, 0.72),
                controlHover: Qt.rgba(1, 1, 1, 0.86),
                checkFill: Qt.rgba(0, 0, 0, 0.06),
                checkHover: Qt.rgba(0, 0, 0, 0.10),
                checkMark: "#426059",
                closeFill: "#F2EEEC",
                closeHover: "#426059",
                closeBorder: "#DCD7D4",
                closeHoverBorder: "#426059",
                closeGlyph: "#1A1A1A",
                closeHoverGlyph: "#FFFFFF",
                overlayOpacity: 0.65,
                menuCard: Qt.rgba(250 / 255, 248 / 255, 247 / 255, 0.82),
                menuControl: Qt.rgba(1, 1, 1, 0.72),
                menuCardHover: Qt.rgba(1, 1, 1, 0.92),
                menuCardBorder: Qt.rgba(0, 0, 0, 0.08),
                menuCardHoverBorder: "#426059",
                trayHover: Qt.rgba(1, 1, 1, 0.72),
                sessionControl: Qt.rgba(0, 0, 0, 0.06),
                notificationHover: Qt.rgba(0, 0, 0, 0.045),
                notificationText: "#1A1A1A",
                notificationTitle: "#141414",
                notificationCloseFill: "#426059",
                notificationCloseHover: "#334C46",
                dismissGlyph: "#FFFFFF",
                dismissHoverGlyph: "#FFFFFF",
                inlineFill: Qt.rgba(0, 0, 0, 0.05),
                inlineHoverFill: Qt.rgba(0, 0, 0, 0.08),
                sidebarForeground: "#1A1A1A",
                sidebarBackground: "#F3EFED",
                sidebarBorder: Qt.rgba(0, 0, 0, 0.08),
                sidebarCardFill: Qt.rgba(246 / 255, 242 / 255, 240 / 255, 0.68),
                sidebarCardHoverFill: Qt.rgba(1, 1, 1, 0.82),
                sidebarCardOutline: Qt.rgba(0, 0, 0, 0.08),
                sidebarInnerOutline: Qt.rgba(0, 0, 0, 0.14),
                clockChipBorder: Qt.rgba(0, 0, 0, 0.12),
                sidebarDivider: Qt.rgba(0, 0, 0, 0.08),
                sidebarSliderTrack: Qt.rgba(0, 0, 0, 0.14),
                sidebarButtonSelected: Qt.rgba(0, 0, 0, 0.08),
                sidebarButtonHover: Qt.rgba(0, 0, 0, 0.05),
                sidebarButtonRest: "transparent",
                workspaceActive: Qt.rgba(0, 0, 0, 0.05),
                workspaceCollapsedActive: Qt.rgba(0, 0, 0, 0.08),
                workspaceActiveRing: Qt.rgba(0, 0, 0, 0.14),
                workspaceHover: Qt.rgba(0, 0, 0, 0.06),
                workspaceOutline: Qt.rgba(0, 0, 0, 0.12),
                workspacePlaceholder: Qt.rgba(0, 0, 0, 0.28)
            }
        }
        // Default: "daylight"
        return {
            translucent: true,
            text: "#FFFFFF",
            accent: "#CBA6F7",
            errorText: "#CBA6F7",
            surface: "#202020",
            backSurface: "#131313",
            border: "#3D3D3D",
            panelSurface: Qt.alpha("#202020", 0.8),
            modalSurface: Qt.alpha("#292929", 0.8),
            panelBorder: Qt.alpha("#2F2F2F", 0.8),
            modalBorder: Qt.alpha("#2F2F2F", 0.8),
            menuSurface: "#191A1B",
            menuBorder: "#3A3A3A",
            menuRowHover: Qt.rgba(1, 1, 1, 0.08),
            panelStops: [],
            calendarStops: [],
            modalStops: [],
            cardHoverStops: [],
            todayFill: "#CBA6F7",
            sliderFill: "#E7E7E7",
            sliderBubble: "#D1D1D1",
            drawerSliderTrack: Qt.alpha("#F9EFFF", 0.1),
            drawerToggleAlpha: 0.12,
            drawerFill: Qt.rgba(1, 1, 1, 0.08),
            drawerHover: Qt.rgba(1, 1, 1, 0.12),
            drawerRowHover: Qt.rgba(1, 1, 1, 0.10),
            fieldFocus: Qt.rgba(1, 1, 1, 0.08),
            selectFill: Qt.rgba(1, 1, 1, 0.12),
            controlHover: Qt.rgba(1, 1, 1, 0.12),
            checkFill: Qt.rgba(0, 0, 0, 0.2),
            checkHover: Qt.rgba(0, 0, 0, 0.3),
            checkMark: "#D9D9D9",
            closeFill: "#323232",
            closeHover: "#CBA6F7",
            closeBorder: Qt.alpha("#575757", 0.5),
            closeHoverBorder: Qt.alpha("#684098", 0.5),
            closeGlyph: "#FFFFFF",
            closeHoverGlyph: "#38224D",
            overlayOpacity: 0.8,
            menuCard: Qt.alpha("#494949", 0.5),
            menuControl: Qt.alpha("#56575E", 0.5),
            menuCardHover: Qt.alpha("#707070", 0.5),
            menuCardBorder: "transparent",
            menuCardHoverBorder: "transparent",
            trayHover: Qt.alpha("#56575E", 0.5),
            sessionControl: Qt.rgba(1, 1, 1, 0.15),
            notificationHover: Qt.rgba(1, 1, 1, 0.08),
            notificationText: "#F8F9F9",
            notificationTitle: "#FFFFFF",
            notificationCloseFill: "#D1C9FF",
            notificationCloseHover: "#CBA6F7",
            dismissGlyph: "#38224D",
            dismissHoverGlyph: "#000000",
            inlineFill: Qt.alpha("#F9EFFF", 0.1),
            inlineHoverFill: Qt.tint(Qt.alpha("#F9EFFF", 0.1), Qt.rgba(1, 1, 1, 0.04)),
            sidebarForeground: "#F8F9F9",
            sidebarBackground: "#1D1D1D",
            sidebarBorder: "#303030",
            sidebarCardFill: Qt.rgba(0, 0, 0, 0.12),
            sidebarCardHoverFill: Qt.tint(Qt.rgba(0, 0, 0, 0.12), Qt.rgba(1, 1, 1, 0.04)),
            sidebarCardOutline: Qt.alpha("#F9EFFF", 0.1),
            sidebarInnerOutline: Qt.rgba(1, 1, 1, 0.20),
            clockChipBorder: Qt.rgba(1, 1, 1, 0.20),
            sidebarDivider: Qt.alpha("#F9EFFF", 0.1),
            sidebarSliderTrack: Qt.rgba(1, 1, 1, 0.20),
            sidebarButtonSelected: Qt.alpha("#F9EFFF", 0.1),
            sidebarButtonHover: Qt.alpha("#F9EFFF", 0.1),
            sidebarButtonRest: Qt.alpha("#F9EFFF", 0.0),
            workspaceActive: Qt.rgba(1, 1, 1, 0.04),
            workspaceCollapsedActive: Qt.rgba(1, 1, 1, 0.08),
            workspaceActiveRing: Qt.alpha("#F9EFFF", 0.1),
            workspaceHover: Qt.rgba(1, 1, 1, 0.10),
            workspaceOutline: Qt.alpha("#F9EFFF", 0.1),
            workspacePlaceholder: Qt.rgba(1, 1, 1, 0.30)
        }
    }

    function clamp01(value: real): real {
        return Math.max(0, Math.min(1, value))
    }

    function lerp(from: real, to: real, progress: real): real {
        return from + (to - from) * clamp01(progress)
    }

    function ramp(progress: real, start: real, end: real): real {
        return clamp01((progress - start) / (end - start))
    }

    function collapseWidth(progress: real): real {
        return ramp(progress, 0, 0.56)
    }

    function collapseHeight(progress: real): real {
        return ramp(progress, 0.56, 1)
    }

    function collapseExpandedOpacity(progress: real): real {
        return 1.0 - ramp(progress, 0.24, 0.56)
    }

    function collapseCompactOpacity(progress: real): real {
        return ramp(progress, 0.56, 0.88)
    }
}

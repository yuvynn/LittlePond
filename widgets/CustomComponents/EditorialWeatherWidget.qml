import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../Shared"

// Editorial Typographic Weather component for LittlePond.
// Layout inspired by 5-line conversational weather prose:
//   Line 1: 16° (Sans SemiBold) + now (Serif Italic, muted)
//   Line 2: in (Serif Italic, muted) + Istanbul (Serif Regular, bright)
//   Line 3: feels (Serif Italic, muted) + 13° (Sans SemiBold, bright)
//   Line 4: [icon] rain (Accent Sans SemiBold) + next (Serif Italic, muted)
//   Line 5: 2 hrs (Sans Medium, muted)
// Surface is transparent by default so it inherits LittlePond's active theme card directly.
Item {
    id: root

    function _loadCatalog() {
        const comp = Qt.createComponent(Qt.resolvedUrl("CustomCatalog.qml?rev=20261228_03"))
        if (comp.status === Component.Ready)
            return comp.createObject(root)
        return fallbackCatalog
    }

    CustomCatalog { id: fallbackCatalog }
    readonly property var catalog: _loadCatalog()

    property BarBase bar: null
    property PondStyle style: null
    property var telemetry: null
    property var config: ({})
    property bool compact: false
    property bool previewMode: false
    property bool editMode: false

    signal editRequested()

    readonly property bool handlesOwnInput: true

    // --- Configuration ---
    readonly property string colorId: (config && config.color) ? config.color : "dark"
    readonly property var pal: catalog.getColorPreset(colorId)
    readonly property string units: (config && config.units === "imperial") ? "imperial" : "metric"
    readonly property bool showIcon: (config && ("showIcon" in config)) ? !!config.showIcon : true

    // --- Theme-Adaptive Palette (Transparent over PondCard, following active LittlePond theme) ---
    readonly property bool followTheme: colorId === "dark"
    readonly property bool isIvory: colorId === "white"
    readonly property bool isBrass: colorId === "gold"

    // Transparent on live sidebar (inherits LittlePond PondCard glass/theme automatically);
    // in previewMode shows subtle active theme glass surface so it matches current theme.
    readonly property color previewSurface: {
        if (style) {
            return style.translucent
                ? Qt.alpha(style.sidebarBackground, 0.86)
                : style.sidebarBackground
        }
        return "#1A1A1D"
    }

    // Primary text follows LittlePond's active theme foreground (adapts to light & dark themes)
    readonly property color primaryInk: {
        if (style)
            return style.sidebarForeground
        return "#F4F4F6"
    }
    readonly property color mutedInk: Qt.alpha(primaryInk, (style && style.isLight) ? 0.50 : 0.46)

    // Accent color for inline weather icon + condition highlight (defaults to active LittlePond theme accent)
    readonly property color accentInk: {
        if (followTheme)
            return style ? style.accent : "#CBA6F7"
        if (isIvory)
            return style ? style.sidebarForeground : "#FFFFFF"
        if (isBrass)
            return pal.ring
        return pal.accent
    }

    // Subtle secondary tint for feels-like / temperature warmth accent
    readonly property color tempInk: primaryInk

    readonly property string sansFont: style ? style.bodyFontFamily : "Onest"
    readonly property string serifFont: style ? style.titleFontFamily : "Georgia"

    // --- Shared YASB WeatherForecast Service (reuses Weather's saved locationId: "weather") ---
    WeatherForecast {
        id: forecast
        locationId: "weather"
        units: root.units
        forecastDays: 5
        updateInterval: 1800000
        hideDecimal: true
        timeFormat: "24h"
    }

    readonly property var conditionIcons: ({
        sunnyDay: Qt.resolvedUrl("../Shared/assets/weather/sunny-day.svg"),
        clearNight: Qt.resolvedUrl("../Shared/assets/weather/clear-night.svg"),
        cloudyDay: Qt.resolvedUrl("../Shared/assets/weather/cloudy-day.svg"),
        cloudyNight: Qt.resolvedUrl("../Shared/assets/weather/cloudy-night.svg"),
        foggyDay: Qt.resolvedUrl("../Shared/assets/weather/foggy.svg"),
        foggyNight: Qt.resolvedUrl("../Shared/assets/weather/foggy.svg"),
        drizzleDay: Qt.resolvedUrl("../Shared/assets/weather/drizzle.svg"),
        drizzleNight: Qt.resolvedUrl("../Shared/assets/weather/drizzle.svg"),
        rainyDay: Qt.resolvedUrl("../Shared/assets/weather/rainy-day.svg"),
        rainyNight: Qt.resolvedUrl("../Shared/assets/weather/rainy-night.svg"),
        snowyDay: Qt.resolvedUrl("../Shared/assets/weather/snowy.svg"),
        snowyNight: Qt.resolvedUrl("../Shared/assets/weather/snowy.svg"),
        thunderstormDay: Qt.resolvedUrl("../Shared/assets/weather/thunderstorm.svg"),
        thunderstormNight: Qt.resolvedUrl("../Shared/assets/weather/thunderstorm.svg"),
        default: Qt.resolvedUrl("../Shared/assets/weather/cloudy-day.svg")
    })

    function iconFor(cond: string): string {
        return conditionIcons[cond] ?? conditionIcons["default"]
    }

    function shortWordFor(cond: string): string {
        const c = String(cond || "")
        if (c.indexOf("thunderstorm") === 0) return "storm"
        if (c.indexOf("rainy") === 0) return "rain"
        if (c.indexOf("drizzle") === 0) return "drizzle"
        if (c.indexOf("snowy") === 0) return "snow"
        if (c.indexOf("foggy") === 0) return "fog"
        if (c.indexOf("cloudy") === 0) return "cloudy"
        if (c.indexOf("sunny") === 0) return "sunny"
        if (c === "clearNight") return "clear"
        return "fair"
    }

    function isWetCondition(cond: string): bool {
        const c = String(cond || "")
        return c.indexOf("rainy") === 0
            || c.indexOf("drizzle") === 0
            || c.indexOf("thunderstorm") === 0
            || c.indexOf("snowy") === 0
    }

    function conditionFamily(cond: string): string {
        const c = String(cond || "")
        if (c.indexOf("thunderstorm") === 0) return "storm"
        if (c.indexOf("rainy") === 0 || c.indexOf("drizzle") === 0) return "rain"
        if (c.indexOf("snowy") === 0) return "snow"
        if (c.indexOf("foggy") === 0) return "fog"
        if (c.indexOf("cloudy") === 0) return "cloudy"
        if (c.indexOf("sunny") === 0 || c === "clearNight") return "clear"
        return "other"
    }

    readonly property bool useSample: previewMode && (!forecast.hasLocation || !forecast.ready)

    readonly property string tempText: {
        if (useSample)
            return units === "imperial" ? "61\u00b0" : "16\u00b0"
        if (!forecast.hasLocation || !forecast.ready)
            return "--\u00b0"
        const t = forecast.current.temperature
        return Number.isFinite(t) ? `${Math.round(t)}\u00b0` : "--\u00b0"
    }

    readonly property string feelsText: {
        if (useSample)
            return units === "imperial" ? "55\u00b0" : "13\u00b0"
        if (!forecast.hasLocation || !forecast.ready)
            return "--\u00b0"
        const f = forecast.current.feelsLike
        if (Number.isFinite(f))
            return `${Math.round(f)}\u00b0`
        return tempText
    }

    readonly property string cityText: {
        if (useSample)
            return "Istanbul"
        if (!forecast.hasLocation)
            return "your city"
        const raw = String(forecast.location.name || "").trim()
        return raw.length > 0 ? raw : "Weather"
    }

    // Dynamic 2-line conversational forecast phrase from forecast.upcoming (next 24h)
    readonly property var outlook: {
        if (useSample) {
            return {
                icon: iconFor("rainyDay"),
                word: "rain",
                bridge: "next",
                tail: "2 hrs"
            }
        }
        if (!forecast.hasLocation) {
            return {
                icon: iconFor("cloudyDay"),
                word: "tap",
                bridge: "to set",
                tail: "location"
            }
        }
        if (!forecast.ready) {
            return {
                icon: iconFor("cloudyDay"),
                word: "syncing",
                bridge: "",
                tail: "weather"
            }
        }

        const curCond = String(forecast.condition || "default")
        const curWord = shortWordFor(curCond)
        const curFam = conditionFamily(curCond)
        const up = forecast.upcoming || []
        const limit = Math.min(12, up.length)

        // 1. Currently wet -> count consecutive wet hours
        if (isWetCondition(curCond)) {
            let dur = 1
            for (let i = 1; i < limit; i++) {
                if (up[i] && isWetCondition(up[i].condition))
                    dur += 1
                else
                    break
            }
            return {
                icon: iconFor(curCond),
                word: curWord,
                bridge: dur >= 10 ? "all" : "next",
                tail: dur >= 10 ? (forecast.current.isDay ? "day" : "night") : (dur === 1 ? "1 hr" : `${dur} hrs`)
            }
        }

        // 2. Dry now -> look ahead up to 12 hrs for incoming rain/drizzle/storm/snow
        for (let i = 1; i < limit; i++) {
            const h = up[i]
            if (!h) continue
            const hCond = String(h.condition || "")
            const rainP = Number(h.precipitationChance || 0)
            if (isWetCondition(hCond) || rainP >= 55) {
                const wCond = isWetCondition(hCond) ? hCond : "rainyDay"
                return {
                    icon: iconFor(wCond),
                    word: shortWordFor(wCond),
                    bridge: "in",
                    tail: i === 1 ? "1 hr" : `${i} hrs`
                }
            }
        }

        // 3. No precipitation coming -> measure how long current condition persists
        let steady = 1
        for (let i = 1; i < limit; i++) {
            if (up[i] && conditionFamily(up[i].condition) === curFam)
                steady += 1
            else
                break
        }
        if (steady >= 10) {
            const isDay = !!(forecast.current && forecast.current.isDay)
            return {
                icon: iconFor(curCond),
                word: curWord,
                bridge: "all",
                tail: isDay ? "day" : "night"
            }
        }
        return {
            icon: iconFor(curCond),
            word: curWord,
            bridge: "next",
            tail: steady === 1 ? "1 hr" : `${steady} hrs`
        }
    }

    // --- Proportional Typography Metrics ---
    readonly property real cardSize: Math.min(width, height)
    readonly property real padX: Math.max(10, Math.round(width * 0.092))
    readonly property real padY: Math.max(10, Math.round(height * 0.085))
    readonly property int sansPx: Math.max(14, Math.round(cardSize * 0.130))
    readonly property int serifPx: Math.max(15, Math.round(cardSize * 0.144))
    readonly property real rowStep: Math.max(18, (height - padY * 2) / 5.0)
    readonly property real baseOffset: Math.round(rowStep * 0.78)
    readonly property real wordGap: Math.max(4, Math.round(cardSize * 0.032))

    // =========================================================================
    // EXPANDED LAYOUT (156x156): 5-Line Editorial Sans + Serif Weather Prose
    // =========================================================================
    Item {
        id: expandedView
        visible: !root.compact
        x: root.padX
        y: root.padY
        width: Math.max(20, root.width - root.padX * 2)
        height: Math.max(20, root.height - root.padY * 2)

        // Line 1: "16°" (Sans SemiBold, primary) + "now" (Serif Italic, muted)
        Item {
            x: 0
            y: 0
            width: parent.width
            height: root.rowStep

            Text {
                id: l1Temp
                x: 0
                anchors.baseline: parent.top
                anchors.baselineOffset: root.baseOffset
                text: root.tempText
                color: root.tempInk
                renderType: Text.QtRendering
                font.family: root.sansFont
                font.weight: Font.DemiBold
                font.pixelSize: root.sansPx
                font.letterSpacing: -0.5
            }

            Text {
                anchors.left: l1Temp.right
                anchors.leftMargin: root.wordGap
                anchors.baseline: l1Temp.baseline
                text: "now"
                color: root.mutedInk
                renderType: Text.QtRendering
                font.family: root.serifFont
                font.italic: true
                font.pixelSize: root.serifPx
            }
        }

        // Line 2: "in" (Serif Italic, muted) + "Istanbul" (Serif Regular, bright primary)
        Item {
            x: 0
            y: Math.round(root.rowStep * 1)
            width: parent.width
            height: root.rowStep

            Text {
                id: l2In
                x: 0
                anchors.baseline: parent.top
                anchors.baselineOffset: root.baseOffset
                text: "in"
                color: root.mutedInk
                renderType: Text.QtRendering
                font.family: root.serifFont
                font.italic: true
                font.pixelSize: root.serifPx
            }

            Text {
                anchors.left: l2In.right
                anchors.leftMargin: root.wordGap
                anchors.right: parent.right
                anchors.baseline: l2In.baseline
                elide: Text.ElideRight
                text: root.cityText
                color: root.primaryInk
                renderType: Text.QtRendering
                font.family: root.serifFont
                font.weight: Font.Normal
                font.pixelSize: root.serifPx
                font.letterSpacing: -0.2
            }
        }

        // Line 3: "feels" (Serif Italic, muted) + "13°" (Sans SemiBold, primary)
        Item {
            x: 0
            y: Math.round(root.rowStep * 2)
            width: parent.width
            height: root.rowStep

            Text {
                id: l3Feels
                x: 0
                anchors.baseline: parent.top
                anchors.baselineOffset: root.baseOffset
                text: "feels"
                color: root.mutedInk
                renderType: Text.QtRendering
                font.family: root.serifFont
                font.italic: true
                font.pixelSize: root.serifPx
            }

            Text {
                anchors.left: l3Feels.right
                anchors.leftMargin: root.wordGap
                anchors.baseline: l3Feels.baseline
                text: root.feelsText
                color: root.tempInk
                renderType: Text.QtRendering
                font.family: root.sansFont
                font.weight: Font.DemiBold
                font.pixelSize: root.sansPx
                font.letterSpacing: -0.4
            }
        }

        // Line 4: [icon] (Accent) + "rain" (Accent Sans SemiBold) + "next" (Serif Italic, muted)
        Item {
            x: 0
            y: Math.round(root.rowStep * 3)
            width: parent.width
            height: root.rowStep

            readonly property int iconPx: Math.max(14, Math.round(root.sansPx * 0.92))

            PondIcon {
                id: l4Icon
                visible: root.showIcon
                x: 0
                y: Math.round(root.baseOffset - height * 0.78)
                style: root.style
                size: parent.iconPx
                source: root.outlook.icon
                tintColor: root.accentInk
                forceTint: true
                opacity: 0.96
            }

            Text {
                id: l4Cond
                x: root.showIcon ? (l4Icon.width + Math.max(4, Math.round(root.wordGap * 0.85))) : 0
                anchors.baseline: parent.top
                anchors.baselineOffset: root.baseOffset
                text: root.outlook.word
                color: root.accentInk
                renderType: Text.QtRendering
                font.family: root.sansFont
                font.weight: Font.DemiBold
                font.pixelSize: root.sansPx
                font.letterSpacing: -0.3
            }

            Text {
                visible: (root.outlook.bridge || "").length > 0
                anchors.left: l4Cond.right
                anchors.leftMargin: root.wordGap
                anchors.right: parent.right
                anchors.baseline: l4Cond.baseline
                elide: Text.ElideRight
                text: root.outlook.bridge || ""
                color: root.mutedInk
                renderType: Text.QtRendering
                font.family: root.serifFont
                font.italic: true
                font.pixelSize: root.serifPx
            }
        }

        // Line 5: "2 hrs" / "all day" (Sans Medium, muted)
        Item {
            x: 0
            y: Math.round(root.rowStep * 4)
            width: parent.width
            height: root.rowStep

            Text {
                x: 0
                width: parent.width
                anchors.baseline: parent.top
                anchors.baselineOffset: root.baseOffset
                elide: Text.ElideRight
                text: root.outlook.tail || ""
                color: root.mutedInk
                renderType: Text.QtRendering
                font.family: root.sansFont
                font.weight: Font.Medium
                font.pixelSize: root.sansPx
                font.letterSpacing: -0.2
            }
        }
    }

    // =========================================================================
    // COMPACT LAYOUT (48x56): Minimalist Icon + Crisp Temperature
    // =========================================================================
    Column {
        visible: root.compact
        anchors.centerIn: parent
        spacing: 2

        PondIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            style: root.style
            size: 18
            source: root.outlook.icon
            tintColor: root.accentInk
            forceTint: true
            opacity: 0.95
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.tempText
            color: root.primaryInk
            renderType: Text.QtRendering
            font.family: root.sansFont
            font.weight: Font.DemiBold
            font.pixelSize: 13
        }
    }

    // =========================================================================
    // INTERACTION: Left-click opens Forecast & Location Popup, Middle-click refreshes, Right-click edits
    // =========================================================================
    MouseArea {
        id: liveMouse
        anchors.fill: parent
        enabled: !root.previewMode && !root.editMode
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.editRequested()
            } else if (mouse.button === Qt.MiddleButton) {
                forecast.refresh()
            } else if (mouse.button === Qt.LeftButton) {
                if (popupLoader.item)
                    popupLoader.item.togglePopup()
            }
        }
    }

    // =========================================================================
    // STANDALONE LAZY-LOADED POND FORECAST & LOCATION PICKER POPUP
    // =========================================================================
    Loader {
        id: popupLoader
        active: !root.previewMode && root.bar !== null && root.style !== null
        sourceComponent: Component {
            Item {
                id: popupHost

                readonly property string popupKey: "editorialWeather"
                readonly property real barCardW: (root.bar && "cardWidth" in root.bar)
                    ? root.bar.cardWidth
                    : (root.style ? root.style.cardExpandedWidth : 156)

                function placePopup() {
                    const start = root.mapToGlobal(0, 0)
                    const screen = root.Screen
                    if (!screen)
                        return
                    const margin = 10
                    const gap = 10
                    const px = (root.bar && root.bar.edge === "right")
                        ? start.x - weatherPopup.width - gap
                        : start.x + barCardW + gap
                    let py = start.y - 22
                    py = Math.max(screen.virtualY + margin, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - weatherPopup.height - margin))
                    weatherPopup.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - weatherPopup.width - margin)))
                    weatherPopup.y = Math.round(py)
                }

                function togglePopup() {
                    if (weatherPopup.visible) {
                        weatherPopup.close()
                        if (root.bar && "activePopup" in root.bar && root.bar.activePopup === popupKey)
                            root.bar.activePopup = ""
                        return
                    }
                    if (root.bar && "activePopup" in root.bar)
                        root.bar.activePopup = popupKey
                    weatherPopup.openStack(!forecast.hasLocation)
                    placePopup()
                }

                Component.onDestruction: weatherPopup.hide()

                Connections {
                    target: root.bar
                    ignoreUnknownSignals: true
                    function onActivePopupChanged() {
                        if (root.bar && "activePopup" in root.bar && root.bar.activePopup !== popupHost.popupKey && weatherPopup.visible)
                            weatherPopup.close()
                    }
                }

                Connections {
                    target: root.Window.window
                    function onVisibleChanged() {
                        if (!root.Window.window?.visible)
                            weatherPopup.hide()
                    }
                    function onXChanged() { if (weatherPopup.visible) popupHost.placePopup() }
                    function onYChanged() { if (weatherPopup.visible) popupHost.placePopup() }
                }

                BackdropPopup {
                    id: weatherPopup

                    property real reveal: 0

                    function openStack(startChoosing: bool) {
                        weatherStack.openRoot()
                        if (startChoosing)
                            Qt.callLater(() => weatherStack.push("chooseLocation", null))
                        open()
                    }

                    title: "Weather"
                    width: weatherStack.width
                    height: weatherStack.height
                    anchor: root
                    font: root.bar.theme.popup.font
                    theme: root.bar.theme
                    backdropItem: ewBackdropMask
                    enter: NumberAnimation { target: weatherPopup; property: "reveal"; to: 1; duration: root.bar.theme.popup.openDuration; easing.type: Easing.OutCubic }
                    exit: NumberAnimation { target: weatherPopup; property: "reveal"; to: 0; duration: root.bar.theme.popup.closeDuration; easing.type: Easing.InCubic }
                    onVisibleChanged: {
                        if (!visible) {
                            reveal = 0
                            weatherStack.reset()
                            if (root.bar && "activePopup" in root.bar && root.bar.activePopup === popupHost.popupKey)
                                root.bar.activePopup = ""
                        }
                    }

                    Rectangle {
                        id: ewBackdropMask
                        x: 0
                        y: weatherStack.frontInset
                        width: root.style.panelWidth
                        height: Math.max(0, weatherStack.height - weatherStack.frontInset)
                        radius: root.style.panelRadius
                        color: "transparent"
                        opacity: weatherPopup.reveal
                        scale: weatherStack.scale
                        transformOrigin: Item.TopLeft
                    }

                    CardStack {
                        id: weatherStack
                        style: root.style
                        opacity: weatherPopup.reveal
                        scale: root.style.popupClosedScale + weatherPopup.reveal * (1 - root.style.popupClosedScale)
                        transformOrigin: Item.TopLeft
                        onCloseRequested: weatherPopup.close()
                        onPagePopping: page => {
                            if (page === "chooseLocation" && !forecast.hasLocation)
                                weatherPopup.close()
                        }

                        pageComponents: ({
                            drawer: ewForecastPage,
                            chooseLocation: ewLocationPage
                        })
                    }

                    Component {
                        id: ewForecastPage

                        Item {
                            id: ewPageRoot
                            property var stackController: null
                            property bool interactive: true
                            property PondStyle style: root.style
                            readonly property bool headerDividerVisible: false

                            implicitWidth: style.panelWidth
                            implicitHeight: Math.max(180, ewLayout.implicitHeight + style.panelPadding * 2)

                            ColumnLayout {
                                id: ewLayout
                                x: ewPageRoot.style.panelPadding
                                y: ewPageRoot.style.panelPadding
                                width: parent.width - ewPageRoot.style.panelPadding * 2
                                spacing: ewPageRoot.style.spaceMd

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: ewPageRoot.style.spaceSm

                                    Item {
                                        Layout.fillWidth: true
                                        implicitHeight: ewLocCol.implicitHeight

                                        Column {
                                            id: ewLocCol
                                            width: parent.width
                                            spacing: ewPageRoot.style.spaceXs

                                            Text {
                                                width: parent.width
                                                text: forecast.hasLocation ? (forecast.location.name || "Weather") : "Weather"
                                                elide: Text.ElideRight
                                                color: ewPageRoot.style.text
                                                opacity: ewLocHover.hovered ? 0.85 : 1.0
                                                font.family: ewPageRoot.style.titleFontFamily
                                                font.pixelSize: ewPageRoot.style.fontSectionTitle
                                            }

                                            Text {
                                                width: parent.width
                                                text: forecast.hasLocation
                                                    ? ((forecast.location.region ?? "") !== "" ? forecast.location.region : "Change location")
                                                    : "Set location"
                                                elide: Text.ElideRight
                                                color: ewPageRoot.style.text
                                                opacity: ewLocHover.hovered ? 0.9 : 0.55
                                                font.family: ewPageRoot.style.bodyFontFamily
                                                font.pixelSize: ewPageRoot.style.fontCaption
                                            }
                                        }

                                        HoverHandler {
                                            id: ewLocHover
                                            enabled: ewPageRoot.interactive
                                            cursorShape: Qt.PointingHandCursor
                                        }

                                        TapHandler {
                                            enabled: ewPageRoot.interactive
                                            onTapped: {
                                                if (ewPageRoot.stackController)
                                                    ewPageRoot.stackController.push("chooseLocation", null)
                                            }
                                        }
                                    }

                                    PondIconButton {
                                        style: ewPageRoot.style
                                        variant: "ghost"
                                        iconWidth: 20
                                        iconHeight: 20
                                        iconSource: Qt.resolvedUrl("../Shared/assets/weather/refresh.svg")
                                        forceTint: true
                                        enabled: ewPageRoot.interactive && !forecast.loading
                                        onClicked: forecast.refresh()
                                    }
                                }

                                PondDivider {
                                    Layout.fillWidth: true
                                    style: ewPageRoot.style
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: ewPageRoot.style.spaceLg

                                    PondIcon {
                                        Layout.preferredWidth: 72
                                        Layout.preferredHeight: 72
                                        style: ewPageRoot.style
                                        size: 72
                                        source: root.iconFor(forecast.condition)
                                        tintColor: root.accentInk
                                        forceTint: true
                                        opacity: forecast.ready ? 0.92 : 0.45
                                    }

                                    Column {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        Text {
                                            width: parent.width
                                            text: root.tempText
                                            color: ewPageRoot.style.text
                                            font.family: ewPageRoot.style.bodyFontFamily
                                            font.weight: Font.Medium
                                            font.pixelSize: 44
                                        }

                                        Text {
                                            width: parent.width
                                            elide: Text.ElideRight
                                            text: forecast.ready
                                                ? `Feels ${root.feelsText} \u00B7 ${forecast.values.condition_text ?? ""}`
                                                : (forecast.loading ? "Updating..." : (forecast.error || "Unavailable"))
                                            color: ewPageRoot.style.text
                                            opacity: 0.58
                                            font.family: ewPageRoot.style.bodyFontFamily
                                            font.pixelSize: ewPageRoot.style.fontCaption
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: ewPageRoot.style.spaceMd
                                    visible: forecast.ready

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: ewPageRoot.style.spaceXs

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Humidity"
                                            color: ewPageRoot.style.text
                                            opacity: 0.58
                                            font.family: ewPageRoot.style.bodyFontFamily
                                            font.pixelSize: ewPageRoot.style.fontCaption
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: String(forecast.values.humidity ?? "--")
                                            color: ewPageRoot.style.text
                                            font.family: ewPageRoot.style.bodyFontFamily
                                            font.weight: Font.Medium
                                            font.pixelSize: 15
                                        }
                                    }

                                    PondDivider {
                                        style: ewPageRoot.style
                                        orientation: Qt.Vertical
                                        Layout.preferredWidth: 1
                                        Layout.fillHeight: true
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: ewPageRoot.style.spaceXs

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Wind"
                                            color: ewPageRoot.style.text
                                            opacity: 0.58
                                            font.family: ewPageRoot.style.bodyFontFamily
                                            font.pixelSize: ewPageRoot.style.fontCaption
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: String(forecast.values.wind ?? "--")
                                            color: ewPageRoot.style.text
                                            font.family: ewPageRoot.style.bodyFontFamily
                                            font.weight: Font.Medium
                                            font.pixelSize: 15
                                        }
                                    }

                                    PondDivider {
                                        style: ewPageRoot.style
                                        orientation: Qt.Vertical
                                        Layout.preferredWidth: 1
                                        Layout.fillHeight: true
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        spacing: ewPageRoot.style.spaceXs

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Rain"
                                            color: ewPageRoot.style.text
                                            opacity: 0.58
                                            font.family: ewPageRoot.style.bodyFontFamily
                                            font.pixelSize: ewPageRoot.style.fontCaption
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: String(forecast.values.precipitation_probability ?? "--")
                                            color: ewPageRoot.style.text
                                            font.family: ewPageRoot.style.bodyFontFamily
                                            font.weight: Font.Medium
                                            font.pixelSize: 15
                                        }
                                    }
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: ewPageRoot.style.spaceXs
                                    visible: forecast.ready

                                    Repeater {
                                        model: forecast.days.slice(0, 5)
                                        delegate: Rectangle {
                                            required property var modelData
                                            required property int index
                                            width: parent.width
                                            height: 32
                                            radius: ewPageRoot.style.stackRowRadius
                                            color: index === 0 ? ewPageRoot.style.drawerFill : "transparent"

                                            Text {
                                                x: ewPageRoot.style.spaceSm
                                                width: 80
                                                anchors.verticalCenter: parent.verticalCenter
                                                elide: Text.ElideRight
                                                text: index === 0 ? "Today" : Qt.locale().dayName(modelData.weekday, Locale.ShortFormat)
                                                color: ewPageRoot.style.text
                                                font.family: ewPageRoot.style.bodyFontFamily
                                                font.pixelSize: ewPageRoot.style.fontCaption
                                            }

                                            PondIcon {
                                                anchors.centerIn: parent
                                                style: ewPageRoot.style
                                                size: 16
                                                source: root.iconFor(modelData.condition ?? "")
                                                forceTint: true
                                            }

                                            Text {
                                                anchors.right: parent.right
                                                anchors.rightMargin: ewPageRoot.style.spaceSm
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 80
                                                horizontalAlignment: Text.AlignRight
                                                text: `${Number.isFinite(modelData.low) ? Math.round(modelData.low) + "\u00b0" : "--"} / ${Number.isFinite(modelData.high) ? Math.round(modelData.high) + "\u00b0" : "--"}`
                                                color: ewPageRoot.style.text
                                                font.family: ewPageRoot.style.bodyFontFamily
                                                font.pixelSize: ewPageRoot.style.fontCaption
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Component {
                        id: ewLocationPage

                        Item {
                            id: ewLocRoot
                            property var stackController: null
                            property bool interactive: true
                            property PondStyle style: root.style
                            readonly property bool headerDividerVisible: false

                            implicitWidth: style.panelWidth
                            implicitHeight: Math.max(126, ewLocLayout.implicitHeight + style.panelPadding * 2)

                            Component.onCompleted: {
                                ewSearchField.text = ""
                                Qt.callLater(() => ewSearchField.focusEditor())
                            }

                            ColumnLayout {
                                id: ewLocLayout
                                x: ewLocRoot.style.panelPadding
                                y: ewLocRoot.style.panelPadding
                                width: parent.width - ewLocRoot.style.panelPadding * 2
                                spacing: ewLocRoot.style.spaceMd

                                Text {
                                    Layout.fillWidth: true
                                    text: "Choose location"
                                    elide: Text.ElideRight
                                    color: ewLocRoot.style.text
                                    font.family: ewLocRoot.style.titleFontFamily
                                    font.pixelSize: ewLocRoot.style.fontSectionTitle
                                }

                                PondDivider {
                                    Layout.fillWidth: true
                                    style: ewLocRoot.style
                                }

                                PondField {
                                    id: ewSearchField
                                    Layout.fillWidth: true
                                    style: ewLocRoot.style
                                    showSearchIcon: true
                                    clearable: true
                                    placeholderText: "Search for a city"
                                    onTextChanged: forecast.search(text)
                                    onAccepted: {
                                        if (forecast.searchResults.length > 0) {
                                            forecast.setLocation(forecast.searchResults[0])
                                            if (ewLocRoot.stackController)
                                                ewLocRoot.stackController.pop(false)
                                        }
                                    }
                                }

                                ListView {
                                    Layout.fillWidth: true
                                    visible: count > 0
                                    Layout.preferredHeight: Math.min(200, count * (ewLocRoot.style.compactRowHeight + ewLocRoot.style.spaceXs))
                                    clip: true
                                    spacing: ewLocRoot.style.spaceXs
                                    model: forecast.searchResults

                                    delegate: PondListRow {
                                        id: ewPlaceRow
                                        required property var modelData
                                        width: ListView.view.width
                                        style: ewLocRoot.style
                                        rowHeight: ewLocRoot.style.compactRowHeight
                                        rowRadius: ewLocRoot.style.stackRowRadius
                                        restFill: ewLocRoot.style.drawerFill
                                        hoverFill: ewLocRoot.style.drawerRowHover
                                        enabled: ewLocRoot.interactive
                                        onClicked: {
                                            forecast.setLocation(ewPlaceRow.modelData)
                                            if (ewLocRoot.stackController)
                                                ewLocRoot.stackController.pop(false)
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: ewLocRoot.style.spaceMd
                                            width: parent.width - ewLocRoot.style.spaceMd * 2
                                            elide: Text.ElideRight
                                            text: [ewPlaceRow.modelData.name, ewPlaceRow.modelData.region, ewPlaceRow.modelData.country]
                                                .filter(s => s && s.length > 0).join(", ")
                                            color: ewLocRoot.style.text
                                            font.family: ewLocRoot.style.bodyFontFamily
                                            font.pixelSize: ewLocRoot.style.fontBody
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

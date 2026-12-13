pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../PondShared"

// PondOS Weather card (sidebar summary + Pond-styled forecast & location picker flyout).
Item {
    id: pondWeather

    component Settings: QtObject {
        required property Theme theme

        property string locationId: "weather"
        property string units: "metric"
        property int forecastDays: 5
        property int updateInterval: 1800000
        property bool hideDecimal: true
        property string timeFormat: "24h"
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondWeather.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondWeather.theme
        overrideName: ("activePondTheme" in pondWeather.bar) ? pondWeather.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)

    readonly property var conditionIcons: ({
        sunnyDay: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/sunny-day.svg",
        clearNight: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/clear-night.svg",
        cloudyDay: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/cloudy-day.svg",
        cloudyNight: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/cloudy-night.svg",
        foggyDay: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/foggy.svg",
        foggyNight: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/foggy.svg",
        drizzleDay: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/drizzle.svg",
        drizzleNight: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/drizzle.svg",
        rainyDay: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/rainy-day.svg",
        rainyNight: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/rainy-night.svg",
        snowyDay: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/snowy.svg",
        snowyNight: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/snowy.svg",
        thunderstormDay: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/thunderstorm.svg",
        thunderstormNight: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/thunderstorm.svg",
        default: "file:///C:/Program Files/YASB/core/qml/Yasb/Widgets/Weather/icons/cloudy-day.svg"
    })

    function iconFor(condition: string): string {
        return conditionIcons[condition] ?? conditionIcons["default"]
    }

    readonly property string tempDisplay: {
        if (!forecast.hasLocation || !forecast.ready)
            return "--°"
        const t = forecast.current.temperature
        return Number.isFinite(t) ? `${Math.round(t)}°` : "--°"
    }

    readonly property string humidityDisplay: {
        if (!forecast.hasLocation || !forecast.ready)
            return "--%"
        const h = forecast.values.humidity
        return (h !== undefined && h !== null && String(h) !== "") ? String(h) : "--%"
    }

    readonly property string locationDisplay: {
        if (!forecast.hasLocation)
            return "Set location"
        const city = forecast.location.name ?? ""
        const region = forecast.location.region ?? ""
        if (city && region)
            return `${city}, ${region}`
        return city || region || "Weather"
    }

    function placePopup() {
        const start = mapToGlobal(0, 0)
        const screen = pondWeather.Screen
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - popup.width - settings.popupGap
            : start.x + cardWidth + settings.popupGap
        let py = start.y - 22
        py = Math.max(screen.virtualY + margin, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - popup.height - margin))
        popup.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - popup.width - margin)))
        popup.y = Math.round(py)
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            if ("activePopup" in bar && bar.activePopup === "weather")
                bar.activePopup = ""
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "weather"
        popup.openStack(!forecast.hasLocation)
        placePopup()
    }

    readonly property real targetHeight: style.lerp(76, 60, heightProgress)

    implicitWidth: cardWidth
    implicitHeight: targetHeight
    width: implicitWidth
    height: targetHeight

    Component.onDestruction: popup.hide()

    WeatherForecast {
        id: forecast

        locationId: pondWeather.settings.locationId
        units: pondWeather.settings.units
        forecastDays: pondWeather.settings.forecastDays
        updateInterval: pondWeather.settings.updateInterval
        hideDecimal: pondWeather.settings.hideDecimal
        timeFormat: pondWeather.settings.timeFormat
    }

    Connections {
        target: pondWeather.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in pondWeather.bar && pondWeather.bar.activePopup !== "weather" && popup.visible)
                popup.close()
        }
        function onHotkeyToggleRequested(actionId) {
            if (actionId === "weather")
                pondWeather.togglePopup()
        }
    }

    Connections {
        target: pondWeather.Window.window
        function onVisibleChanged() {
            if (!pondWeather.Window.window?.visible)
                popup.hide()
        }
        function onXChanged() { if (popup.visible) pondWeather.placePopup() }
        function onYChanged() { if (popup.visible) pondWeather.placePopup() }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondWeather.cardWidth
        height: parent.height
        style: pondWeather.style
        collapseWidthProgress: pondWeather.widthProgress

        // Expanded layout (156 x 76) matching PondOS Weather card
        Item {
            anchors.fill: parent
            opacity: pondWeather.collapseProgress < 0.56 ? 1 : 0
            visible: opacity > 0.001

            // Weather icon on top-left
            PondIcon {
                id: weatherIcon
                x: pondWeather.style.cardPadding
                y: 14
                style: pondWeather.style
                size: 22
                source: pondWeather.iconFor(forecast.condition)
                tintColor: pondWeather.style.sidebarForeground
                forceTint: true
                opacity: forecast.ready ? 0.78 : 0.45
            }

            // Humidity % next to icon
            Text {
                x: 39
                y: 17
                text: pondWeather.humidityDisplay
                color: pondWeather.style.sidebarForeground
                opacity: 0.72
                font.family: pondWeather.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: pondWeather.style.fontBody
            }

            // Large light temperature on top-right
            Text {
                anchors.right: parent.right
                anchors.rightMargin: pondWeather.style.cardPadding
                y: 7
                text: pondWeather.tempDisplay
                color: pondWeather.style.sidebarForeground
                font.family: pondWeather.style.bodyFontFamily
                font.weight: Font.Light
                font.pixelSize: 31
                font.letterSpacing: -1.0
            }

            // Location name along bottom
            Text {
                x: pondWeather.style.cardPadding
                y: 50
                width: Math.max(0, card.width - pondWeather.style.cardPadding * 2)
                text: pondWeather.locationDisplay
                elide: Text.ElideRight
                color: pondWeather.style.sidebarForeground
                opacity: 0.62
                font.family: pondWeather.style.bodyFontFamily
                font.weight: Font.Normal
                font.pixelSize: pondWeather.style.fontCaption
            }
        }

        // Compact layout (48 x 60)
        Column {
            anchors.centerIn: parent
            spacing: 2
            visible: pondWeather.collapseProgress >= 0.56

            PondIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                style: pondWeather.style
                size: 18
                source: pondWeather.iconFor(forecast.condition)
                tintColor: pondWeather.style.sidebarForeground
                forceTint: true
                opacity: forecast.ready ? 0.85 : 0.45
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: pondWeather.tempDisplay
                color: pondWeather.style.sidebarForeground
                font.family: pondWeather.style.monoFontFamily
                font.pixelSize: pondWeather.style.fontBody
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    forecast.refresh()
                else
                    pondWeather.togglePopup()
            }
        }
    }

    // PondOS Weather Forecast & Stacked Location Picker Flyout
    BackdropPopup {
        id: popup

        property real reveal: 0

        function openStack(startChoosing: bool) {
            stack.openRoot()
            if (startChoosing)
                Qt.callLater(() => stack.push("chooseLocation", null))
            open()
        }

        title: "Weather"
        width: stack.width
        height: stack.height
        anchor: pondWeather
        font: pondWeather.theme.popup.font
        theme: pondWeather.theme
        backdropItem: weatherBackdropMask
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: pondWeather.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: pondWeather.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                stack.reset()
                if ("activePopup" in pondWeather.bar && pondWeather.bar.activePopup === "weather")
                    pondWeather.bar.activePopup = ""
            }
        }

        Rectangle {
            id: weatherBackdropMask
            x: 0
            y: stack.frontInset
            width: pondWeather.style.panelWidth
            height: Math.max(0, stack.height - stack.frontInset)
            radius: pondWeather.style.panelRadius
            color: "transparent"
            opacity: popup.reveal
            scale: stack.scale
            transformOrigin: Item.TopLeft
        }

        CardStack {
            id: stack

            style: pondWeather.style
            opacity: popup.reveal
            scale: pondWeather.style.popupClosedScale + popup.reveal * (1 - pondWeather.style.popupClosedScale)
            transformOrigin: Item.TopLeft
            onCloseRequested: popup.close()
            onPagePopping: page => {
                if (page === "chooseLocation" && !forecast.hasLocation)
                    popup.close()
            }

            pageComponents: ({
                drawer: weatherPage,
                chooseLocation: chooseLocationPage
            })
        }

        Component {
            id: weatherPage

            Item {
                id: weatherRoot

                property var stackController: null
                property bool interactive: true
                property PondStyle style: pondWeather.style
                readonly property bool headerDividerVisible: false

                implicitWidth: style.panelWidth
                implicitHeight: Math.max(180, weatherLayout.implicitHeight + style.panelPadding * 2)

                ColumnLayout {
                    id: weatherLayout

                    x: weatherRoot.style.panelPadding
                    y: weatherRoot.style.panelPadding
                    width: parent.width - weatherRoot.style.panelPadding * 2
                    spacing: weatherRoot.style.spaceMd

                    // Header: clickable City + Region on left (no pin icon), single Refresh ghost button on right
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: weatherRoot.style.spaceSm

                        Item {
                            Layout.fillWidth: true
                            implicitHeight: headerLocCol.implicitHeight

                            Column {
                                id: headerLocCol
                                width: parent.width
                                spacing: weatherRoot.style.spaceXs

                                Text {
                                    width: parent.width
                                    text: forecast.hasLocation ? (forecast.location.name || "Weather") : "Weather"
                                    elide: Text.ElideRight
                                    color: weatherRoot.style.text
                                    opacity: headerLocHover.hovered ? 0.85 : 1.0
                                    font.family: weatherRoot.style.titleFontFamily
                                    font.pixelSize: weatherRoot.style.fontSectionTitle

                                    Behavior on opacity {
                                        NumberAnimation { duration: weatherRoot.style.controlDuration; easing.type: Easing.OutCubic }
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: forecast.hasLocation
                                        ? ((forecast.location.region ?? "") !== "" ? forecast.location.region : "Change location")
                                        : "Set location"
                                    elide: Text.ElideRight
                                    color: weatherRoot.style.text
                                    opacity: headerLocHover.hovered ? 0.9 : 0.55
                                    font.family: weatherRoot.style.bodyFontFamily
                                    font.pixelSize: weatherRoot.style.fontCaption

                                    Behavior on opacity {
                                        NumberAnimation { duration: weatherRoot.style.controlDuration; easing.type: Easing.OutCubic }
                                    }
                                }
                            }

                            HoverHandler {
                                id: headerLocHover
                                enabled: weatherRoot.interactive
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                enabled: weatherRoot.interactive
                                onTapped: {
                                    if (weatherRoot.stackController)
                                        weatherRoot.stackController.push("chooseLocation", null)
                                }
                            }
                        }

                        PondIconButton {
                            style: weatherRoot.style
                            variant: "ghost"
                            iconWidth: 20
                            iconHeight: 20
                            iconSource: Qt.resolvedUrl("../PondShared/assets/weather/refresh.svg")
                            forceTint: true
                            enabled: weatherRoot.interactive && !forecast.loading
                            onClicked: forecast.refresh()
                        }
                    }

                    PondDivider {
                        Layout.fillWidth: true
                        style: weatherRoot.style
                    }

                    // Hero section: 80x80 icon + 48px temp + condition · low / high
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: weatherRoot.style.spaceLg

                        PondIcon {
                            Layout.preferredWidth: 80
                            Layout.preferredHeight: 80
                            style: weatherRoot.style
                            size: 80
                            source: pondWeather.iconFor(forecast.condition)
                            forceTint: true
                            opacity: forecast.ready ? 0.92 : 0.45
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                width: parent.width
                                text: pondWeather.tempDisplay
                                color: weatherRoot.style.text
                                font.family: weatherRoot.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: 48
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: forecast.ready
                                    ? `${forecast.values.condition_text ?? ""} \u00b7 ${forecast.values.min_temp ?? "--"} / ${forecast.values.max_temp ?? "--"}`
                                    : (forecast.loading ? "Updating..." : (forecast.error || "Unavailable"))
                                color: weatherRoot.style.text
                                opacity: 0.58
                                font.family: weatherRoot.style.bodyFontFamily
                                font.pixelSize: weatherRoot.style.fontCaption
                            }
                        }
                    }

                    // Metrics strip: 3 columns separated by 1px vertical dividers
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: weatherRoot.style.spaceMd
                        visible: forecast.ready

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: weatherRoot.style.spaceXs

                            Text {
                                Layout.fillWidth: true
                                text: "Humidity"
                                color: weatherRoot.style.text
                                opacity: 0.58
                                font.family: weatherRoot.style.bodyFontFamily
                                font.pixelSize: weatherRoot.style.fontCaption
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: pondWeather.humidityDisplay
                                color: weatherRoot.style.text
                                font.family: weatherRoot.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: 16
                            }
                        }

                        PondDivider {
                            style: weatherRoot.style
                            orientation: Qt.Vertical
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: weatherRoot.style.spaceXs

                            Text {
                                Layout.fillWidth: true
                                text: "Wind"
                                color: weatherRoot.style.text
                                opacity: 0.58
                                font.family: weatherRoot.style.bodyFontFamily
                                font.pixelSize: weatherRoot.style.fontCaption
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: String(forecast.values.wind ?? "--")
                                color: weatherRoot.style.text
                                font.family: weatherRoot.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: 16
                            }
                        }

                        PondDivider {
                            style: weatherRoot.style
                            orientation: Qt.Vertical
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: weatherRoot.style.spaceXs

                            Text {
                                Layout.fillWidth: true
                                text: "Rain"
                                color: weatherRoot.style.text
                                opacity: 0.58
                                font.family: weatherRoot.style.bodyFontFamily
                                font.pixelSize: weatherRoot.style.fontCaption
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: String(forecast.values.precipitation_probability ?? "--")
                                color: weatherRoot.style.text
                                font.family: weatherRoot.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: 16
                            }
                        }
                    }

                    // 5-day forecast rows
                    Column {
                        Layout.fillWidth: true
                        spacing: weatherRoot.style.spaceXs
                        visible: forecast.ready

                        Repeater {
                            model: forecast.days.slice(0, 5)
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: parent.width
                                height: 32
                                radius: weatherRoot.style.stackRowRadius
                                color: index === 0 ? weatherRoot.style.drawerFill : "transparent"

                                Text {
                                    x: weatherRoot.style.spaceSm
                                    width: 80
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    text: index === 0 ? "Today" : Qt.locale().dayName(modelData.weekday, Locale.ShortFormat)
                                    color: weatherRoot.style.text
                                    font.family: weatherRoot.style.bodyFontFamily
                                    font.pixelSize: weatherRoot.style.fontCaption
                                }

                                PondIcon {
                                    anchors.centerIn: parent
                                    style: weatherRoot.style
                                    size: 16
                                    source: pondWeather.iconFor(modelData.condition ?? "")
                                    forceTint: true
                                }

                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: weatherRoot.style.spaceSm
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 80
                                    horizontalAlignment: Text.AlignRight
                                    text: `${Number.isFinite(modelData.low) ? Math.round(modelData.low) + "\u00b0" : "--"} / ${Number.isFinite(modelData.high) ? Math.round(modelData.high) + "\u00b0" : "--"}`
                                    color: weatherRoot.style.text
                                    font.family: weatherRoot.style.bodyFontFamily
                                    font.pixelSize: weatherRoot.style.fontCaption
                                }
                            }
                        }
                    }
                }
            }
        }

        Component {
            id: chooseLocationPage

            Item {
                id: locRoot

                property var stackController: null
                property bool interactive: true
                property PondStyle style: pondWeather.style
                readonly property bool headerDividerVisible: false

                implicitWidth: style.panelWidth
                implicitHeight: Math.max(126, locLayout.implicitHeight + style.panelPadding * 2)

                Component.onCompleted: {
                    searchField.text = ""
                    Qt.callLater(() => searchField.focusEditor())
                }

                ColumnLayout {
                    id: locLayout

                    x: locRoot.style.panelPadding
                    y: locRoot.style.panelPadding
                    width: parent.width - locRoot.style.panelPadding * 2
                    spacing: locRoot.style.spaceMd

                    Text {
                        Layout.fillWidth: true
                        text: "Choose location"
                        elide: Text.ElideRight
                        color: locRoot.style.text
                        font.family: locRoot.style.titleFontFamily
                        font.pixelSize: locRoot.style.fontSectionTitle
                    }

                    PondDivider {
                        Layout.fillWidth: true
                        style: locRoot.style
                    }

                    PondField {
                        id: searchField
                        Layout.fillWidth: true
                        style: locRoot.style
                        showSearchIcon: true
                        clearable: true
                        placeholderText: "Search for a city"
                        onTextChanged: forecast.search(text)
                        onAccepted: {
                            if (forecast.searchResults.length > 0) {
                                forecast.setLocation(forecast.searchResults[0])
                                if (locRoot.stackController)
                                    locRoot.stackController.pop(false)
                            }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        visible: count > 0
                        Layout.preferredHeight: Math.min(200, count * (locRoot.style.compactRowHeight + locRoot.style.spaceXs))
                        clip: true
                        spacing: locRoot.style.spaceXs
                        model: forecast.searchResults

                        delegate: PondListRow {
                            id: placeRow
                            required property var modelData
                            width: ListView.view.width
                            style: locRoot.style
                            rowHeight: locRoot.style.compactRowHeight
                            rowRadius: locRoot.style.stackRowRadius
                            restFill: locRoot.style.drawerFill
                            hoverFill: locRoot.style.drawerRowHover
                            enabled: locRoot.interactive
                            onClicked: {
                                forecast.setLocation(placeRow.modelData)
                                if (locRoot.stackController)
                                    locRoot.stackController.pop(false)
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                x: locRoot.style.spaceMd
                                width: parent.width - locRoot.style.spaceMd * 2
                                elide: Text.ElideRight
                                text: [placeRow.modelData.name, placeRow.modelData.region, placeRow.modelData.country]
                                    .filter(s => s && s.length > 0).join(", ")
                                color: locRoot.style.text
                                font.family: locRoot.style.bodyFontFamily
                                font.pixelSize: locRoot.style.fontBody
                            }
                        }
                    }
                }
            }
        }
    }
}

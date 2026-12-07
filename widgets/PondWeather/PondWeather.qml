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
        radius: pondWeather.style.translucent ? pondWeather.style.lerp(12, pondWeather.style.cardRadius, pondWeather.widthProgress) : pondWeather.style.cardRadius

        // Expanded layout (156 x 76) matching PondOS Weather card
        Item {
            anchors.fill: parent
            opacity: pondWeather.collapseProgress < 0.56 ? 1 : 0
            visible: opacity > 0.001

            // Weather icon on top-left
            Image {
                id: weatherIcon
                x: 12
                y: 14
                width: 22
                height: 22
                source: pondWeather.iconFor(forecast.condition)
                sourceSize: Qt.size(44, 44)
                fillMode: Image.PreserveAspectFit
                smooth: true
                opacity: forecast.ready ? 0.78 : 0.45
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: pondWeather.style.sidebarForeground
                }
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
                font.pixelSize: 13
            }

            // Large light temperature on top-right
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 12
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
                x: 12
                y: 50
                width: Math.max(0, card.width - 24)
                text: pondWeather.locationDisplay
                elide: Text.ElideRight
                color: pondWeather.style.sidebarForeground
                opacity: 0.62
                font.family: pondWeather.style.bodyFontFamily
                font.weight: Font.Normal
                font.pixelSize: 12
            }
        }

        // Compact layout (48 x 60)
        Column {
            anchors.centerIn: parent
            spacing: 2
            visible: pondWeather.collapseProgress >= 0.56

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 18
                height: 18
                source: pondWeather.iconFor(forecast.condition)
                sourceSize: Qt.size(36, 36)
                fillMode: Image.PreserveAspectFit
                opacity: forecast.ready ? 0.85 : 0.45
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: pondWeather.style.sidebarForeground
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: pondWeather.tempDisplay
                color: pondWeather.style.sidebarForeground
                font.family: pondWeather.style.monoFontFamily
                font.pixelSize: 12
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
            scale: 0.90 + popup.reveal * 0.10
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
                implicitHeight: Math.max(180, weatherLayout.implicitHeight + 36)

                ColumnLayout {
                    id: weatherLayout

                    x: 18
                    y: 18
                    width: parent.width - 36
                    spacing: 12

                    // Header: City + Region on left, Location & Refresh icon buttons on right
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Column {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                width: parent.width
                                text: forecast.hasLocation ? (forecast.location.name || "Weather") : "Weather"
                                elide: Text.ElideRight
                                color: weatherRoot.style.text
                                font.family: weatherRoot.style.titleFontFamily
                                font.pixelSize: 20
                            }

                            Text {
                                visible: forecast.hasLocation && (forecast.location.region ?? "") !== ""
                                width: parent.width
                                text: forecast.location.region ?? ""
                                elide: Text.ElideRight
                                color: weatherRoot.style.text
                                opacity: 0.55
                                font.family: weatherRoot.style.bodyFontFamily
                                font.pixelSize: 12
                            }
                        }

                        Row {
                            spacing: 8

                            Rectangle {
                                width: 32
                                height: 32
                                radius: 8
                                color: locBtnHover.hovered ? weatherRoot.style.drawerHover : "transparent"

                                Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                Image {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    source: Qt.resolvedUrl("../PondShared/assets/weather/location.svg")
                                    sourceSize: Qt.size(32, 32)
                                    fillMode: Image.PreserveAspectFit
                                    opacity: locBtnHover.hovered ? 1.0 : 0.85
                                    layer.enabled: true
                                    layer.effect: MultiEffect {
                                        colorization: 1.0
                                        colorizationColor: weatherRoot.style.text
                                    }
                                }

                                HoverHandler { id: locBtnHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler {
                                    enabled: weatherRoot.interactive
                                    onTapped: {
                                        if (weatherRoot.stackController)
                                            weatherRoot.stackController.push("chooseLocation", null)
                                    }
                                }
                            }

                            Rectangle {
                                width: 32
                                height: 32
                                radius: 8
                                color: refBtnHover.hovered ? weatherRoot.style.drawerHover : "transparent"

                                Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                Image {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    source: Qt.resolvedUrl("../PondShared/assets/weather/refresh.svg")
                                    sourceSize: Qt.size(32, 32)
                                    fillMode: Image.PreserveAspectFit
                                    opacity: forecast.loading ? 0.4 : (refBtnHover.hovered ? 1.0 : 0.85)
                                    layer.enabled: true
                                    layer.effect: MultiEffect {
                                        colorization: 1.0
                                        colorizationColor: weatherRoot.style.text
                                    }
                                }

                                HoverHandler { id: refBtnHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler {
                                    enabled: weatherRoot.interactive
                                    onTapped: if (!forecast.loading) forecast.refresh()
                                }
                            }
                        }
                    }

                    // Header divider
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: weatherRoot.style.outline
                    }

                    // Hero section: 80x80 icon + 48px temp + condition · low / high
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        Image {
                            Layout.preferredWidth: 80
                            Layout.preferredHeight: 80
                            source: pondWeather.iconFor(forecast.condition)
                            sourceSize: Qt.size(160, 160)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            opacity: forecast.ready ? 0.92 : 0.45
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: weatherRoot.style.text
                            }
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
                                font.pixelSize: 12
                            }
                        }
                    }

                    // Metrics strip: 3 columns separated by 1px vertical dividers
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        visible: forecast.ready

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: "Humidity"
                                color: weatherRoot.style.text
                                opacity: 0.58
                                font.family: weatherRoot.style.bodyFontFamily
                                font.pixelSize: 12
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

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            color: weatherRoot.style.outline
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: "Wind"
                                color: weatherRoot.style.text
                                opacity: 0.58
                                font.family: weatherRoot.style.bodyFontFamily
                                font.pixelSize: 12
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

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            color: weatherRoot.style.outline
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: "Rain"
                                color: weatherRoot.style.text
                                opacity: 0.58
                                font.family: weatherRoot.style.bodyFontFamily
                                font.pixelSize: 12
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
                        spacing: 4
                        visible: forecast.ready

                        Repeater {
                            model: forecast.days.slice(0, 5)
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                width: parent.width
                                height: 32
                                radius: 8
                                color: index === 0 ? weatherRoot.style.drawerFill : "transparent"

                                Text {
                                    x: 8
                                    width: 80
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    text: index === 0 ? "Today" : Qt.locale().dayName(modelData.weekday, Locale.ShortFormat)
                                    color: weatherRoot.style.text
                                    font.family: weatherRoot.style.bodyFontFamily
                                    font.pixelSize: 12
                                }

                                Image {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: 16
                                    source: pondWeather.iconFor(modelData.condition ?? "")
                                    sourceSize: Qt.size(32, 32)
                                    fillMode: Image.PreserveAspectFit
                                    layer.enabled: true
                                    layer.effect: MultiEffect {
                                        colorization: 1.0
                                        colorizationColor: weatherRoot.style.text
                                    }
                                }

                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 80
                                    horizontalAlignment: Text.AlignRight
                                    text: `${Number.isFinite(modelData.low) ? Math.round(modelData.low) + "°" : "--"} / ${Number.isFinite(modelData.high) ? Math.round(modelData.high) + "°" : "--"}`
                                    color: weatherRoot.style.text
                                    font.family: weatherRoot.style.bodyFontFamily
                                    font.pixelSize: 12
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
                implicitHeight: Math.max(126, locLayout.implicitHeight + 36)

                Component.onCompleted: {
                    searchField.text = ""
                    Qt.callLater(() => searchField.focusEditor())
                }

                ColumnLayout {
                    id: locLayout

                    x: 18
                    y: 18
                    width: parent.width - 36
                    spacing: 12

                    Text {
                        Layout.fillWidth: true
                        text: "Choose location"
                        elide: Text.ElideRight
                        color: locRoot.style.text
                        font.family: locRoot.style.titleFontFamily
                        font.pixelSize: 20
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: locRoot.style.outline
                    }

                    PondField {
                        id: searchField
                        Layout.fillWidth: true
                        implicitHeight: 43
                        radius: 10
                        style: locRoot.style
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
                        Layout.preferredHeight: Math.min(200, count * 42)
                        clip: true
                        spacing: 4
                        model: forecast.searchResults

                        delegate: Rectangle {
                            id: placeRow
                            required property var modelData
                            width: ListView.view.width
                            height: 38
                            radius: 10
                            color: placeHover.hovered ? locRoot.style.drawerRowHover : locRoot.style.drawerFill

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                x: 12
                                width: parent.width - 24
                                elide: Text.ElideRight
                                text: [placeRow.modelData.name, placeRow.modelData.region, placeRow.modelData.country]
                                    .filter(s => s && s.length > 0).join(", ")
                                color: locRoot.style.text
                                font.family: locRoot.style.bodyFontFamily
                                font.pixelSize: 13
                            }

                            HoverHandler { id: placeHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                enabled: locRoot.interactive
                                onTapped: {
                                    forecast.setLocation(placeRow.modelData)
                                    if (locRoot.stackController)
                                        locRoot.stackController.pop(false)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

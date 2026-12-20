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

Item {
    id: pondClock

    component Settings: QtObject {
        required property Theme theme

        property bool hour24: false
        property bool showBatteryStrip: true
        property bool showBatteryFallback: true
        property int lowBatteryThreshold: 20
        property int batteryUpdateInterval: 5000
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondClock.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondClock.theme
        overrideName: ("activePondTheme" in pondClock.bar) ? pondClock.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    property date nowTime: new Date()

    // Battery state
    readonly property var batInfo: batteryMonitor.data
    readonly property bool hasRealBattery: batteryMonitor.available
    readonly property bool showBattery: settings.showBatteryStrip && (hasRealBattery || settings.showBatteryFallback)
    readonly property int batPercent: hasRealBattery ? Math.max(0, Math.min(100, Math.round(batInfo.percent))) : 100
    readonly property bool batCharging: hasRealBattery ? !!batInfo.charging : false
    readonly property bool batPlugged: hasRealBattery ? (!!batInfo.charging || !!batInfo.pluggedIn) : true
    readonly property bool batLow: hasRealBattery && !batPlugged && batPercent <= settings.lowBatteryThreshold
    readonly property color batColor: batPlugged ? style.chargeGreen : batLow ? style.dangerRed : style.sidebarForeground

    readonly property bool hour24: ("clockHour24" in bar) ? !!bar.clockHour24 : settings.hour24

    readonly property string timeDigits: {
        if (pondClock.hour24)
            return Qt.formatTime(nowTime, "HH:mm")
        let h = nowTime.getHours() % 12
        if (h === 0)
            h = 12
        const m = String(nowTime.getMinutes()).padStart(2, "0")
        return `${h}:${m}`
    }
    readonly property string timePeriod: Qt.formatTime(nowTime, "AP")

    function nextTickMs(): int {
        const d = new Date()
        return 60000 - d.getSeconds() * 1000 - d.getMilliseconds()
    }

    function refreshClock() {
        nowTime = new Date()
        tickTimer.interval = nextTickMs()
        tickTimer.restart()
    }

    function durationText(info: var): string {
        if (!hasRealBattery)
            return "AC Power"
        if (info.timeUnlimited)
            return "Plugged in"
        if (info.timeUnknown)
            return batCharging ? "Charging" : ""
        const text = info.timeNatural || info.timeText || ""
        if (!text)
            return ""
        return batCharging ? `${text} to full` : `${text} left`
    }

    function placePopupItem(pop: BackdropPopup, targetY: real) {
        const start = mapToGlobal(0, 0)
        const screen = pondClock.Screen
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - pop.width - settings.popupGap
            : start.x + cardWidth + settings.popupGap
        let py = start.y + targetY
        py = Math.max(screen.virtualY + margin, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - pop.height - margin))
        pop.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - pop.width - margin)))
        pop.y = Math.round(py)
    }

    function toggleCalendar() {
        batteryPopup.close()
        if (calendarPopup.visible) {
            calendarPopup.close()
            if ("activePopup" in bar && bar.activePopup === "calendar")
                bar.activePopup = ""
            return
        }
        const d = new Date()
        calendarPopup.today = d
        calendarPopup.month = d.getMonth()
        calendarPopup.year = d.getFullYear()
        if ("activePopup" in bar)
            bar.activePopup = "calendar"
        placePopupItem(calendarPopup, 0)
        calendarPopup.open()
    }

    function toggleBattery() {
        calendarPopup.close()
        if (batteryPopup.visible) {
            batteryPopup.close()
            if ("activePopup" in bar && bar.activePopup === "battery")
                bar.activePopup = ""
            return
        }
        batteryMonitor.refresh()
        PowerModes.refresh()
        if (!PowerPlans.loading)
            PowerPlans.refresh()
        if ("activePopup" in bar)
            bar.activePopup = "battery"
        placePopupItem(batteryPopup, 0)
        batteryPopup.open()
    }

    readonly property real targetHeight: style.lerp(
        showBattery ? (batLow ? 115 : 75) : 58,
        showBattery ? 155 : 113,
        heightProgress
    )

    implicitWidth: cardWidth
    implicitHeight: targetHeight
    width: implicitWidth
    height: targetHeight

    Component.onCompleted: refreshClock()
    Component.onDestruction: {
        calendarPopup.hide()
        batteryPopup.hide()
    }

    BatteryMonitor {
        id: batteryMonitor
        updateInterval: pondClock.settings.batteryUpdateInterval
    }

    Timer {
        id: tickTimer
        onTriggered: pondClock.refreshClock()
    }

    Connections {
        target: pondClock.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in pondClock.bar) {
                if (pondClock.bar.activePopup !== "calendar" && calendarPopup.visible)
                    calendarPopup.close()
                if (pondClock.bar.activePopup !== "battery" && batteryPopup.visible)
                    batteryPopup.close()
            }
        }
        function onHotkeyToggleRequested(actionId) {
            if (actionId === "clock")
                pondClock.toggleCalendar()
            else if (actionId === "battery")
                pondClock.toggleBattery()
        }
    }

    Connections {
        target: pondClock.Window.window
        function onVisibleChanged() {
            if (!pondClock.Window.window?.visible) {
                calendarPopup.hide()
                batteryPopup.hide()
            }
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondClock.cardWidth
        height: parent.height
        style: pondClock.style
        collapseWidthProgress: pondClock.widthProgress
        interactiveHover: !pondClock.showBattery

        // Expanded layout (156px)
        Item {
            width: pondClock.style.cardExpandedWidth
            height: parent.height
            opacity: pondClock.collapseProgress < 0.56 ? 1 : 0
            visible: opacity > 0.001

            // Time hover pill
            Rectangle {
                x: 4
                y: 4
                width: 148
                height: 50
                topLeftRadius: pondClock.style.radiusMd
                topRightRadius: pondClock.style.radiusMd
                bottomLeftRadius: 2
                bottomRightRadius: 2
                color: pondClock.style.subtleSurface
                visible: pondClock.showBattery
                opacity: timeMouse.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: pondClock.style.controlDuration; easing.type: Easing.OutCubic } }
            }

            Text {
                id: timeLabel
                x: 12
                y: 8
                width: pondClock.hour24 ? 90 : Math.max(40, 100 - x - Math.ceil(periodLabel.implicitWidth) - 3)
                height: 42
                text: pondClock.timeDigits
                color: pondClock.style.sidebarForeground
                font.family: "Advent Pro"
                font.weight: Font.Normal
                font.pixelSize: 36
                minimumPixelSize: 22
                fontSizeMode: Text.HorizontalFit
                font.letterSpacing: -1.1
                verticalAlignment: Text.AlignVCenter
            }

            Text {
                id: periodLabel
                x: Math.min(100 - Math.ceil(implicitWidth), timeLabel.x + Math.ceil(timeLabel.paintedWidth) + 3)
                y: 30
                visible: !pondClock.hour24
                text: pondClock.timePeriod
                color: pondClock.style.sidebarForeground
                opacity: 0.7
                font.family: pondClock.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: 11
            }

            // Rounded Date Chip ("Sun 25")
            Rectangle {
                x: 104
                y: 9
                width: 40
                height: 40
                radius: pondClock.style.radiusSm
                color: "transparent"
                border.width: 1
                border.color: pondClock.style.clockChipBorder
                antialiasing: true

                Column {
                    anchors.centerIn: parent
                    spacing: 0

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(pondClock.nowTime, "ddd")
                        color: pondClock.style.sidebarForeground
                        font.family: pondClock.style.bodyFontFamily
                        font.weight: Font.Normal
                        font.pixelSize: 13
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String(pondClock.nowTime.getDate())
                        color: pondClock.style.sidebarForeground
                        font.family: pondClock.style.bodyFontFamily
                        font.weight: Font.Normal
                        font.pixelSize: 13
                    }
                }
            }

            MouseArea {
                id: timeMouse
                x: 4
                y: 4
                width: 148
                height: 50
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if ("setClockHour24" in pondClock.bar)
                            pondClock.bar.setClockHour24(!pondClock.hour24)
                        else
                            pondClock.settings.hour24 = !pondClock.settings.hour24
                    } else {
                        pondClock.toggleCalendar()
                    }
                }
            }

            // Battery hover area
            Rectangle {
                x: 4
                y: 54
                width: 148
                height: batteryMouse.height
                topLeftRadius: 2
                topRightRadius: 2
                bottomLeftRadius: pondClock.style.radiusMd
                bottomRightRadius: pondClock.style.radiusMd
                color: pondClock.batLow ? Qt.alpha(pondClock.style.lowAmber, 0.08) : pondClock.style.subtleSurface
                visible: pondClock.showBattery && batteryMouse.containsMouse
            }

            // Battery track
            Rectangle {
                x: 12
                y: 61
                width: 132
                height: 2
                radius: 1
                visible: pondClock.showBattery
                color: pondClock.batLow ? pondClock.style.lowAmber : pondClock.style.sidebarForeground
                opacity: 0.2
            }

            // Battery fill
            Rectangle {
                id: batFill
                x: 12
                y: 61
                width: 132 * pondClock.batPercent / 100
                height: 2
                radius: 1
                visible: pondClock.showBattery
                color: pondClock.batColor
                opacity: pondClock.batLow || pondClock.batCharging || batteryMouse.containsMouse ? 1 : 0.7
            }

            // Hover % pill on battery bar
            Rectangle {
                x: Math.max(12, Math.min(144 - width, batFill.x + batFill.width - width))
                y: 56
                width: badgeLabel.implicitWidth + 8
                height: 13
                radius: height / 2
                color: pondClock.batColor
                visible: pondClock.showBattery && batteryMouse.containsMouse

                Text {
                    id: badgeLabel
                    anchors.centerIn: parent
                    text: pondClock.hasRealBattery ? `${pondClock.batPercent}%` : "AC"
                    color: "#1D1D1D"
                    font.family: pondClock.style.bodyFontFamily
                    font.weight: Font.Bold
                    font.pixelSize: 10
                }
            }

            // Low battery banner
            Rectangle {
                x: 12
                y: 71
                width: 132
                height: 32
                radius: 4
                visible: pondClock.showBattery && pondClock.batLow
                color: Qt.alpha(pondClock.style.lowAmber, 0.10)

                Text {
                    anchors.centerIn: parent
                    text: `Battery at ${pondClock.batPercent}%`
                    color: pondClock.style.lowAmber
                    font.family: pondClock.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: 13
                }
            }

            MouseArea {
                id: batteryMouse
                x: 4
                y: 54
                width: 148
                height: pondClock.batLow ? 57 : 17
                visible: pondClock.showBattery
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: pondClock.toggleBattery()
            }
        }

        // Collapsed compact vertical clock (48px)
        Item {
            width: pondClock.style.cardCollapsedWidth
            height: parent.height
            visible: pondClock.collapseProgress >= 0.56

            Column {
                x: 0
                y: Math.round((63 - height) / 2)
                width: parent.width
                spacing: 0

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatTime(pondClock.nowTime, pondClock.hour24 ? "HH" : "hh AP").split(" ")[0]
                    color: pondClock.style.sidebarForeground
                    font.family: pondClock.style.monoFontFamily
                    font.pixelSize: 13
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatTime(pondClock.nowTime, "mm")
                    color: pondClock.style.sidebarForeground
                    font.family: pondClock.style.monoFontFamily
                    font.pixelSize: 13
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: !pondClock.hour24
                    text: pondClock.timePeriod
                    color: pondClock.style.sidebarForeground
                    opacity: 0.3
                    font.family: pondClock.style.monoFontFamily
                    font.pixelSize: 13
                }
            }

            PondDivider {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 63
                width: 16
                style: pondClock.style
                dividerColor: pondClock.style.sidebarDivider
            }

            Column {
                x: 0
                y: 72
                width: parent.width
                spacing: 0

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDateTime(pondClock.nowTime, "ddd").slice(0, 2).toUpperCase()
                    color: pondClock.style.sidebarForeground
                    opacity: 0.5
                    font.family: pondClock.style.monoFontFamily
                    font.pixelSize: 13
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.formatDate(pondClock.nowTime, "dd")
                    color: pondClock.style.sidebarForeground
                    font.family: pondClock.style.monoFontFamily
                    font.pixelSize: 13
                }
            }

            MouseArea {
                x: 0
                y: 0
                width: parent.width
                height: 110
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if ("setClockHour24" in pondClock.bar)
                            pondClock.bar.setClockHour24(!pondClock.hour24)
                        else
                            pondClock.settings.hour24 = !pondClock.settings.hour24
                    } else {
                        pondClock.toggleCalendar()
                    }
                }
            }

            PondDivider {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 110
                width: 16
                visible: pondClock.showBattery
                style: pondClock.style
                dividerColor: pondClock.style.sidebarDivider
            }

            // Compact battery icon button (4px left/right/bottom inset, radius 12 matching PondMinimap)
            Rectangle {
                x: 4
                y: 113
                width: 40
                height: 38
                radius: pondClock.style.rowRadius
                visible: pondClock.showBattery
                color: pondClock.batLow ? Qt.alpha(pondClock.style.lowAmber, 0.12)
                    : compactBatMouse.containsMouse ? pondClock.style.subtleSurface : "transparent"

                Behavior on color { ColorAnimation { duration: pondClock.style.controlDuration; easing.type: Easing.OutCubic } }

                // Vertical capsule battery matching PondOS Power Profile silhouette
                Item {
                    anchors.centerIn: parent
                    width: 14
                    height: 25

                    readonly property color fillColor: pondClock.batCharging
                        ? pondClock.style.chargeGreen
                        : (pondClock.batPercent <= 20 ? "#EF5350" : pondClock.style.sidebarForeground)

                    // Top terminal cap
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 0
                        width: 6
                        height: 2
                        topLeftRadius: 1
                        topRightRadius: 1
                        color: pondClock.batPercent >= 98
                            ? parent.fillColor
                            : Qt.alpha(pondClock.style.sidebarForeground, 0.25)
                        antialiasing: true
                    }

                    // Capsule body (track + clipped fill + charging bolt)
                    Item {
                        id: batCapsule
                        y: 3
                        width: 14
                        height: 22

                        Rectangle {
                            id: batCapMask
                            anchors.fill: parent
                            radius: 4
                            visible: false
                            layer.enabled: true
                        }

                        Item {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: batCapMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1
                            }

                            // Track
                            Rectangle {
                                anchors.fill: parent
                                color: Qt.alpha(pondClock.style.sidebarForeground, 0.2)
                            }

                            // Bottom-to-top fill progress bar
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: pondClock.batPercent > 0
                                    ? Math.max(2, Math.round(parent.height * pondClock.batPercent / 100))
                                    : 0
                                color: batCapsule.parent.fillColor

                                Behavior on height {
                                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                }
                                Behavior on color {
                                    ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        // Charging lightning bolt centered inside capsule
                        Image {
                            id: compactBolt
                            anchors.centerIn: parent
                            width: 7
                            height: 12
                            visible: false
                            source: Qt.resolvedUrl("../PondShared/assets/battery/bolt.svg")
                            sourceSize: Qt.size(14, 24)
                            fillMode: Image.PreserveAspectFit
                        }

                        MultiEffect {
                            anchors.fill: compactBolt
                            source: compactBolt
                            visible: pondClock.batCharging
                            colorization: 1.0
                            colorizationColor: pondClock.batPercent >= 45
                                ? "#1A1A1A"
                                : pondClock.style.chargeGreen
                        }
                    }
                }

                MouseArea {
                    id: compactBatMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pondClock.toggleBattery()
                }
            }
        }
    }

    // Calendar Flyout
    BackdropPopup {
        id: calendarPopup

        property real reveal: 0
        property date today: new Date()
        property int month: today.getMonth()
        property int year: today.getFullYear()

        function showMonth(offset: int) {
            const d = new Date(year, month + offset, 1)
            month = d.getMonth()
            year = d.getFullYear()
        }

        function goToday() {
            const d = new Date()
            today = d
            month = d.getMonth()
            year = d.getFullYear()
        }

        function isToday(date: date): bool {
            return date.getFullYear() === today.getFullYear()
                && date.getMonth() === today.getMonth()
                && date.getDate() === today.getDate()
        }

        readonly property bool isCurrentMonth: year === today.getFullYear() && month === today.getMonth()
        readonly property var calDays: {
            const offset = (new Date(year, month, 1, 12).getDay() + 6) % 7
            const list = []
            for (let i = 0; i < 42; i++)
                list.push(new Date(year, month, i - offset + 1, 12))
            return list
        }
        readonly property int weekRow: {
            if (!isCurrentMonth)
                return -1
            const idx = calDays.findIndex(d => isToday(d))
            return idx < 0 ? -1 : Math.floor(idx / 7)
        }
        readonly property real cellWidth: (264 - 20 - 12) / 7
        readonly property real cellHeight: 36
        readonly property real rowPitch: cellHeight + 2

        title: "Calendar"
        width: 264
        height: 76 + 6 * rowPitch - 2 + 10
        anchor: pondClock
        font: pondClock.theme.popup.font
        theme: pondClock.theme
        backdropItem: calSurface
        enter: NumberAnimation { target: calendarPopup; property: "reveal"; to: 1; duration: pondClock.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: calendarPopup; property: "reveal"; to: 0; duration: pondClock.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                if ("activePopup" in pondClock.bar && pondClock.bar.activePopup === "calendar")
                    pondClock.bar.activePopup = ""
            }
        }

        PondPanelSurface {
            id: calSurface

            anchors.fill: parent
            style: pondClock.style
            useCalendarGradient: true
            opacity: calendarPopup.reveal
            scale: pondClock.style.popupClosedScale + calendarPopup.reveal * (1 - pondClock.style.popupClosedScale)
            transformOrigin: Item.TopLeft

            Text {
                x: 18
                y: 16
                text: `${Qt.locale("en_US").standaloneMonthName(calendarPopup.month, Locale.LongFormat)}, ${calendarPopup.year}`
                color: pondClock.style.text
                font.family: pondClock.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: pondClock.style.fontBody
            }

            // Return to today
            PondIconButton {
                x: parent.width - 84
                y: 13
                style: pondClock.style
                variant: "compact"
                iconSize: 14
                tinted: false
                restIconOpacity: 1.0
                visible: !calendarPopup.isCurrentMonth
                iconSource: Qt.resolvedUrl("../PondShared/assets/navigation/return.svg")
                onClicked: calendarPopup.goToday()
            }

            // Previous / Next month chevrons
            Repeater {
                model: [
                    { offset: -1, xOff: 60, icon: "chevron-up.svg" },
                    { offset: 1, xOff: 36, icon: "chevron-down.svg" }
                ]
                delegate: PondIconButton {
                    id: navBtn
                    required property var modelData
                    x: calSurface.width - modelData.xOff
                    y: 13
                    style: pondClock.style
                    variant: "compact"
                    iconSize: 24
                    tinted: false
                    restIconOpacity: 1.0
                    iconSource: Qt.resolvedUrl(`../PondShared/assets/navigation/${navBtn.modelData.icon}`)
                    onClicked: calendarPopup.showMonth(navBtn.modelData.offset)
                }
            }

            // Weekday headers (Mo..Su)
            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                delegate: Text {
                    required property int index
                    required property string modelData
                    x: 10 + index * (calendarPopup.cellWidth + 2)
                    y: 48
                    width: calendarPopup.cellWidth
                    text: modelData
                    horizontalAlignment: Text.AlignHCenter
                    color: pondClock.style.text
                    opacity: 0.5
                    font.family: pondClock.style.bodyFontFamily
                    font.pixelSize: 13
                }
            }

            // Active week row highlight pill
            Rectangle {
                x: 10
                y: 76 + calendarPopup.weekRow * calendarPopup.rowPitch
                width: parent.width - 20
                height: calendarPopup.cellHeight
                radius: 8
                color: pondClock.style.weekFill
                visible: calendarPopup.weekRow >= 0
            }

            // Calendar cells
            Repeater {
                model: calendarPopup.calDays
                delegate: Rectangle {
                    id: dayCell
                    required property int index
                    required property date modelData
                    readonly property bool isCurrDay: calendarPopup.isToday(modelData) && calendarPopup.isCurrentMonth
                    readonly property bool inMonth: modelData.getFullYear() === calendarPopup.year && modelData.getMonth() === calendarPopup.month

                    x: 10 + (index % 7) * (calendarPopup.cellWidth + 2)
                    y: 76 + Math.floor(index / 7) * calendarPopup.rowPitch
                    width: calendarPopup.cellWidth
                    height: calendarPopup.cellHeight
                    radius: 8
                    color: isCurrDay ? pondClock.style.todayFill : "transparent"

                    Rectangle {
                        anchors.fill: parent
                        radius: pondClock.style.radiusMd
                        color: pondClock.style.subtleHoverStrong
                        opacity: !dayCell.isCurrDay && dayArea.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: pondClock.style.controlDuration; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        id: dayArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }

                    Text {
                        anchors.centerIn: parent
                        text: dayCell.modelData.getDate()
                        color: dayCell.isCurrDay ? "#643957" : pondClock.style.text
                        opacity: dayCell.inMonth ? 1 : 0.30
                        font.family: pondClock.style.bodyFontFamily
                        font.weight: Font.Normal
                        font.pixelSize: 13
                    }
                }
            }
        }
    }

    // PondOS Battery & Power Profile Flyout (matching pond-interface shell/battery/Card.qml)
    BackdropPopup {
        id: batteryPopup

        property real reveal: 0
        property string hoveredProfile: ""

        readonly property string powerSource: pondClock.batPlugged ? "ac" : "dc"
        readonly property string activePlanName: PowerPlans.plans.find(p => p.id === PowerPlans.activeId)?.name ?? ""
        readonly property string activeModeId: {
            if (PowerModes.supported)
                return pondClock.batPlugged ? PowerModes.acModeId : PowerModes.dcModeId
            const n = activePlanName.toLowerCase()
            if (n.includes("quiet") || n.includes("saver") || n.includes("eff"))
                return "efficiency"
            if (n.includes("high") || n.includes("perf"))
                return "performance"
            return "balanced"
        }

        readonly property var profiles: [
            { id: "efficiency", name: "Eco", icon: "eco", accent: pondClock.style.chargeGreen },
            { id: "balanced", name: "Balanced", icon: "balanced", accent: pondClock.style.balancedAccent },
            { id: "performance", name: "Performance", icon: "performance", accent: pondClock.style.lowAmber }
        ]

        readonly property string selectedProfileName: {
            const p = profiles.find(item => item.id === activeModeId)
            return p ? p.name : "Balanced"
        }

        function findPlanForProfile(id: string): var {
            const plans = PowerPlans.plans
            if (!plans || plans.length === 0)
                return null
            if (id === "efficiency") {
                return plans.find(p => {
                    const n = p.name.toLowerCase()
                    return n.includes("quiet") || n.includes("saver") || n.includes("eff")
                }) ?? null
            }
            if (id === "performance") {
                return plans.find(p => {
                    const n = p.name.toLowerCase()
                    return n.includes("perf") || n.includes("high")
                }) ?? null
            }
            return plans.find(p => p.name.trim().toLowerCase() === "balanced")
                ?? plans.find(p => p.name.toLowerCase().includes("balance"))
                ?? null
        }

        function selectProfile(id: string) {
            const target = findPlanForProfile(id)
            if (id === "balanced") {
                if (target && PowerPlans.activeId !== target.id) {
                    PowerPlans.selectPlan(target.id)
                    syncBatBalancedTimer.restart()
                } else if (PowerModes.supported) {
                    PowerModes.setMode("balanced", powerSource)
                }
                return
            }
            if (target) {
                if (PowerPlans.activeId !== target.id)
                    PowerPlans.selectPlan(target.id)
                return
            }
            if (PowerModes.supported)
                PowerModes.setMode(id, powerSource)
        }

        Timer {
            id: syncBatBalancedTimer
            interval: 220
            onTriggered: {
                PowerModes.refresh()
                if (PowerModes.supported)
                    PowerModes.setMode("balanced", batteryPopup.powerSource)
            }
        }

        Connections {
            target: PowerPlans
            function onActiveIdChanged() {
                PowerModes.refresh()
            }
        }

        title: "Battery"
        width: 280
        height: 217
        anchor: pondClock
        font: pondClock.theme.popup.font
        theme: pondClock.theme
        backdropItem: batSurface
        enter: NumberAnimation { target: batteryPopup; property: "reveal"; to: 1; duration: pondClock.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: batteryPopup; property: "reveal"; to: 0; duration: pondClock.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                hoveredProfile = ""
                if ("activePopup" in pondClock.bar && pondClock.bar.activePopup === "battery")
                    pondClock.bar.activePopup = ""
            }
        }

        PondPanelSurface {
            id: batSurface

            anchors.fill: parent
            style: pondClock.style
            opacity: batteryPopup.reveal
            scale: pondClock.style.popupClosedScale + batteryPopup.reveal * (1 - pondClock.style.popupClosedScale)
            transformOrigin: Item.TopLeft

            Text {
                x: pondClock.style.panelPadding
                y: pondClock.style.panelPadding
                text: "Battery"
                color: pondClock.style.sidebarForeground
                opacity: 0.7
                font.family: pondClock.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: pondClock.style.fontBody
            }

            // Charging status badge at top-right
            Row {
                anchors.right: parent.right
                anchors.rightMargin: pondClock.style.panelPadding
                y: pondClock.style.panelPadding
                spacing: 5
                visible: pondClock.batPlugged || !pondClock.hasRealBattery

                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 12
                    source: Qt.resolvedUrl("../PondShared/assets/battery/bolt.svg")
                    sourceSize: Qt.size(12, 24)
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: !pondClock.hasRealBattery ? "AC Power" : (pondClock.batCharging ? "Charging" : "Charged")
                    color: pondClock.style.chargeGreen
                    font.family: pondClock.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: pondClock.style.fontBody
                }
            }

            // Big serif percentage ("49%")
            Text {
                x: 20
                y: 42
                text: pondClock.hasRealBattery ? `${pondClock.batPercent}%` : "AC"
                color: pondClock.style.sidebarForeground
                font.family: pondClock.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: 39
                font.letterSpacing: -1.17
            }

            // Wattage + Time remaining on right
            Column {
                anchors.right: parent.right
                anchors.rightMargin: 20
                y: 49
                spacing: 2

                Row {
                    anchors.right: parent.right
                    spacing: 4
                    visible: pondClock.hasRealBattery && pondClock.batInfo.rate !== null && pondClock.batInfo.rate !== undefined && Math.abs(pondClock.batInfo.rate) > 0.1

                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 9
                        height: 9
                        visible: pondClock.batCharging
                        source: Qt.resolvedUrl("../PondShared/assets/battery/plus.svg")
                        sourceSize: Qt.size(18, 18)
                    }

                    Text {
                        text: `${Math.round(Math.abs(Number(pondClock.batInfo.rate ?? 0)))}W`
                        color: pondClock.batCharging ? pondClock.style.chargeGreen : pondClock.style.sidebarForeground
                        opacity: pondClock.batCharging ? 1 : 0.4
                        font.family: pondClock.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: pondClock.style.fontBody
                    }
                }

                Text {
                    anchors.right: parent.right
                    text: pondClock.durationText(pondClock.batInfo)
                    color: pondClock.style.sidebarForeground
                    opacity: 0.7
                    font.family: pondClock.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: pondClock.style.fontBody
                }
            }

            // Chunky pill progress bar
            Rectangle {
                x: pondClock.style.panelPadding
                y: 96
                width: 240
                height: 20
                radius: pondClock.style.radiusSm
                color: pondClock.style.outline
                clip: true

                Gradient {
                    id: batChargeGradient
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(111 / 255, 124 / 255, 50 / 255, 0.0) }
                    GradientStop { position: 0.48; color: pondClock.style.chargeGreen }
                    GradientStop { position: 1.0; color: pondClock.style.chargeGreen }
                }

                Rectangle {
                    width: parent.width * pondClock.batPercent / 100
                    height: parent.height
                    radius: pondClock.style.radiusSm
                    color: pondClock.batLow ? pondClock.style.dangerRed : pondClock.style.sidebarForeground
                    gradient: (pondClock.batPlugged || !pondClock.hasRealBattery) ? batChargeGradient : null

                    Behavior on width {
                        NumberAnimation { duration: pondClock.style.progressDuration; easing.type: Easing.OutCubic }
                    }
                }
            }

            Text {
                x: pondClock.style.panelPadding
                y: 133
                text: "Power profile"
                color: pondClock.style.sidebarForeground
                opacity: 0.7
                font.family: pondClock.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: pondClock.style.fontBody
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: pondClock.style.panelPadding
                y: 133
                text: batteryPopup.hoveredProfile || batteryPopup.selectedProfileName
                color: pondClock.style.text
                font.family: pondClock.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: pondClock.style.fontBody
            }

            Repeater {
                model: batteryPopup.profiles

                delegate: Item {
                    id: profBtn

                    required property var modelData
                    required property int index

                    readonly property bool selected: batteryPopup.activeModeId === modelData.id
                    readonly property bool hovered: profHover.hovered

                    x: pondClock.style.panelPadding + index * 82
                    y: 157
                    width: 76
                    height: pondClock.style.buttonSecondaryHeight

                    Rectangle {
                        anchors.fill: parent
                        radius: pondClock.style.radiusMd
                        color: profBtn.selected ? Qt.alpha(profBtn.modelData.accent, 0.1)
                            : profBtn.hovered ? pondClock.style.subtleHover : pondClock.style.subtleSurface

                        Behavior on color { ColorAnimation { duration: pondClock.style.controlDuration; easing.type: Easing.OutCubic } }
                    }

                    Image {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: Qt.resolvedUrl(`../PondShared/assets/battery/${profBtn.modelData.icon}${profBtn.selected ? "-active" : ""}.svg`)
                        sourceSize: Qt.size(40, 40)
                        opacity: profBtn.selected || profBtn.hovered ? 1 : 0.6
                    }

                    HoverHandler {
                        id: profHover
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: {
                            if (hovered)
                                batteryPopup.hoveredProfile = profBtn.modelData.name
                            else if (batteryPopup.hoveredProfile === profBtn.modelData.name)
                                batteryPopup.hoveredProfile = ""
                        }
                    }

                    TapHandler {
                        onTapped: batteryPopup.selectProfile(profBtn.modelData.id)
                    }
                }
            }
        }
    }
}

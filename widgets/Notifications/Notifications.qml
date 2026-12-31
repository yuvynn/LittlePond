pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS Notifications summary card (bell + count + app icons + inline transient banner)
// and Pond-styled Notification Center flyout (matching pond-interface notifications/CenterWindow.qml & Card.qml).
Item {
    id: pondNotifications

    component Settings: QtObject {
        required property Theme theme
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondNotifications.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondNotifications.theme
        overrideName: ("activePondTheme" in pondNotifications.bar) ? pondNotifications.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool empty: center.notifications.length === 0

    readonly property var essEntry: ("essentialConfigMap" in bar && bar.essentialConfigMap && ("Notifications" in bar.essentialConfigMap))
        ? bar.essentialConfigMap.Notifications : null
    readonly property var essCfg: essEntry ? essEntry.config : null
    readonly property bool isEnabledOnBar: essEntry ? !!essEntry.present : true
    readonly property bool inlinePreviewCfg: (essCfg && ("inlinePreviewEnabled" in essCfg)) ? !!essCfg.inlinePreviewEnabled : true
    readonly property bool showInCompactCfg: (essCfg && ("showInCompact" in essCfg)) ? (essCfg.showInCompact !== false) : true
    readonly property bool beingDragged: ("customDragMovingId" in bar) && bar.customDragMovingId === "ess_Notifications"

    // Inline transient notification banner state (matching notifications/SidebarCard.qml)
    property bool notifInitialized: false
    property var knownIds: ({})
    property var transientItem: null
    property bool transientActive: false
    property real transientProgress: transientActive && transientItem !== null && !popup.visible ? 1 : 0
    readonly property real inlineAmount: inlinePreviewCfg ? (transientProgress * (1 - heightProgress)) : 0
    readonly property real previewOpacity: inlineAmount >= 0.54 ? 1 : 0

    Behavior on transientProgress {
        NumberAnimation {
            duration: 180
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.19, 1, 0.22, 1, 1, 1]
        }
    }

    readonly property real sidebarHeight: pondNotifications.Window.window
        ? pondNotifications.Window.window.height
        : Math.max(300, pondNotifications.Screen.height - 20)

    // Deduplicated recent app icons for the sidebar summary pill
    readonly property var recentApps: {
        const seen = new Set()
        const apps = []
        for (const item of center.notifications) {
            const key = `${item.appId}|${item.appName}`
            if (seen.has(key))
                continue
            seen.add(key)
            apps.push({ appName: item.appName, icon: item.icon || item.logo })
            if (apps.length >= 3)
                break
        }
        return apps
    }

    property real now: Date.now()

    function relativeBannerTime(time: real): string {
        const mins = Math.max(0, Math.floor((now - time) / 60000))
        if (mins < 1) return "Now"
        if (mins < 60) return `${mins}m`
        if (mins < 1440) return `${Math.floor(mins / 60)}h`
        return `${Math.floor(mins / 1440)}d`
    }

    function timeLabel(time: real): string {
        return Qt.formatTime(new Date(Number(time)), "h:mm AP")
    }

    function syncTransientNotifications() {
        const list = center.notifications || []
        const nextKnown = ({})
        let newest = null
        for (let i = 0; i < list.length; i++) {
            const item = list[i]
            const key = String(item.id)
            nextKnown[key] = true
            if (notifInitialized && !knownIds[key] && newest === null)
                newest = item
        }
        knownIds = nextKnown
        if (!notifInitialized) {
            notifInitialized = true
            return
        }
        if (transientActive && transientItem !== null && !nextKnown[String(transientItem.id)]) {
            transientActive = false
            transientItem = null
        }
        if (newest !== null && !popup.visible) {
            now = Date.now()
            transientItem = newest
            transientActive = true
            transientTimer.restart()
        }
        if (list.length === 0 && popup.visible)
            popup.close()
    }

    function placePopup() {
        const start = mapToGlobal(0, 0)
        const screen = pondNotifications.Screen
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - 280 - settings.popupGap - 8
            : start.x + cardWidth + settings.popupGap
        const cardCenterY = start.y + height / 2
        const minTop = screen.virtualY + margin
        const maxBottom = screen.virtualY + screen.desktopAvailableHeight - margin
        let py = Math.round(cardCenterY - popup.height / 2)
        py = Math.max(minTop, Math.min(py, maxBottom - popup.height))
        popup.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - popup.width - margin)))
        popup.y = Math.round(py)
    }

    function openCenterPopup() {
        if (!isEnabledOnBar || popup.visible)
            return
        now = Date.now()
        center.refresh()
        if ("activePopup" in bar)
            bar.activePopup = "notifications"
        transientActive = false
        transientTimer.stop()
        placePopup()
        popup.open()
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            if ("activePopup" in bar && bar.activePopup === "notifications")
                bar.activePopup = ""
            return
        }
        openCenterPopup()
    }

    readonly property real baseBarHeight: style.lerp(48, showInCompactCfg ? 48 : 0, heightProgress)
    implicitWidth: cardWidth
    implicitHeight: isEnabledOnBar ? (baseBarHeight + (47 + previewCard.height - 48) * inlineAmount) : 0
    width: implicitWidth
    height: implicitHeight
    visible: isEnabledOnBar && height > 0.5
    enabled: isEnabledOnBar
    opacity: beingDragged ? 0 : (showInCompactCfg ? 1 : (1 - heightProgress))

    Component.onDestruction: popup.hide()

    NotificationCenter {
        id: center
        onNotificationsChanged: pondNotifications.syncTransientNotifications()
        Component.onCompleted: pondNotifications.syncTransientNotifications()
    }

    Timer {
        id: transientTimer
        interval: 8000
        onTriggered: {
            pondNotifications.transientActive = false
            pondNotifications.transientItem = null
        }
    }

    Connections {
        target: pondNotifications.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in pondNotifications.bar && pondNotifications.bar.activePopup !== "notifications" && popup.visible)
                popup.close()
        }
        function onHotkeyToggleRequested(actionId) {
            if (actionId === "notifications")
                pondNotifications.togglePopup()
        }
    }

    Connections {
        target: pondNotifications.Window.window
        function onVisibleChanged() {
            if (!pondNotifications.Window.window?.visible)
                popup.hide()
        }
        function onXChanged() { if (popup.visible) pondNotifications.placePopup() }
        function onYChanged() { if (popup.visible) pondNotifications.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() {
            if (popup.visible)
                pondNotifications.placePopup()
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: popup.visible || pondNotifications.transientActive
        onTriggered: pondNotifications.now = Date.now()
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondNotifications.cardWidth
        height: parent.height
        style: pondNotifications.style
        collapseWidthProgress: pondNotifications.widthProgress

        Item {
            id: primaryBlock

            readonly property real rowWidth: 16 + (pondNotifications.empty ? (pondNotifications.collapseProgress < 0.31 ? 8 + caption.implicitWidth : 0) : (4 + caption.implicitWidth))

            x: Math.round(pondNotifications.style.lerp(16, (card.width - rowWidth) / 2, pondNotifications.widthProgress))
            y: 16
            width: rowWidth
            height: 16
            opacity: pondNotifications.previewOpacity && center.notifications.length === 1 ? 0.5 : 1.0

            Image {
                width: 16
                height: 16
                source: Qt.resolvedUrl("../Shared/assets/bell.svg")
                sourceSize: Qt.size(32, 32)
                opacity: pondNotifications.empty && !pondNotifications.style.translucent ? 0.88 : 1.0
            }

            readonly property real narrowFade: 1.0 - pondNotifications.style.ramp(pondNotifications.collapseProgress, 0.12, 0.30)

            Text {
                id: caption
                x: pondNotifications.empty ? 24 : 20
                anchors.verticalCenter: parent.verticalCenter
                text: pondNotifications.empty ? "Notifications" : String(center.notifications.length)
                visible: !pondNotifications.empty || opacity > 0.001
                color: pondNotifications.empty ? pondNotifications.style.notificationText : "#B7B7B7"
                opacity: (pondNotifications.empty ? primaryBlock.narrowFade : 1.0)
                    * (pondNotifications.empty && !pondNotifications.style.translucent ? 0.6 : 1.0)
                font.family: pondNotifications.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: 13
            }
        }

        Row {
            x: primaryBlock.x + primaryBlock.width + 8
            y: 16
            width: Math.max(0, card.width - x - 8)
            height: 16
            spacing: 7
            clip: true
            opacity: primaryBlock.narrowFade
            visible: !pondNotifications.empty && opacity > 0.001

            PondDivider {
                style: pondNotifications.style
                orientation: Qt.Vertical
                height: 16
                dividerColor: pondNotifications.style.notificationDivider
            }

            Repeater {
                model: pondNotifications.recentApps
                delegate: Image {
                    required property var modelData
                    required property int index
                    width: 16
                    height: 16
                    source: modelData.icon || ""
                    sourceSize: Qt.size(32, 32)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    opacity: index === 0 ? 1.0 : 0.4
                }
            }
        }

        MouseArea {
            id: summaryMouse
            width: parent.width
            height: 48
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    center.openNotificationCenter()
                else
                    pondNotifications.togglePopup()
            }
        }

        // Inline transient notification banner (PondOS notifications/Card.qml inlinePreview)
        Rectangle {
            id: previewCard

            readonly property bool hovered: previewMouse.containsMouse || inlineCloseMouse.containsMouse

            x: 0
            y: 47 + (1 - pondNotifications.previewOpacity) * 4
            width: card.width
            height: Math.min(103, 36 + previewBody.height + 12)
            radius: card.radius
            color: hovered ? pondNotifications.style.inlineHoverFill : pondNotifications.style.inlineFill
            opacity: pondNotifications.previewOpacity
            visible: pondNotifications.transientItem !== null && pondNotifications.inlineAmount > 0.01
            enabled: visible && pondNotifications.inlineAmount > 0.5
            antialiasing: true

            Behavior on color { ColorAnimation { duration: pondNotifications.style.controlDuration; easing.type: Easing.OutCubic } }

            Text {
                id: previewTime
                anchors.right: parent.right
                anchors.rightMargin: 12
                y: 12
                text: pondNotifications.transientItem ? pondNotifications.relativeBannerTime(pondNotifications.transientItem.time) : ""
                color: pondNotifications.style.notificationText
                opacity: 0.5
                font.family: pondNotifications.style.bodyFontFamily
                font.pixelSize: 13
            }

            Text {
                x: 12
                y: 12
                width: Math.max(0, previewTime.x - x - 8)
                text: pondNotifications.transientItem
                    ? (pondNotifications.transientItem.title || pondNotifications.transientItem.appName || "")
                    : ""
                textFormat: Text.PlainText
                color: pondNotifications.style.notificationText
                opacity: 0.5
                elide: Text.ElideRight
                font.family: pondNotifications.style.bodyFontFamily
                font.pixelSize: 13
            }

            Text {
                id: previewBody
                x: 12
                y: 36
                width: parent.width - 24
                height: Math.min(57, Math.max(19, implicitHeight))
                text: pondNotifications.transientItem
                    ? (pondNotifications.transientItem.body || pondNotifications.transientItem.title || "")
                    : ""
                textFormat: Text.PlainText
                color: pondNotifications.style.notificationText
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.family: pondNotifications.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: 13
                lineHeightMode: Text.FixedHeight
                lineHeight: 19
            }

            MouseArea {
                id: previewMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (pondNotifications.transientItem)
                        center.activate(pondNotifications.transientItem.id)
                    pondNotifications.transientActive = false
                    pondNotifications.transientItem = null
                    transientTimer.stop()
                }
            }
        }
    }

    // Compact close (X) button centered on the right edge of the inline banner (PondOS SidebarCard.qml)
    Rectangle {
        id: inlineClose
        x: card.width - width / 2
        y: 60
        z: 3
        width: 16
        height: 16
        radius: pondNotifications.style.radiusXs
        antialiasing: true
        color: inlineCloseMouse.containsMouse ? pondNotifications.style.menuCardHover : pondNotifications.style.menuCard
        opacity: previewCard.hovered && pondNotifications.inlineAmount > 0.7 ? 1 : 0
        visible: opacity > 0.001

        Behavior on color { ColorAnimation { duration: pondNotifications.style.controlDuration; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: pondNotifications.style.controlDuration; easing.type: Easing.OutCubic } }

        Image {
            anchors.centerIn: parent
            width: 12
            height: 12
            source: Qt.resolvedUrl("../Shared/assets/close.svg")
            sourceSize: Qt.size(24, 24)
        }

        MouseArea {
            id: inlineCloseMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (pondNotifications.transientItem)
                    center.dismiss(pondNotifications.transientItem.id)
                pondNotifications.transientActive = false
                pondNotifications.transientItem = null
                transientTimer.stop()
            }
        }
    }

    // PondOS Notification Center Flyout (matching notifications/CenterWindow.qml & notifications/Card.qml)
    BackdropPopup {
        id: popup

        property real reveal: 0

        readonly property int itemCount: center.notifications.length
        readonly property bool listMode: itemCount >= 2
        readonly property real maxPanelHeight: Math.min(647, Math.max(200, pondNotifications.sidebarHeight - 20))
        readonly property real topPad: (!listMode && itemCount === 1) ? 8 : 0
        readonly property real singleCardHeight: notifList.contentHeight > 0 ? notifList.contentHeight : 76
        readonly property real panelHeight: itemCount === 0
            ? 76
            : (listMode
                ? Math.min(60 + (notifList.contentHeight > 0 ? notifList.contentHeight : itemCount * 92), maxPanelHeight)
                : Math.max(76, Math.min(108, singleCardHeight)))

        title: "Notifications"
        width: 288
        height: topPad + panelHeight
        anchor: pondNotifications
        font: pondNotifications.theme.popup.font
        theme: pondNotifications.theme
        backdropItem: notifSurface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: pondNotifications.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: pondNotifications.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                if ("activePopup" in pondNotifications.bar && pondNotifications.bar.activePopup === "notifications")
                    pondNotifications.bar.activePopup = ""
            }
        }

        Item {
            anchors.fill: parent
            opacity: popup.reveal
            transform: Translate { x: -(1 - popup.reveal) * 4 }

            PondPanelSurface {
                id: notifSurface

                x: 0
                y: popup.topPad
                width: 280
                height: popup.panelHeight
                style: pondNotifications.style
                borderRadius: pondNotifications.style.panelRadius
                // Original: gradient only in list mode (>= 2); single notification is the flat panelSurface
                stops: popup.listMode ? pondNotifications.style.panelStops : []

                // Empty state (when clicked with 0 notifications)
                Text {
                    anchors.centerIn: parent
                    visible: popup.itemCount === 0
                    text: center.allowed ? "No new notifications" : "Notifications disabled in Windows"
                    color: pondNotifications.style.notificationText
                    opacity: 0.55
                    font.family: pondNotifications.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: pondNotifications.style.fontBody
                }

                // Header (shown only when >= 2 notifications)
                Text {
                    x: pondNotifications.style.spaceLg
                    y: pondNotifications.style.spaceLg
                    height: 28
                    visible: popup.listMode
                    text: `${popup.itemCount} Notifications`
                    color: pondNotifications.style.notificationTitle
                    font.family: pondNotifications.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: pondNotifications.style.fontSectionTitle
                }

                Text {
                    id: clearAllBtn
                    anchors.right: parent.right
                    anchors.rightMargin: pondNotifications.style.spaceLg
                    y: 21
                    height: 19
                    visible: popup.listMode
                    text: "Clear all"
                    color: pondNotifications.style.notificationText
                    opacity: clearAllMouse.containsMouse ? 1.0 : 0.5
                    font.family: pondNotifications.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: pondNotifications.style.fontBody

                    Behavior on opacity { NumberAnimation { duration: pondNotifications.style.controlDuration; easing.type: Easing.OutCubic } }

                    MouseArea {
                        id: clearAllMouse
                        anchors.fill: parent
                        anchors.margins: -8
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            center.clearAll()
                            popup.close()
                        }
                    }
                }

                PondDivider {
                    x: pondNotifications.style.spaceLg
                    y: 60
                    width: 248
                    visible: popup.listMode
                    style: pondNotifications.style
                    dividerColor: pondNotifications.style.notificationDivider
                }
            }

            ListView {
                id: notifList

                x: 0
                y: popup.listMode ? 52 : 0
                topMargin: popup.listMode ? 8 : popup.topPad
                width: 288
                height: Math.max(0, popup.height - y)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                visible: popup.itemCount > 0
                interactive: contentHeight > height
                model: center.notifications
                ScrollBar.vertical: ScrollBar {
                    policy: notifList.contentHeight > notifList.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                }

                delegate: Item {
                    id: rowCard

                    required property var modelData
                    required property int index

                    readonly property bool hovered: rowMouse.containsMouse || rowCloseMouse.containsMouse
                    readonly property real cardHeight: Math.max(76, Math.min(108, rowBody.y + rowBody.height + 16))

                    width: 288
                    height: cardHeight
                    z: rowCard.hovered ? 5 : 0

                    // Hover highlight pill (inset 4px inside 280px card -> radius 12 concentric)
                    Rectangle {
                        x: pondNotifications.style.spaceXs
                        y: pondNotifications.style.spaceXs
                        width: 272
                        height: Math.max(0, rowCard.cardHeight - pondNotifications.style.spaceSm)
                        radius: pondNotifications.style.rowRadius
                        color: pondNotifications.style.notificationHover
                        opacity: rowCard.hovered ? 1 : 0
                        antialiasing: true
                        Behavior on opacity { NumberAnimation { duration: pondNotifications.style.controlDuration; easing.type: Easing.OutCubic } }
                    }

                    Image {
                        x: 16
                        y: 16
                        width: 16
                        height: 16
                        visible: (rowCard.modelData.icon || rowCard.modelData.logo || "") !== ""
                        source: rowCard.modelData.icon || rowCard.modelData.logo || ""
                        sourceSize: Qt.size(32, 32)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }

                    Text {
                        id: rowTime
                        x: 280 - 16 - width
                        y: 16
                        height: 16
                        text: pondNotifications.timeLabel(rowCard.modelData.time)
                        color: pondNotifications.style.notificationText
                        opacity: 0.5
                        font.family: pondNotifications.style.bodyFontFamily
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        x: (rowCard.modelData.icon || rowCard.modelData.logo || "") !== "" ? 36 : 16
                        y: 16
                        width: Math.max(0, rowTime.x - x - 8)
                        height: 16
                        text: rowCard.modelData.title || rowCard.modelData.appName || ""
                        textFormat: Text.PlainText
                        color: pondNotifications.style.notificationText
                        opacity: 0.5
                        elide: Text.ElideRight
                        font.family: pondNotifications.style.bodyFontFamily
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        id: rowBody
                        x: 16
                        y: 44
                        width: 248
                        height: Math.min(48, Math.max(16, Math.round(implicitHeight / 16) * 16))
                        text: rowCard.modelData.body || rowCard.modelData.title || ""
                        textFormat: Text.PlainText
                        color: pondNotifications.style.notificationText
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        font.family: pondNotifications.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: 13
                        lineHeightMode: Text.FixedHeight
                        lineHeight: 16
                    }

                    PondDivider {
                        x: pondNotifications.style.spaceLg
                        y: rowCard.cardHeight - 1
                        width: 248
                        visible: popup.listMode && rowCard.index < popup.itemCount - 1
                        style: pondNotifications.style
                        dividerColor: pondNotifications.style.notificationDivider
                    }

                    MouseArea {
                        id: rowMouse
                        width: 280
                        height: rowCard.cardHeight
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            center.activate(rowCard.modelData.id)
                            popup.close()
                        }
                    }

                    // Floating 24x24 CloseButton on hover straddling the top-right corner
                    Rectangle {
                        id: rowCloseBtn
                        x: 264
                        y: -8
                        z: 2
                        width: 24
                        height: 24
                        radius: pondNotifications.style.radiusXs
                        color: rowCloseMouse.containsMouse
                            ? pondNotifications.style.notificationCloseHover
                            : pondNotifications.style.notificationCloseFill
                        opacity: rowCard.hovered ? 1 : 0
                        visible: opacity > 0.001
                        enabled: opacity > 0.5
                        antialiasing: true

                        Behavior on opacity { NumberAnimation { duration: pondNotifications.style.controlDuration; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: pondNotifications.style.controlDuration; easing.type: Easing.OutCubic } }

                        PondIcon {
                            anchors.centerIn: parent
                            style: pondNotifications.style
                            size: 16
                            source: Qt.resolvedUrl("../Shared/assets/close.svg")
                            tinted: pondNotifications.style.translucent
                            forceTint: pondNotifications.style.translucent
                            tintColor: rowCloseMouse.containsMouse
                                ? pondNotifications.style.dismissHoverGlyph
                                : pondNotifications.style.dismissGlyph
                        }

                        MouseArea {
                            id: rowCloseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: center.dismiss(rowCard.modelData.id)
                        }
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../PondShared"

// PondOS Minimap component adapted as a YASB 3.0 Taskbar & Virtual Desktop widget.
Item {
    id: minimap

    component Settings: QtObject {
        required property Theme theme

        property bool onlyThisScreen: false
        property bool strictFiltering: true
        property bool grouping: true
        property list<string> ignoreClasses: []
        property list<string> ignoreProcesses: []
        property list<string> ignoreTitles: []
        property int minimumRows: 3
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: minimap.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: minimap.theme
        overrideName: ("activePondTheme" in minimap.bar) ? minimap.bar.activePondTheme : ""
    }

    readonly property bool isPondMinimap: true
    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    readonly property int controlSize: 40
    readonly property int collapsedControlSize: 32
    readonly property int controlGap: 8
    readonly property int rowGap: 10
    readonly property int controlPitch: controlSize + controlGap
    readonly property int rowPitch: controlSize + rowGap
    readonly property int contentPadding: 10

    // Separate live apps on the current virtual desktop vs all desktops
    TaskbarApps {
        id: currentApps
        screenName: minimap.settings.onlyThisScreen ? minimap.bar.screenName : ""
        onlyVisible: true
        strictFiltering: minimap.settings.strictFiltering
        ignoreClasses: minimap.settings.ignoreClasses
        ignoreProcesses: minimap.settings.ignoreProcesses
        ignoreTitles: minimap.settings.ignoreTitles
    }

    TaskbarApps {
        id: allApps
        screenName: minimap.settings.onlyThisScreen ? minimap.bar.screenName : ""
        onlyVisible: false
        strictFiltering: minimap.settings.strictFiltering
        ignoreClasses: minimap.settings.ignoreClasses
        ignoreProcesses: minimap.settings.ignoreProcesses
        ignoreTitles: minimap.settings.ignoreTitles
    }

    property int pendingSwitchDesktop: 0

    function createAndSwitch(targetNum: int) {
        pendingSwitchDesktop = targetNum
        vdesktops.create()
        if (vdesktops.desktops.length >= targetNum) {
            pendingSwitchDesktop = 0
            vdesktops.switchTo(targetNum)
        }
    }

    VirtualDesktops {
        id: vdesktops
        onDesktopsChanged: {
            if (minimap.pendingSwitchDesktop > 0 && desktops.length >= minimap.pendingSwitchDesktop) {
                const target = minimap.pendingSwitchDesktop
                minimap.pendingSwitchDesktop = 0
                switchTo(target)
            }
        }
    }

    LaunchpadApps {
        id: appLibrary
    }

    // Build flat app/window items for the current desktop or spatial grid
    function buildButtons(appSource: var): var {
        const list = []
        const pinned = []
        const others = []
        for (const app of appSource.apps) {
            const target = app.pinned ? pinned : others
            if (minimap.settings.grouping || app.windows.length === 0) {
                const win = app.windows.find(w => w.active) ?? app.windows[0] ?? null
                target.push({
                    key: app.id,
                    appId: app.id,
                    name: win?.title || app.name,
                    appName: app.name,
                    icon: (app.pinned || !win) ? app.icon : win.icon,
                    windows: app.windows,
                    hwnd: win ? win.hwnd : 0,
                    running: app.windows.length > 0,
                    active: win ? (win.active && !win.minimized) : false,
                    flashing: app.windows.some(w => w.flashing),
                    pinned: app.pinned
                })
            } else {
                for (const w of app.windows) {
                    target.push({
                        key: `win:${w.hwnd}`,
                        appId: app.id,
                        name: w.title || app.name,
                        appName: app.name,
                        icon: w.icon || app.icon,
                        windows: [w],
                        hwnd: w.hwnd,
                        running: true,
                        active: w.active && !w.minimized,
                        flashing: w.flashing,
                        pinned: app.pinned
                    })
                }
            }
        }
        return pinned.concat(others)
    }

    readonly property var activeButtons: buildButtons(currentApps)
    readonly property var allButtons: buildButtons(allApps)

    // Spatial rows:
    // - Always map each Windows Virtual Desktop to 1 row (with minimumRows visual slots).
    // - The active desktop row displays all its taskbar apps in 1 horizontally scrollable row.
    // - Inactive desktop rows (Desktop 2, 3, ...) can be clicked to switch to that desktop (or create if placeholder).
    readonly property bool multiDesktopMode: vdesktops.desktops.length > 1

    readonly property var spatialRows: {
        const rows = []
        const dlist = vdesktops.desktops
        if (dlist && dlist.length > 0) {
            for (let i = 0; i < dlist.length; i++) {
                const d = dlist[i]
                const isCurr = d.number === vdesktops.current
                rows.push({
                    number: d.number,
                    name: d.name || `Desktop ${d.number}`,
                    active: isCurr,
                    populated: isCurr ? (activeButtons.length > 0) : d.populated,
                    items: isCurr ? activeButtons : [],
                    isPlaceholderRow: false
                })
            }
        } else {
            rows.push({
                number: 1,
                name: "Desktop 1",
                active: true,
                populated: activeButtons.length > 0,
                items: activeButtons,
                isPlaceholderRow: false
            })
        }
        // Always add 1 trailing placeholder row to create the next desktop (e.g. 1 desktop -> 2 rows, 2 desktops -> 3 rows)
        rows.push({
            number: rows.length + 1,
            name: `Desktop ${rows.length + 1}`,
            active: false,
            populated: false,
            items: [],
            isPlaceholderRow: true
        })
        return rows
    }

    readonly property real expandedNaturalHeight: contentPadding * 2
        + spatialRows.length * controlSize
        + Math.max(0, spatialRows.length - 1) * rowGap

    readonly property real collapsedNaturalHeight: {
        let h = 8 // 4px top + 4px bottom padding
        for (let i = 0; i < spatialRows.length; i++) {
            const r = spatialRows[i]
            const visibleApps = Math.min(4, r.items.length)
            const rowH = (r.active && visibleApps > 0)
                ? (38 + visibleApps * (collapsedControlSize + 6))
                : 40
            h += rowH + (i > 0 ? 6 : 0)
        }
        return Math.max(48, h)
    }

    readonly property real maxAvailableHeight: ("availableMinimapHeight" in bar) ? bar.availableMinimapHeight : 480
    readonly property real naturalHeight: style.lerp(expandedNaturalHeight, collapsedNaturalHeight, heightProgress)
    readonly property real targetHeight: Math.min(maxAvailableHeight, naturalHeight)

    function activateItem(itemData: var) {
        if (!itemData)
            return
        if (!itemData.running) {
            allApps.launch(itemData.appId)
            return
        }
        if (itemData.windows.length === 1) {
            allApps.activate(itemData.windows[0].hwnd)
            return
        }
        const idx = itemData.windows.findIndex(w => w.active)
        allApps.activate(itemData.windows[(idx + 1) % itemData.windows.length].hwnd)
    }

    function openLauncherPopup() {
        if (launcherPopup.visible) {
            launcherPopup.close()
            return
        }
        searchField.text = ""
        if ("activePopup" in bar)
            bar.activePopup = "minimap-launcher"
        const start = mapToGlobal(0, 0)
        const screen = minimap.Screen
        const px = bar.edge === "right" ? start.x - launcherPopup.width - settings.popupGap : start.x + cardWidth + settings.popupGap
        const py = Math.max(screen.virtualY + 10, Math.min(start.y, screen.virtualY + screen.desktopAvailableHeight - launcherPopup.height - 10))
        launcherPopup.x = Math.round(px)
        launcherPopup.y = Math.round(py)
        launcherPopup.open()
        Qt.callLater(() => searchField.focusEditor())
    }

    implicitWidth: cardWidth
    implicitHeight: targetHeight
    width: implicitWidth
    height: targetHeight

    Component.onDestruction: launcherPopup.hide()

    Connections {
        target: minimap.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in minimap.bar && minimap.bar.activePopup !== "minimap-launcher" && launcherPopup.visible)
                launcherPopup.close()
        }
    }

    Connections {
        target: minimap.Window.window
        function onVisibleChanged() {
            if (!minimap.Window.window?.visible)
                launcherPopup.hide()
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: minimap.cardWidth
        height: parent.height
        style: minimap.style
        radius: minimap.style.translucent ? minimap.style.lerp(12, minimap.style.cardRadius, minimap.widthProgress) : minimap.style.cardRadius
        contentClipped: true

        // Expanded Minimap Grid
        Flickable {
            id: expandedScroll

            anchors.fill: parent
            contentHeight: expandedColumn.implicitHeight + minimap.contentPadding * 2
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            opacity: minimap.collapseProgress < 0.56 ? 1 : 0
            visible: opacity > 0.001

            HoverHandler {
                id: cardHoverHandler
            }

            Column {
                id: expandedColumn

                x: 0
                y: minimap.contentPadding
                width: expandedScroll.width
                spacing: minimap.rowGap

                Repeater {
                    model: minimap.spatialRows

                    delegate: Item {
                        id: rowItem

                        required property var modelData
                        required property int index

                        property int windowStart: 0
                        readonly property var rowItems: modelData.items
                        readonly property int slotCount: Math.max(3, rowItems.length + 1)
                        readonly property bool isRowActive: modelData.active
                        readonly property int maxScrollStart: Math.max(0, (rowHover.hovered ? slotCount : rowItems.length) - 3)

                        onRowItemsChanged: {
                            if (windowStart > maxScrollStart)
                                windowStart = maxScrollStart
                        }

                        width: expandedColumn.width
                        height: minimap.controlSize

                        HoverHandler {
                            id: rowHover
                        }

                        // Active row highlight pill
                        Rectangle {
                            x: 5
                            y: -minimap.rowGap / 2
                            width: Math.max(0, parent.width - 10)
                            height: minimap.rowPitch
                            radius: 10
                            color: rowItem.isRowActive ? minimap.style.workspaceActive : "transparent"

                            Behavior on color {
                                ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }
                        }

                        // Clicking empty row area switches desktop, middle-click deletes desktop, right-click creates one
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.MiddleButton) {
                                    if (!rowItem.modelData.isPlaceholderRow && vdesktops.desktops.length > 1)
                                        vdesktops.remove(rowItem.modelData.number)
                                } else if (mouse.button === Qt.RightButton) {
                                    vdesktops.create()
                                } else if (!rowItem.modelData.isPlaceholderRow) {
                                    vdesktops.switchTo(rowItem.modelData.number)
                                } else {
                                    minimap.createAndSwitch(rowItem.modelData.number)
                                }
                            }
                        }

                        // Horizontal scroll wheel inside active row with >3 items
                        WheelHandler {
                            enabled: rowItem.isRowActive && rowItem.maxScrollStart > 0
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: event => {
                                event.accepted = true
                                const maxStart = rowItem.maxScrollStart
                                if (event.angleDelta.y < 0 || event.angleDelta.x < 0)
                                    rowItem.windowStart = Math.min(maxStart, rowItem.windowStart + 1)
                                else if (event.angleDelta.y > 0 || event.angleDelta.x > 0)
                                    rowItem.windowStart = Math.max(0, rowItem.windowStart - 1)
                            }
                        }

                        // 3-column circular window viewport
                        Item {
                            x: minimap.contentPadding
                            width: 3 * minimap.controlSize + 2 * minimap.controlGap
                            height: parent.height
                            clip: true

                            Item {
                                x: -rowItem.windowStart * minimap.controlPitch
                                width: rowItem.slotCount * minimap.controlPitch - minimap.controlGap
                                height: parent.height

                                Behavior on x {
                                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                                }

                                Repeater {
                                    model: rowItem.slotCount

                                    delegate: Item {
                                        id: slotItem

                                        required property int index

                                        readonly property bool hasWin: index < rowItem.rowItems.length
                                        readonly property bool isAddSlot: index === rowItem.rowItems.length
                                        readonly property bool plusVisible: isAddSlot && rowHover.hovered
                                        readonly property var winData: hasWin ? rowItem.rowItems[index] : null
                                        readonly property bool emptyActiveRing: index === 0 && rowItem.rowItems.length === 0 && rowItem.isRowActive

                                        x: index * minimap.controlPitch
                                        width: minimap.controlSize
                                        height: minimap.controlSize

                                        // Empty active ring (PondOS look when active workspace has 0 windows)
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: slotItem.emptyActiveRing && !slotItem.plusVisible
                                            radius: width / 2
                                            color: "transparent"
                                            border.width: 1
                                            border.color: minimap.style.workspaceActiveRing
                                            antialiasing: true

                                            Image {
                                                anchors.centerIn: parent
                                                width: 16
                                                height: 16
                                                source: Qt.resolvedUrl("../PondShared/assets/navigation/plus.svg")
                                                sourceSize: Qt.size(32, 32)
                                            }
                                        }

                                        // Placeholder dot "•"
                                        Rectangle {
                                            anchors.centerIn: parent
                                            visible: !slotItem.hasWin && !slotItem.emptyActiveRing && !slotItem.plusVisible
                                            width: 4
                                            height: 4
                                            radius: 2
                                            color: minimap.style.workspacePlaceholder
                                        }

                                        // Live app/window circular icon
                                        Item {
                                            anchors.fill: parent
                                            visible: slotItem.hasWin

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: width / 2
                                                antialiasing: true
                                                color: slotItem.winData?.active ? Qt.alpha(minimap.style.accent, 0.16)
                                                    : winMouse.containsMouse ? minimap.style.workspaceHover
                                                    : "transparent"
                                                border.width: slotItem.winData?.active ? 1.5 : (winMouse.containsMouse ? 0 : 1)
                                                border.color: slotItem.winData?.flashing ? minimap.theme.colors.critical
                                                    : slotItem.winData?.active ? minimap.style.accent
                                                    : minimap.style.workspaceOutline

                                                Behavior on color {
                                                    ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            Image {
                                                anchors.centerIn: parent
                                                width: 18
                                                height: 18
                                                source: (slotItem.winData?.icon ?? "").startsWith("image://icon/")
                                                    ? slotItem.winData.icon.replace(/\/\d+$/, "/" + allApps.iconRevision)
                                                    : (slotItem.winData?.icon ?? "")
                                                sourceSize: Qt.size(36, 36)
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: true
                                                smooth: true
                                                opacity: (slotItem.winData?.running ?? false) ? 1.0 : 0.65
                                            }

                                            // Subtle running dot when app is open
                                            Rectangle {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.bottom: parent.bottom
                                                anchors.bottomMargin: 3
                                                width: slotItem.winData?.active ? 8 : 4
                                                height: 2
                                                radius: 1
                                                visible: !!(slotItem.winData?.running)
                                                color: slotItem.winData?.active ? minimap.style.accent : Qt.alpha(minimap.style.text, 0.55)
                                            }

                                            ToolTip.visible: winMouse.containsMouse && (slotItem.winData?.name ?? "") !== ""
                                            ToolTip.delay: 450
                                            ToolTip.text: slotItem.winData?.name ?? ""

                                            MouseArea {
                                                id: winMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                                onClicked: mouse => {
                                                    if (!slotItem.winData)
                                                        return
                                                    if (mouse.button === Qt.MiddleButton) {
                                                        if (slotItem.winData.running && slotItem.winData.hwnd)
                                                            allApps.close(slotItem.winData.hwnd)
                                                        else
                                                            allApps.launch(slotItem.winData.appId)
                                                    } else if (mouse.button === Qt.RightButton) {
                                                        if (slotItem.winData.pinned)
                                                            allApps.unpin(slotItem.winData.appId)
                                                        else if (!slotItem.winData.appId.startsWith("window:"))
                                                            allApps.pin(slotItem.winData.appId)
                                                    } else {
                                                        minimap.activateItem(slotItem.winData)
                                                    }
                                                }
                                            }
                                        }

                                        // PondOS '+' launcher button on hover
                                        Item {
                                            anchors.fill: parent
                                            visible: opacity > 0.001
                                            opacity: slotItem.plusVisible ? 1 : 0
                                            scale: slotItem.plusVisible ? 1 : 0.7

                                            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: width / 2
                                                color: plusMouse.containsMouse ? minimap.style.workspaceHover : "transparent"
                                                border.width: plusMouse.containsMouse ? 0 : 1
                                                border.color: minimap.style.workspaceOutline
                                            }

                                            Image {
                                                anchors.centerIn: parent
                                                width: 16
                                                height: 16
                                                source: Qt.resolvedUrl("../PondShared/assets/navigation/plus.svg")
                                                sourceSize: Qt.size(32, 32)
                                            }

                                            MouseArea {
                                                id: plusMouse
                                                anchors.fill: parent
                                                enabled: slotItem.plusVisible
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: minimap.openLauncherPopup()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Workspace / row number pill on left edge hover
                        Rectangle {
                            x: 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 14
                            height: 20
                            radius: 7
                            visible: cardHoverHandler.hovered && !rowItem.modelData.isPlaceholderRow
                            color: Qt.alpha(minimap.style.surface, 0.85)
                            border.width: 1
                            border.color: minimap.style.sidebarInnerOutline

                            Text {
                                anchors.centerIn: parent
                                text: rowItem.modelData.number
                                color: minimap.style.text
                                font.family: minimap.style.monoFontFamily
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }
        }

        // Collapsed 48px vertical workspace / window stack
        Flickable {
            id: collapsedScroll

            anchors.fill: parent
            contentHeight: collapsedColumn.implicitHeight + 12
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            opacity: minimap.collapseProgress >= 0.56 ? 1 : 0
            visible: opacity > 0.001

            Column {
                id: collapsedColumn

                x: 0
                y: 4
                width: collapsedScroll.width
                spacing: 6

                Repeater {
                    model: minimap.spatialRows

                    delegate: Item {
                        id: cRow

                        required property var modelData
                        readonly property var cItems: modelData.items
                        readonly property int visibleApps: Math.min(4, cItems.length)
                        readonly property int cHeight: (modelData.active && visibleApps > 0)
                            ? (38 + visibleApps * (minimap.collapsedControlSize + 6))
                            : 40

                        width: collapsedColumn.width
                        height: cHeight

                        Rectangle {
                            x: 4
                            width: parent.width - 8
                            height: parent.height
                            radius: 12
                            color: cRow.modelData.active ? minimap.style.workspaceCollapsedActive
                                : cRowMouse.containsMouse ? minimap.style.workspaceHover : "transparent"
                        }

                        MouseArea {
                            id: cRowMouse
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.MiddleButton) {
                                    if (!cRow.modelData.isPlaceholderRow && vdesktops.desktops.length > 1)
                                        vdesktops.remove(cRow.modelData.number)
                                } else if (mouse.button === Qt.RightButton) {
                                    vdesktops.create()
                                } else if (!cRow.modelData.isPlaceholderRow) {
                                    vdesktops.switchTo(cRow.modelData.number)
                                } else {
                                    minimap.createAndSwitch(cRow.modelData.number)
                                }
                            }
                        }

                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: (!cRow.modelData.active && !cRow.modelData.populated) ? parent.verticalCenter : undefined
                            y: (!cRow.modelData.active && !cRow.modelData.populated) ? 0 : 10
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                height: 16
                                verticalAlignment: Text.AlignVCenter
                                text: cRow.modelData.number < 10 ? `0${cRow.modelData.number}` : String(cRow.modelData.number)
                                color: minimap.style.sidebarForeground
                                opacity: cRow.modelData.active ? 1.0 : 0.5
                                font.family: minimap.style.monoFontFamily
                                font.pixelSize: 13
                            }

                            // Dots when inactive & populated
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 3
                                visible: !cRow.modelData.active && cRow.modelData.populated

                                Repeater {
                                    model: Math.min(3, Math.max(1, cRow.cItems.length))
                                    delegate: Rectangle {
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: minimap.style.text
                                        opacity: 0.45
                                    }
                                }
                            }
                        }

                        // Active row window icons stacked vertically (max 4 visible, scrollable when > 4)
                        Flickable {
                            id: cAppScroll
                            x: 0
                            y: 34
                            width: parent.width
                            height: cRow.visibleApps > 0 ? (cRow.visibleApps * (minimap.collapsedControlSize + 6) - 6) : 0
                            contentWidth: width
                            contentHeight: cAppCol.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: cRow.cItems.length > 4
                            visible: cRow.modelData.active && cRow.cItems.length > 0

                            Column {
                                id: cAppCol
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 6

                                Repeater {
                                    model: cRow.cItems
                                    delegate: Item {
                                        id: cWin
                                        required property var modelData
                                        width: minimap.collapsedControlSize
                                        height: minimap.collapsedControlSize

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: width / 2
                                            color: cWin.modelData.active ? Qt.alpha(minimap.style.accent, 0.16)
                                                : cWinMouse.containsMouse ? minimap.style.workspaceHover : "transparent"
                                            border.width: cWin.modelData.active ? 1.5 : 1
                                            border.color: cWin.modelData.active ? minimap.style.accent : minimap.style.workspaceOutline
                                        }

                                        Image {
                                            anchors.centerIn: parent
                                            width: 16
                                            height: 16
                                            source: (cWin.modelData.icon ?? "").startsWith("image://icon/")
                                                ? cWin.modelData.icon.replace(/\/\d+$/, "/" + allApps.iconRevision)
                                                : (cWin.modelData.icon ?? "")
                                            sourceSize: Qt.size(32, 32)
                                            fillMode: Image.PreserveAspectFit
                                        }

                                        MouseArea {
                                            id: cWinMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: minimap.activateItem(cWin.modelData)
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

    // Quick Launcher popup opened by PondOS '+' slot in Minimap
    BackdropPopup {
        id: launcherPopup

        property real reveal: 0
        readonly property var filteredApps: {
            const q = searchField.text.trim().toLowerCase()
            const list = []
            for (const app of appLibrary.apps) {
                if (!q || app.name.toLowerCase().includes(q))
                    list.push(app)
                if (list.length >= 24)
                    break
            }
            return list
        }

        title: "Launch App"
        width: 316
        height: 360
        anchor: minimap
        font: minimap.theme.popup.font
        theme: minimap.theme
        backdropItem: launcherSurface
        enter: NumberAnimation { target: launcherPopup; property: "reveal"; to: 1; duration: minimap.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: launcherPopup; property: "reveal"; to: 0; duration: minimap.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                if ("activePopup" in minimap.bar && minimap.bar.activePopup === "minimap-launcher")
                    minimap.bar.activePopup = ""
            }
        }

        PondPanelSurface {
            id: launcherSurface

            anchors.fill: parent
            style: minimap.style
            opacity: launcherPopup.reveal
            scale: 0.92 + launcherPopup.reveal * 0.08
            transformOrigin: Item.TopLeft

            Text {
                x: 20
                y: 18
                text: "Apps"
                color: minimap.style.text
                font.family: minimap.style.titleFontFamily
                font.pixelSize: 20
            }

            PondField {
                id: searchField
                x: 20
                y: 54
                style: minimap.style
                placeholderText: "Search installed apps..."
                onAccepted: {
                    if (launcherPopup.filteredApps.length > 0) {
                        appLibrary.launch(launcherPopup.filteredApps[0].id)
                        launcherPopup.close()
                    }
                }
            }

            ListView {
                x: 8
                y: 108
                width: parent.width - 16
                height: parent.height - 116
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: launcherPopup.filteredApps
                ScrollBar.vertical: ScrollBar {}

                delegate: Item {
                    id: appRow
                    required property var modelData
                    width: ListView.view.width
                    height: 40

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: appRowHover.hovered ? minimap.style.drawerRowHover : "transparent"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        Image {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            source: appRow.modelData.icon.replace(/\/\d+$/, "/" + appLibrary.iconRevision)
                            sourceSize: Qt.size(40, 40)
                            fillMode: Image.PreserveAspectFit
                        }

                        Text {
                            Layout.fillWidth: true
                            text: appRow.modelData.name
                            elide: Text.ElideRight
                            color: minimap.style.text
                            font.family: minimap.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 13
                        }
                    }

                    HoverHandler { id: appRowHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            appLibrary.launch(appRow.modelData.id)
                            launcherPopup.close()
                        }
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS Todo List widget:
// - Displays pending/completed task summary and completion bar in the sidebar
// - Adapts cleanly between expanded (156px) and collapsed (48px) sidebar modes
// - Click to open TodoPopup for adding, toggling, removing, and clearing tasks
Item {
    id: pondTodo

    component Settings: QtObject {
        required property Theme theme
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondTodo.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondTodo.theme
        overrideName: ("activePondTheme" in pondTodo.bar) ? pondTodo.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    DataFolder {
        id: dataFolder
    }

    readonly property string todoFile: dataFolder.file("todos.json")
    property var todos: []

    readonly property int totalCount: todos.length
    readonly property int doneCount: {
        let c = 0
        for (let i = 0; i < todos.length; i++) {
            if (todos[i] && todos[i].done)
                c++
        }
        return c
    }
    readonly property int pendingCount: Math.max(0, totalCount - doneCount)
    readonly property real completionRatio: totalCount > 0 ? (doneCount / totalCount) : 0

    function loadTodos() {
        const raw = FileStore.read(todoFile)
        if (!raw || raw.trim().length === 0) {
            todos = []
            return
        }
        try {
            const parsed = JSON.parse(raw)
            if (Array.isArray(parsed)) {
                todos = parsed.filter(it => it && typeof it.text === "string").map(it => ({
                    id: String(it.id || (Date.now() + "_" + Math.random())),
                    text: String(it.text),
                    done: !!it.done
                }))
            }
        } catch (e) {
            todos = []
        }
    }

    function saveTodos(nextList: var) {
        todos = nextList
        FileStore.write(todoFile, JSON.stringify(nextList, null, 2))
    }

    function addTodo(rawText: string) {
        const clean = (rawText || "").trim()
        if (clean.length === 0)
            return
        const next = todos.slice()
        next.unshift({
            id: String(Date.now()) + "_" + Math.floor(Math.random() * 10000),
            text: clean,
            done: false
        })
        saveTodos(next)
    }

    function toggleTodo(itemId: string) {
        const next = todos.map(it => it.id === itemId ? { id: it.id, text: it.text, done: !it.done } : it)
        saveTodos(next)
    }

    function removeTodo(itemId: string) {
        const next = todos.filter(it => it.id !== itemId)
        saveTodos(next)
    }

    function clearCompleted() {
        const next = todos.filter(it => !it.done)
        saveTodos(next)
    }

    property var todoPopup: null

    function placePopup(pop: var) {
        const start = mapToGlobal(0, 0)
        const screen = pondTodo.Screen
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - pop.width - settings.popupGap
            : start.x + cardWidth + settings.popupGap
        let py = start.y
        py = Math.max(screen.virtualY + margin, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - pop.height - margin))
        pop.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - pop.width - margin)))
        pop.y = Math.round(py)
    }

    function ensureTodoPopup() {
        if (todoPopup)
            return todoPopup
        const comp = Qt.createComponent(Qt.resolvedUrl("TodoPopup.qml"))
        if (comp.status !== Component.Ready) {
            console.warn("TodoPopup load error:", comp.errorString())
            return null
        }
        todoPopup = comp.createObject(pondTodo, {
            anchor: pondTodo,
            theme: pondTodo.theme,
            font: pondTodo.theme.popup.font,
            style: pondTodo.style,
            todoWidget: pondTodo,
            openDuration: pondTodo.settings.popupOpenDuration,
            closeDuration: pondTodo.settings.popupCloseDuration
        })
        return todoPopup
    }

    function togglePopup() {
        const pop = ensureTodoPopup()
        if (!pop)
            return
        if (pop.visible) {
            pop.close()
            if ("activePopup" in bar && bar.activePopup === "todo")
                bar.activePopup = ""
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "todo"
        placePopup(pop)
        pop.open()
        pop.focusInput()
    }

    implicitWidth: cardWidth
    implicitHeight: Math.round(style.lerp(72, 48, heightProgress))
    width: implicitWidth
    height: implicitHeight

    readonly property int segmentCount: 22
    readonly property int filledSegments: {
        if (totalCount <= 0 || doneCount <= 0)
            return 0
        if (pendingCount === 0)
            return segmentCount
        return Math.max(1, Math.min(segmentCount - 1, Math.round(completionRatio * segmentCount)))
    }

    Component.onCompleted: {
        loadTodos()
        ensureTodoPopup()
    }
    Component.onDestruction: {
        if (todoPopup) {
            todoPopup.hide()
            todoPopup.destroy()
            todoPopup = null
        }
    }

    Connections {
        target: pondTodo.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in pondTodo.bar && pondTodo.bar.activePopup !== "todo" && pondTodo.todoPopup && pondTodo.todoPopup.visible)
                pondTodo.todoPopup.close()
        }
        function onHotkeyToggleRequested(actionId) {
            if (actionId === "todo")
                pondTodo.togglePopup()
        }
    }

    Connections {
        target: pondTodo.Window.window
        function onVisibleChanged() {
            if (!pondTodo.Window.window?.visible && pondTodo.todoPopup)
                pondTodo.todoPopup.hide()
        }
        function onXChanged() { if (pondTodo.todoPopup && pondTodo.todoPopup.visible) pondTodo.placePopup(pondTodo.todoPopup) }
        function onYChanged() { if (pondTodo.todoPopup && pondTodo.todoPopup.visible) pondTodo.placePopup(pondTodo.todoPopup) }
    }

    Connections {
        target: pondTodo.todoPopup
        function onHeightChanged() {
            if (pondTodo.todoPopup && pondTodo.todoPopup.visible)
                pondTodo.placePopup(pondTodo.todoPopup)
        }
        function onVisibleChanged() {
            if (pondTodo.todoPopup && pondTodo.todoPopup.visible)
                pondTodo.placePopup(pondTodo.todoPopup)
            else if (pondTodo.todoPopup && !pondTodo.todoPopup.visible && "activePopup" in pondTodo.bar && pondTodo.bar.activePopup === "todo")
                pondTodo.bar.activePopup = ""
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondTodo.cardWidth
        height: parent.height
        style: pondTodo.style
        collapseWidthProgress: pondTodo.widthProgress

        // Expanded stylized summary row + segmented capsule bar
        Item {
            anchors.fill: parent
            opacity: 1.0 - pondTodo.style.ramp(pondTodo.collapseProgress, 0.24, 0.56)
            visible: opacity > 0.001

            Item {
                id: todoHeaderRow
                x: 13
                y: 12
                width: Math.max(0, parent.width - 26)
                height: 22

                PondIcon {
                    id: todoIcon
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    style: pondTodo.style
                    size: 15
                    forceTint: true
                    tintColor: pondTodo.pendingCount === 0 && pondTodo.totalCount > 0
                        ? pondTodo.style.chargeGreen
                        : pondTodo.style.accent
                    opacity: pondTodo.totalCount === 0 && !pondTodo.style.translucent ? 0.72 : 1.0
                    source: Qt.resolvedUrl("../Shared/assets/todo.svg")
                }

                Text {
                    x: 23
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, countPill.x - x - 8)
                    elide: Text.ElideRight
                    text: "Todo"
                    color: pondTodo.style.sidebarForeground
                    font.family: pondTodo.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: pondTodo.style.fontBody
                }

                Rectangle {
                    id: countPill
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    width: countLabel.implicitWidth + 12
                    radius: 6
                    color: pondTodo.pendingCount === 0 && pondTodo.totalCount > 0
                        ? Qt.alpha(pondTodo.style.chargeGreen, 0.14)
                        : Qt.alpha(pondTodo.style.sidebarForeground, pondTodo.totalCount === 0 ? 0.05 : 0.09)
                    border.width: 1
                    border.color: pondTodo.pendingCount === 0 && pondTodo.totalCount > 0
                        ? Qt.alpha(pondTodo.style.chargeGreen, 0.30)
                        : Qt.alpha(pondTodo.style.sidebarForeground, 0.08)
                    antialiasing: true

                    Text {
                        id: countLabel
                        anchors.centerIn: parent
                        text: pondTodo.totalCount === 0 ? "Empty"
                            : pondTodo.pendingCount === 0 ? "Done"
                            : `${pondTodo.doneCount}/${pondTodo.totalCount}`
                        color: pondTodo.pendingCount === 0 && pondTodo.totalCount > 0
                            ? pondTodo.style.chargeGreen
                            : pondTodo.style.sidebarForeground
                        opacity: pondTodo.totalCount === 0 ? 0.52 : 0.90
                        font.family: pondTodo.totalCount > 0 ? pondTodo.style.monoFontFamily : pondTodo.style.bodyFontFamily
                        font.weight: Font.DemiBold
                        font.pixelSize: 11
                    }
                }
            }

            // Segmented vertical pill meter (concentric outer corners, matches Pond architecture)
            Row {
                id: segmentedRow
                x: 13
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                width: Math.max(0, parent.width - 26)
                height: 18
                spacing: 2

                readonly property real barW: Math.max(2, (width - spacing * (pondTodo.segmentCount - 1)) / pondTodo.segmentCount)
                readonly property real outerCornerRad: 5

                Repeater {
                    model: pondTodo.segmentCount

                    delegate: Rectangle {
                        required property int index
                        readonly property bool isLit: index < pondTodo.filledSegments
                        readonly property bool isFirst: index === 0
                        readonly property bool isLast: index === pondTodo.segmentCount - 1

                        width: segmentedRow.barW
                        height: segmentedRow.height
                        topLeftRadius: isFirst ? segmentedRow.outerCornerRad : 1
                        bottomLeftRadius: isFirst ? segmentedRow.outerCornerRad : 1
                        topRightRadius: isLast ? segmentedRow.outerCornerRad : 1
                        bottomRightRadius: isLast ? segmentedRow.outerCornerRad : 1
                        color: isLit
                            ? (pondTodo.pendingCount === 0 && pondTodo.totalCount > 0
                                ? pondTodo.style.chargeGreen
                                : Qt.alpha(pondTodo.style.sidebarForeground, 0.95))
                            : Qt.alpha(pondTodo.style.sidebarForeground, pondTodo.totalCount === 0 ? 0.10 : 0.18)
                        antialiasing: true

                        Behavior on color {
                            ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }

        // Collapsed 48x48 icon + micro segmented bar
        Item {
            width: pondTodo.style.cardCollapsedWidth
            height: parent.height
            opacity: pondTodo.style.ramp(pondTodo.collapseProgress, 0.56, 0.88)
            visible: opacity > 0.001

            PondIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 11
                style: pondTodo.style
                size: 16
                forceTint: true
                tintColor: pondTodo.pendingCount === 0 && pondTodo.totalCount > 0
                    ? pondTodo.style.chargeGreen
                    : (pondTodo.pendingCount > 0 ? pondTodo.style.accent : pondTodo.style.sidebarForeground)
                source: Qt.resolvedUrl("../Shared/assets/todo.svg")
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 9
                spacing: 1.5

                readonly property int miniTotal: 6
                readonly property int miniFilled: {
                    if (pondTodo.totalCount <= 0 || pondTodo.doneCount <= 0)
                        return 0
                    if (pondTodo.pendingCount === 0)
                        return miniTotal
                    return Math.max(1, Math.min(miniTotal - 1, Math.round(pondTodo.completionRatio * miniTotal)))
                }

                Repeater {
                    model: 6
                    delegate: Rectangle {
                        required property int index
                        width: 3.5
                        height: 5
                        topLeftRadius: index === 0 ? 2 : 0.5
                        bottomLeftRadius: index === 0 ? 2 : 0.5
                        topRightRadius: index === 5 ? 2 : 0.5
                        bottomRightRadius: index === 5 ? 2 : 0.5
                        color: index < parent.miniFilled
                            ? (pondTodo.pendingCount === 0 ? pondTodo.style.chargeGreen : Qt.alpha(pondTodo.style.sidebarForeground, 0.94))
                            : Qt.alpha(pondTodo.style.sidebarForeground, 0.18)
                        antialiasing: true
                    }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pondTodo.togglePopup()
        }
    }
}

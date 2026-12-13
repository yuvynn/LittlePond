pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../PondShared"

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
    implicitHeight: 48
    width: implicitWidth
    height: implicitHeight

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

        // Expanded summary row (matches PondNotifications idle 48px card)
        Item {
            anchors.fill: parent
            opacity: pondTodo.collapseProgress < 0.56 ? 1 : 0
            visible: opacity > 0.001

            PondIcon {
                x: pondTodo.style.spaceLg
                anchors.verticalCenter: parent.verticalCenter
                style: pondTodo.style
                size: 16
                forceTint: true
                tintColor: pondTodo.pendingCount > 0 ? pondTodo.style.accent : pondTodo.style.sidebarForeground
                opacity: pondTodo.totalCount === 0 && !pondTodo.style.translucent ? 0.85 : 1.0
                source: Qt.resolvedUrl("../PondShared/assets/todo.svg")
            }

            Text {
                x: 40
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, countLabel.x - x - 8)
                elide: Text.ElideRight
                text: "Todo"
                color: pondTodo.style.sidebarForeground
                font.family: pondTodo.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: pondTodo.style.fontBody
            }

            Text {
                id: countLabel
                anchors.right: parent.right
                anchors.rightMargin: pondTodo.style.spaceLg
                anchors.verticalCenter: parent.verticalCenter
                text: pondTodo.totalCount === 0 ? "Empty"
                    : pondTodo.pendingCount === 0 ? "Done"
                    : `${pondTodo.doneCount}/${pondTodo.totalCount}`
                color: pondTodo.pendingCount === 0 && pondTodo.totalCount > 0
                    ? pondTodo.style.chargeGreen
                    : pondTodo.style.sidebarForeground
                opacity: pondTodo.totalCount === 0 ? 0.5 : 0.75
                font.family: pondTodo.totalCount > 0 ? pondTodo.style.monoFontFamily : pondTodo.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: pondTodo.style.fontCaption
            }

            PondProgressBar {
                visible: pondTodo.totalCount > 0
                x: pondTodo.style.spaceLg
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 5
                width: Math.max(0, parent.width - pondTodo.style.spaceLg * 2)
                style: pondTodo.style
                value: pondTodo.completionRatio
                barHeight: 2
                barRadius: 1
                trackColor: pondTodo.style.sidebarSliderTrack
                fillColor: pondTodo.pendingCount === 0 ? pondTodo.style.chargeGreen : pondTodo.style.accent
            }
        }

        // Collapsed 48x48 icon + optional pending dot
        Item {
            width: pondTodo.style.cardCollapsedWidth
            height: parent.height
            visible: pondTodo.collapsed

            PondIcon {
                anchors.centerIn: parent
                style: pondTodo.style
                size: 16
                forceTint: true
                tintColor: pondTodo.pendingCount > 0 ? pondTodo.style.accent : pondTodo.style.sidebarForeground
                source: Qt.resolvedUrl("../PondShared/assets/todo.svg")
            }

            Rectangle {
                visible: pondTodo.pendingCount > 0
                x: parent.width - 13
                y: 10
                width: 5
                height: 5
                radius: 2.5
                color: pondTodo.style.accent
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: pondTodo.togglePopup()
        }
    }
}

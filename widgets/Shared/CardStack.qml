pragma ComponentBehavior: Bound

import QtQuick

// PondOS CardStack: keeps pushed pages alive behind the active front card with
// smooth height, scale, and rear-card recede choreography.
Item {
    id: root

    required property PondStyle style
    property var pageComponents: ({})

    property bool opened: false
    property bool transitionRunning: false
    property string transitionOperation: ""
    property real transitionProgress: 1
    property real transitionFromHeight: 0
    property real transitionToHeight: 0
    property real transitionFromInset: 22
    property real transitionToInset: 22

    readonly property int depth: stackModel.count
    readonly property var currentEntry: depth > 0 ? stackModel.get(depth - 1) : null
    readonly property string currentPage: currentEntry ? String(currentEntry.entryPage) : ""
    readonly property var currentSelection: currentEntry ? currentEntry.entrySelection : ({})
    readonly property real frontHeight: depth > 0 && layerRepeater.itemAt(depth - 1)
        ? layerRepeater.itemAt(depth - 1).naturalHeight : 0
    readonly property real frontInset: transitionRunning
        ? style.lerp(transitionFromInset, transitionToInset, transitionProgress)
        : insetForDepth(depth)
    readonly property real frontScale: transitionOperation === "push"
        ? 0.92 + 0.08 * transitionProgress
        : transitionOperation === "pop" ? Math.max(0, 1 - 2 * transitionProgress) : 1
    readonly property Item backdropTarget: backdropTracker

    signal panelOpened
    signal panelClosed
    signal pagePopping(string page)
    signal closeRequested

    width: 336
    height: Math.max(120, transitionRunning
        ? style.lerp(transitionFromHeight, transitionToHeight, transitionProgress)
        : frontHeight + insetForDepth(depth))

    ListModel {
        id: stackModel
        dynamicRoles: true
    }

    function insetForDepth(cardDepth: int): real {
        return cardDepth > 1 ? 32 : 22
    }

    function openRoot() {
        transitionAnimation.stop()
        transitionStart.stop()
        transitionRunning = false
        transitionOperation = ""
        transitionProgress = 1
        stackModel.clear()
        stackModel.append({ entryPage: "drawer", entrySelection: ({}) })
        opened = true
        panelOpened()
    }

    function reset() {
        transitionAnimation.stop()
        transitionStart.stop()
        transitionRunning = false
        transitionOperation = ""
        transitionProgress = 1
        opened = false
        stackModel.clear()
        panelClosed()
    }

    function push(page: string, selection: var) {
        if (transitionRunning)
            return
        transitionFromInset = insetForDepth(depth)
        transitionFromHeight = frontHeight + transitionFromInset
        transitionToInset = insetForDepth(depth + 1)
        transitionToHeight = transitionFromHeight
        transitionOperation = "push"
        transitionProgress = 0
        transitionRunning = true
        stackModel.append({
            entryPage: page,
            entrySelection: selection || ({})
        })
        transitionStart.restart()
    }

    function beginPush() {
        const incoming = layerRepeater.itemAt(depth - 1)
        if (!incoming || !incoming.ready || incoming.naturalHeight <= 0) {
            transitionStart.restart()
            return
        }
        transitionToHeight = incoming.naturalHeight + transitionToInset
        Qt.callLater(() => {
            if (root.transitionRunning && root.transitionOperation === "push")
                transitionAnimation.restart()
        })
    }

    function pop(userInitiated: bool) {
        if (transitionRunning)
            return
        if (userInitiated !== false)
            pagePopping(currentPage)
        if (depth <= 1) {
            closeRequested()
            return
        }
        const returning = layerRepeater.itemAt(depth - 2)
        if (!returning || returning.naturalHeight <= 0)
            return
        transitionFromInset = insetForDepth(depth)
        transitionFromHeight = frontHeight + transitionFromInset
        transitionToInset = insetForDepth(depth - 1)
        transitionToHeight = returning.naturalHeight + transitionToInset
        transitionOperation = "pop"
        transitionProgress = 0
        transitionRunning = true
        transitionAnimation.restart()
    }

    function finishTransition() {
        if (transitionOperation === "pop" && depth > 0)
            stackModel.remove(depth - 1)
        transitionOperation = ""
        transitionProgress = 1
        transitionRunning = false
    }

    Timer {
        id: transitionStart
        interval: 16
        onTriggered: root.beginPush()
    }

    Rectangle {
        id: backdropTracker
        x: 0
        y: root.frontInset
        width: root.style.panelWidth
        height: Math.max(0, root.height - root.frontInset)
        radius: root.style.panelRadius
        color: "transparent"
        opacity: root.opacity
    }

    Repeater {
        id: layerRepeater
        model: stackModel

        delegate: CardLayer {
            id: stackLayer

            required property int index
            required property string entryPage
            required property var entrySelection

            readonly property int relativeIndex: root.depth - 1 - index
            readonly property bool pushFront: root.transitionOperation === "push" && relativeIndex === 0
            readonly property bool pushBack: root.transitionOperation === "push" && relativeIndex === 1
            readonly property bool popFront: root.transitionOperation === "pop" && relativeIndex === 0
            readonly property bool popBack: root.transitionOperation === "pop" && relativeIndex === 1

            style: root.style
            selection: entrySelection
            cardComponent: root.pageComponents[entryPage] || null
            stackController: root
            interactive: !root.transitionRunning && relativeIndex === 0

            x: 16 * backingAmount
            y: root.style.lerp(pushBack ? root.transitionFromInset
                : popBack ? root.transitionToInset : root.frontInset, 16, backingAmount)
            width: root.style.lerp(root.style.panelWidth, 284, backingAmount)
            height: relativeIndex === 0 ? naturalHeight : Math.max(0, root.height - y)
            backingAmount: pushBack ? root.transitionProgress
                : popBack ? 1 - root.transitionProgress
                : relativeIndex === 0 ? 0 : 1
            frontCardRect: relativeIndex === 1 ? Qt.rect(
                root.style.panelWidth * (1 - root.frontScale) / 2 - x,
                root.frontInset + root.frontHeight * (1 - root.frontScale) - y,
                root.style.panelWidth * root.frontScale,
                root.frontHeight * root.frontScale
            ) : Qt.rect(0, 0, 0, 0)
            frontCardRadius: root.style.panelRadius * root.frontScale
            opacity: pushFront ? root.transitionProgress
                : popFront ? 1
                : relativeIndex <= 1 ? 1 : 0
            scale: relativeIndex === 0 ? root.frontScale : 1
            transformOrigin: Item.Bottom
            visible: opacity > 0.001
            z: index
        }
    }

    PondCloseButton {
        style: root.style
        z: 100
        x: 296
        y: root.frontInset - 20
        enabled: !root.transitionRunning
        accessibleLabel: root.depth > 1 ? "Back" : "Close"
        onClicked: root.pop(true)
    }

    NumberAnimation {
        id: transitionAnimation
        target: root
        property: "transitionProgress"
        from: 0
        to: 1
        duration: root.style.pageDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.19, 1, 0.22, 1, 1, 1]
        onFinished: root.finishTransition()
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb.Common
import "../PondShared"

// PondOS Todo List Flyout using PondPanelSurface, PondField, PondListRow, PondCheckBox, PondScrollShade, PondScrollBar.
BackdropPopup {
    id: popup

    required property PondStyle style
    required property var todoWidget
    property int openDuration: style.openDuration
    property int closeDuration: style.closeDuration
    property real reveal: 0

    function focusInput() {
        Qt.callLater(() => taskField.focusEditor())
    }

    readonly property real listContentHeight: Math.min(264, Math.max(60, todoWidget.totalCount * style.rowHeight))

    title: "Todo"
    width: style.panelWidth
    height: Math.min(440, 128 + listContentHeight + style.panelPadding)
    backdropItem: surface
    enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: popup.openDuration; easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: popup.closeDuration; easing.type: Easing.InCubic }
    onVisibleChanged: {
        if (!visible)
            reveal = 0
    }

    PondPanelSurface {
        id: surface

        anchors.fill: parent
        style: popup.style
        opacity: popup.reveal
        scale: popup.style.popupClosedScale + popup.reveal * (1 - popup.style.popupClosedScale)
        transformOrigin: Item.TopLeft

        // Header: Title + Pending count + Clear done action
        Item {
            x: popup.style.panelPadding
            y: popup.style.panelPadding
            width: parent.width - popup.style.panelPadding * 2
            height: 32

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: popup.style.spaceSm

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Todo"
                    color: popup.style.text
                    font.family: popup.style.titleFontFamily
                    font.pixelSize: popup.style.fontSectionTitle
                }

                Rectangle {
                    visible: popup.todoWidget.totalCount > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: badgeText.implicitWidth + 12
                    height: 20
                    radius: 10
                    color: popup.style.drawerFill

                    Text {
                        id: badgeText
                        anchors.centerIn: parent
                        text: `${popup.todoWidget.pendingCount} left`
                        color: popup.style.text
                        opacity: 0.78
                        font.family: popup.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: popup.style.fontSmall
                    }
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: popup.todoWidget.doneCount > 0
                text: "Clear done"
                color: popup.style.text
                opacity: clearHover.hovered ? 1.0 : 0.55
                font.family: popup.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: popup.style.fontBody

                Behavior on opacity {
                    NumberAnimation { duration: popup.style.controlDuration; easing.type: Easing.OutCubic }
                }

                HoverHandler { id: clearHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: popup.todoWidget.clearCompleted() }
            }
        }

        PondDivider {
            x: popup.style.panelPadding
            y: 62
            width: parent.width - popup.style.panelPadding * 2
            style: popup.style
        }

        // Quick Add Input + '+' Button
        Row {
            x: popup.style.panelPadding
            y: 74
            width: parent.width - popup.style.panelPadding * 2
            spacing: popup.style.spaceSm

            PondField {
                id: taskField
                width: parent.width - addBtn.width - popup.style.spaceSm
                style: popup.style
                clearable: true
                placeholderText: "Add a task..."
                onAccepted: {
                    popup.todoWidget.addTodo(taskField.text)
                    taskField.text = ""
                }
            }

            PondIconButton {
                id: addBtn
                anchors.verticalCenter: parent.verticalCenter
                style: popup.style
                variant: "filled"
                size: 44
                iconSize: 16
                buttonRadius: popup.style.rowRadius
                forceTint: true
                enabled: taskField.text.trim().length > 0
                iconSource: Qt.resolvedUrl("../PondShared/assets/navigation/plus.svg")
                onClicked: {
                    popup.todoWidget.addTodo(taskField.text)
                    taskField.text = ""
                    taskField.focusEditor()
                }
            }
        }

        // Task List
        ListView {
            id: todoList
            x: popup.style.stackInset
            y: 128
            width: popup.style.rowWidth
            height: Math.max(0, parent.height - y - popup.style.stackInset)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 0
            visible: popup.todoWidget.totalCount > 0
            model: popup.todoWidget.todos
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

            delegate: PondListRow {
                id: todoRow
                required property var modelData
                readonly property bool isDone: !!modelData.done

                width: todoList.width
                style: popup.style
                rowHeight: popup.style.rowHeight
                rowRadius: popup.style.stackRowRadius
                onClicked: popup.todoWidget.toggleTodo(todoRow.modelData.id)

                PondCheckBox {
                    id: rowCheck
                    x: popup.style.spaceMd
                    anchors.verticalCenter: parent.verticalCenter
                    style: popup.style
                    checked: todoRow.isDone
                    onToggled: popup.todoWidget.toggleTodo(todoRow.modelData.id)
                }

                Text {
                    x: 46
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(40, parent.width - x - (delBtn.visible ? 38 : popup.style.spaceMd))
                    elide: Text.ElideRight
                    text: todoRow.modelData.text || ""
                    color: popup.style.text
                    opacity: todoRow.isDone ? 0.42 : 1.0
                    font.family: popup.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: popup.style.fontBody
                    font.strikeout: todoRow.isDone
                }

                PondIconButton {
                    id: delBtn
                    anchors.right: parent.right
                    anchors.rightMargin: popup.style.spaceSm
                    anchors.verticalCenter: parent.verticalCenter
                    style: popup.style
                    variant: "compact"
                    size: 24
                    iconSize: 12
                    forceTint: true
                    visible: todoRow.hovered
                    iconSource: Qt.resolvedUrl("../PondShared/assets/wifi/close.svg")
                    onClicked: popup.todoWidget.removeTodo(todoRow.modelData.id)
                }
            }
        }

        PondScrollShade {
            style: popup.style
            shown: todoList.contentY > 0.5
            x: 0
            y: 128
            z: 3
            width: parent.width
        }

        PondScrollBar {
            style: popup.style
            flickable: todoList
            verticalInset: 132
        }

        Text {
            x: popup.style.panelPadding
            y: 152
            width: parent.width - popup.style.panelPadding * 2
            horizontalAlignment: Text.AlignHCenter
            visible: popup.todoWidget.totalCount === 0
            text: "No tasks yet"
            color: popup.style.text
            opacity: 0.55
            font.family: popup.style.bodyFontFamily
            font.weight: Font.Medium
            font.pixelSize: popup.style.fontBody
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Yasb.Common
import Yasb.Themes
import "../PondShared"

// PondOS Pomodoro Popup with CardStack:
// - Root card ("drawer"): Timer display, progress bar, Play/Pause, Restart, Skip, and break summary
// - Stacked card ("settings"): YASB 3.0 Pomodoro Timer Settings
BackdropPopup {
    id: popup

    required property PondStyle style
    required property var quickBar
    property int openDuration: 220
    property int closeDuration: 180
    property real reveal: 0

    function openStack() {
        stack.openRoot()
        open()
    }

    title: "Pomodoro"
    width: stack.width
    height: stack.height
    windowWidth: 440
    windowHeight: 620
    backdropItem: pomoBackdropMask
    enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: popup.openDuration; easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: popup.closeDuration; easing.type: Easing.InCubic }
    onVisibleChanged: {
        if (!visible) {
            reveal = 0
            stack.reset()
        }
    }

    Rectangle {
        id: pomoBackdropMask
        x: 0
        y: stack.frontInset
        width: popup.style.panelWidth
        height: Math.max(0, stack.height - stack.frontInset)
        radius: popup.style.panelRadius
        color: "transparent"
        opacity: popup.reveal
        scale: stack.scale
        transformOrigin: Item.BottomLeft
    }

    CardStack {
        id: stack

        style: popup.style
        opacity: popup.reveal
        scale: 0.90 + popup.reveal * 0.10
        transformOrigin: Item.BottomLeft
        onCloseRequested: popup.close()

        pageComponents: ({
            drawer: mainPage,
            settings: settingsPage
        })
    }

    // Page 1: Pomodoro Timer & Controls
    Component {
        id: mainPage

        Item {
            id: mainRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property real naturalHeight: mainCol.implicitHeight + 40
            readonly property real headerDividerY: 63.5
            readonly property real progressRatio: popup.quickBar.currentPhaseDuration > 0
                ? Math.max(0, Math.min(1, 1.0 - (popup.quickBar.pomodoroSeconds / popup.quickBar.currentPhaseDuration)))
                : 0

            width: popup.style.panelWidth
            implicitWidth: width
            implicitHeight: naturalHeight

            Column {
                id: mainCol
                x: 20
                y: 20
                width: mainRoot.width - 40
                spacing: 16

                // Header: Title + Settings button
                Item {
                    width: parent.width
                    height: 32

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Pomodoro"
                        font.family: popup.style.titleFontFamily
                        font.pixelSize: 20
                        color: popup.style.text
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        height: 32
                        radius: 8
                        color: settingsHover.hovered ? popup.style.drawerRowHover : "transparent"

                        Image {
                            id: settingsIcon
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            source: Qt.resolvedUrl("assets/settings.svg")
                            sourceSize: Qt.size(40, 40)
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: settingsIcon
                            source: settingsIcon
                            colorization: 1.0
                            colorizationColor: popup.style.text
                            opacity: settingsHover.hovered ? 1.0 : 0.85
                        }

                        HoverHandler { id: settingsHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            enabled: mainRoot.interactive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mainRoot.stackController.push("settings", null)
                        }
                    }
                }

                // Spacer for CardLayer's built-in header divider at headerDividerY (63.5)
                Item {
                    width: parent.width
                    height: 1
                }

                // Timer display + Progress bar + 3 Action buttons
                Column {
                    width: parent.width
                    spacing: 10

                    // Time & Session/Phase
                    Item {
                        width: parent.width
                        height: 48

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: popup.quickBar.formatTime(popup.quickBar.pomodoroSeconds)
                            font.family: popup.style.titleFontFamily
                            font.pixelSize: 48
                            lineHeight: 1.0
                            color: popup.style.text
                        }

                        Column {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Text {
                                anchors.right: parent.right
                                text: popup.quickBar.sessionTarget > 0
                                    ? ("Session " + (popup.quickBar.completedSessions + 1) + "/" + popup.quickBar.sessionTarget)
                                    : ("Session " + (popup.quickBar.completedSessions + 1))
                                font.family: popup.style.bodyFontFamily
                                font.pixelSize: 12
                                color: popup.style.text
                                opacity: 0.58
                            }

                            Text {
                                anchors.right: parent.right
                                text: popup.quickBar.phaseLabelShort
                                font.family: popup.style.bodyFontFamily
                                font.pixelSize: 12
                                color: popup.style.text
                            }
                        }
                    }

                    // Progress bar
                    Rectangle {
                        width: parent.width
                        height: 20
                        radius: 6
                        color: popup.style.drawerSliderTrack
                        clip: true

                        Rectangle {
                            width: Math.round(parent.width * mainRoot.progressRatio)
                            height: parent.height
                            radius: 6
                            color: popup.style.text

                            Behavior on width {
                                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    // Action buttons: Play/Pause, Restart, Skip (styled like Power Profile buttons)
                    Row {
                        width: parent.width
                        spacing: 6

                        readonly property real btnWidth: (width - 16) / 3

                        // Play / Pause button
                        Rectangle {
                            width: parent.btnWidth
                            height: 40
                            radius: 10
                            color: popup.quickBar.pomodoroRunning
                                ? (playMouse.containsMouse ? Qt.rgba(1, 229 / 255, 29 / 255, 0.20) : Qt.rgba(1, 229 / 255, 29 / 255, 0.12))
                                : (playMouse.containsMouse ? Qt.rgba(176 / 255, 1, 79 / 255, 0.18) : popup.style.drawerFill)

                            Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                            Image {
                                id: playIcon
                                anchors.centerIn: parent
                                width: 20
                                height: 20
                                source: Qt.resolvedUrl(popup.quickBar.pomodoroRunning ? "assets/pause.svg" : "assets/play.svg")
                                sourceSize: Qt.size(40, 40)
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: playIcon
                                source: playIcon
                                colorization: 1.0
                                colorizationColor: popup.quickBar.pomodoroRunning
                                    ? popup.style.lowAmber
                                    : popup.style.enabledMark
                            }

                            MouseArea {
                                id: playMouse
                                anchors.fill: parent
                                enabled: mainRoot.interactive
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.quickBar.togglePomodoro()
                            }
                        }

                        // Restart button
                        Rectangle {
                            width: parent.btnWidth
                            height: 40
                            radius: 10
                            color: restartMouse.containsMouse ? popup.style.controlHover : popup.style.drawerFill

                            Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                            Image {
                                id: restartIcon
                                anchors.centerIn: parent
                                width: 20
                                height: 20
                                source: Qt.resolvedUrl("assets/restart.svg")
                                sourceSize: Qt.size(40, 40)
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: restartIcon
                                source: restartIcon
                                colorization: 1.0
                                colorizationColor: restartMouse.containsMouse ? popup.style.accent : popup.style.text
                                opacity: restartMouse.containsMouse ? 1.0 : 0.85
                            }

                            MouseArea {
                                id: restartMouse
                                anchors.fill: parent
                                enabled: mainRoot.interactive
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.quickBar.resetCurrentPhase()
                            }
                        }

                        // Skip button
                        Rectangle {
                            width: parent.btnWidth
                            height: 40
                            radius: 10
                            color: skipMouse.containsMouse ? popup.style.controlHover : popup.style.drawerFill

                            Behavior on color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }

                            Image {
                                id: skipIcon
                                anchors.centerIn: parent
                                width: 20
                                height: 20
                                source: Qt.resolvedUrl("assets/skip.svg")
                                sourceSize: Qt.size(40, 40)
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: skipIcon
                                source: skipIcon
                                colorization: 1.0
                                colorizationColor: skipMouse.containsMouse ? popup.style.accent : popup.style.text
                                opacity: skipMouse.containsMouse ? 1.0 : 0.85
                            }

                            MouseArea {
                                id: skipMouse
                                anchors.fill: parent
                                enabled: mainRoot.interactive
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.quickBar.advancePhase(false)
                            }
                        }
                    }
                }

                // Short Break summary row
                Item {
                    width: parent.width
                    height: 18

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Image {
                            id: shortBreakIcon
                            width: 16
                            height: 16
                            source: Qt.resolvedUrl("assets/short-break.svg")
                            sourceSize: Qt.size(32, 32)
                            visible: false
                        }

                        MultiEffect {
                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            source: shortBreakIcon
                            colorization: 1.0
                            colorizationColor: popup.style.text
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Short Break"
                            font.family: popup.style.bodyFontFamily
                            font.pixelSize: 12
                            color: popup.style.text
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: popup.quickBar.breakDuration + "m"
                        font.family: popup.style.bodyFontFamily
                        font.pixelSize: 12
                        color: popup.style.text
                        opacity: 0.58
                    }
                }

                // Long Break summary row
                Item {
                    width: parent.width
                    height: 18

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Image {
                            id: longBreakIcon
                            width: 16
                            height: 16
                            source: Qt.resolvedUrl("assets/long-break.svg")
                            sourceSize: Qt.size(32, 32)
                            visible: false
                        }

                        MultiEffect {
                            width: 16
                            height: 16
                            anchors.verticalCenter: parent.verticalCenter
                            source: longBreakIcon
                            colorization: 1.0
                            colorizationColor: popup.style.text
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Long break"
                            font.family: popup.style.bodyFontFamily
                            font.pixelSize: 12
                            color: popup.style.text
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: popup.quickBar.longBreakDuration + "m"
                        font.family: popup.style.bodyFontFamily
                        font.pixelSize: 12
                        color: popup.style.text
                        opacity: 0.58
                    }
                }
            }
        }
    }

    // Page 2: Stacked Timer Settings
    Component {
        id: settingsPage

        Item {
            id: settingsRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property real naturalHeight: settingsCol.implicitHeight + 40
            readonly property bool headerDividerVisible: false

            width: popup.style.panelWidth
            implicitWidth: width
            implicitHeight: naturalHeight

            Column {
                id: settingsCol
                x: 20
                y: 20
                width: settingsRoot.width - 40
                spacing: 16

                Text {
                    text: "Timer Settings"
                    font.family: popup.style.titleFontFamily
                    font.pixelSize: 20
                    color: popup.style.text
                }

                // Numeric settings
                Column {
                    width: parent.width
                    spacing: 10

                    StepperRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Work duration"
                        valueText: popup.quickBar.workDuration + "m"
                        onIncrement: popup.quickBar.adjustSetting("workDuration", 1, 1, 120)
                        onDecrement: popup.quickBar.adjustSetting("workDuration", -1, 1, 120)
                    }

                    StepperRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Break duration"
                        valueText: popup.quickBar.breakDuration + "m"
                        onIncrement: popup.quickBar.adjustSetting("breakDuration", 1, 1, 60)
                        onDecrement: popup.quickBar.adjustSetting("breakDuration", -1, 1, 60)
                    }

                    StepperRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Long break"
                        valueText: popup.quickBar.longBreakDuration + "m"
                        onIncrement: popup.quickBar.adjustSetting("longBreakDuration", 1, 1, 60)
                        onDecrement: popup.quickBar.adjustSetting("longBreakDuration", -1, 1, 60)
                    }

                    StepperRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Long break interval"
                        valueText: popup.quickBar.longBreakInterval + ""
                        onIncrement: popup.quickBar.adjustSetting("longBreakInterval", 1, 1, 12)
                        onDecrement: popup.quickBar.adjustSetting("longBreakInterval", -1, 1, 12)
                    }

                    StepperRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Session target"
                        valueText: popup.quickBar.sessionTarget === 0 ? "∞" : (popup.quickBar.sessionTarget + "")
                        onIncrement: popup.quickBar.adjustSetting("sessionTarget", 1, 0, 20)
                        onDecrement: popup.quickBar.adjustSetting("sessionTarget", -1, 0, 20)
                    }
                }

                // Divider between numeric settings and toggles
                Rectangle {
                    width: parent.width
                    height: 1
                    color: popup.style.sidebarDivider
                }

                // Toggle settings
                Column {
                    width: parent.width
                    spacing: 10

                    ToggleRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Auto-start breaks"
                        checked: popup.quickBar.autoStartBreaks
                        onToggled: val => popup.quickBar.autoStartBreaks = val
                    }

                    ToggleRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Auto-start work"
                        checked: popup.quickBar.autoStartWork
                        onToggled: val => popup.quickBar.autoStartWork = val
                    }

                    ToggleRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Sound notification"
                        checked: popup.quickBar.soundNotification
                        onToggled: val => popup.quickBar.soundNotification = val
                    }

                    ToggleRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Show notification"
                        checked: popup.quickBar.showNotification
                        onToggled: val => popup.quickBar.showNotification = val
                    }

                    ToggleRow {
                        width: parent.width
                        style: popup.style
                        interactive: settingsRoot.interactive
                        label: "Hide on break"
                        checked: popup.quickBar.hideOnBreak
                        onToggled: val => popup.quickBar.hideOnBreak = val
                    }
                }
            }
        }
    }

    component StepperRow: Item {
        id: sRow
        required property PondStyle style
        required property string label
        required property string valueText
        property bool interactive: true
        signal increment()
        signal decrement()

        height: 28

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: sRow.label
            font.family: sRow.style.bodyFontFamily
            font.pixelSize: 12
            color: sRow.style.text
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Rectangle {
                width: 28
                height: 28
                radius: 8
                color: minusMouse.containsMouse ? sRow.style.controlHover : sRow.style.drawerFill

                Image {
                    id: minusIcon
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: Qt.resolvedUrl("assets/minus.svg")
                    sourceSize: Qt.size(32, 32)
                    visible: false
                }

                MultiEffect {
                    anchors.fill: minusIcon
                    source: minusIcon
                    colorization: 1.0
                    colorizationColor: sRow.style.text
                }

                MouseArea {
                    id: minusMouse
                    anchors.fill: parent
                    enabled: sRow.interactive
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sRow.decrement()
                }
            }

            Text {
                width: 48
                horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
                text: sRow.valueText
                font.family: sRow.style.bodyFontFamily
                font.pixelSize: 12
                color: sRow.style.text
            }

            Rectangle {
                width: 28
                height: 28
                radius: 8
                color: plusMouse.containsMouse ? sRow.style.controlHover : sRow.style.drawerFill

                Image {
                    id: plusIcon
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: Qt.resolvedUrl("assets/plus.svg")
                    sourceSize: Qt.size(32, 32)
                    visible: false
                }

                MultiEffect {
                    anchors.fill: plusIcon
                    source: plusIcon
                    colorization: 1.0
                    colorizationColor: sRow.style.text
                }

                MouseArea {
                    id: plusMouse
                    anchors.fill: parent
                    enabled: sRow.interactive
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sRow.increment()
                }
            }
        }
    }

    component ToggleRow: Item {
        id: tRow
        required property PondStyle style
        required property string label
        required property bool checked
        property bool interactive: true
        signal toggled(bool value)

        height: 28

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: tRow.label
            font.family: tRow.style.bodyFontFamily
            font.pixelSize: 12
            color: tRow.style.text
        }

        PondToggle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            enabled: tRow.interactive
            style: tRow.style
            checked: tRow.checked
            onToggled: val => tRow.toggled(val)
        }
    }
}

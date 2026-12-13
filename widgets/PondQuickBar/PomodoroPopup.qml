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
    property int openDuration: style.openDuration
    property int closeDuration: style.closeDuration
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
        scale: popup.style.popupClosedScale + popup.reveal * (1 - popup.style.popupClosedScale)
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

            readonly property real naturalHeight: mainCol.implicitHeight + popup.style.panelPadding * 2
            readonly property real headerDividerY: 63.5
            readonly property real progressRatio: popup.quickBar.currentPhaseDuration > 0
                ? Math.max(0, Math.min(1, 1.0 - (popup.quickBar.pomodoroSeconds / popup.quickBar.currentPhaseDuration)))
                : 0

            width: popup.style.panelWidth
            implicitWidth: width
            implicitHeight: naturalHeight

            Column {
                id: mainCol
                x: popup.style.panelPadding
                y: popup.style.panelPadding
                width: mainRoot.width - popup.style.panelPadding * 2
                spacing: popup.style.spaceLg

                // Header: Title + Settings button
                Item {
                    width: parent.width
                    height: popup.style.iconButtonSize

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Pomodoro"
                        font.family: popup.style.titleFontFamily
                        font.pixelSize: popup.style.fontSectionTitle
                        color: popup.style.text
                    }

                    PondIconButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        style: popup.style
                        variant: "subtle"
                        iconSize: 20
                        forceTint: true
                        enabled: mainRoot.interactive
                        iconSource: Qt.resolvedUrl("assets/settings.svg")
                        onClicked: mainRoot.stackController.push("settings", null)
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
                            spacing: popup.style.spaceXs

                            Text {
                                anchors.right: parent.right
                                text: popup.quickBar.sessionTarget > 0
                                    ? ("Session " + (popup.quickBar.completedSessions + 1) + "/" + popup.quickBar.sessionTarget)
                                    : ("Session " + (popup.quickBar.completedSessions + 1))
                                font.family: popup.style.bodyFontFamily
                                font.pixelSize: popup.style.fontCaption
                                color: popup.style.text
                                opacity: 0.58
                            }

                            Text {
                                anchors.right: parent.right
                                text: popup.quickBar.phaseLabelShort
                                font.family: popup.style.bodyFontFamily
                                font.pixelSize: popup.style.fontCaption
                                color: popup.style.text
                            }
                        }
                    }

                    // Progress bar
                    PondProgressBar {
                        width: parent.width
                        style: popup.style
                        value: mainRoot.progressRatio
                        barHeight: 20
                        barRadius: popup.style.radiusSm
                        trackColor: popup.style.drawerSliderTrack
                        fillColor: popup.style.text
                    }

                    // Action buttons: Play/Pause, Restart, Skip
                    Row {
                        width: parent.width
                        spacing: 6

                        readonly property real btnWidth: (width - spacing * 2) / 3

                        // Play / Pause button
                        PondButton {
                            width: parent.btnWidth
                            style: popup.style
                            variant: "secondary"
                            enabled: mainRoot.interactive
                            iconSource: Qt.resolvedUrl(popup.quickBar.pomodoroRunning ? "assets/pause.svg" : "assets/play.svg")
                            iconSize: 20
                            restFill: popup.quickBar.pomodoroRunning ? Qt.alpha(popup.style.lowAmber, 0.12) : popup.style.drawerFill
                            hoverFill: popup.quickBar.pomodoroRunning ? Qt.alpha(popup.style.lowAmber, 0.20) : Qt.alpha(popup.style.enabledMark, 0.18)
                            textColor: popup.quickBar.pomodoroRunning ? popup.style.lowAmber : popup.style.enabledMark
                            onClicked: popup.quickBar.togglePomodoro()
                        }

                        // Restart button
                        PondButton {
                            id: restartBtn
                            width: parent.btnWidth
                            style: popup.style
                            variant: "secondary"
                            enabled: mainRoot.interactive
                            iconSource: Qt.resolvedUrl("assets/restart.svg")
                            iconSize: 20
                            hoverFill: popup.style.controlHover
                            textColor: restartBtn.hovered ? popup.style.accent : popup.style.text
                            onClicked: popup.quickBar.resetCurrentPhase()
                        }

                        // Skip button
                        PondButton {
                            id: skipBtn
                            width: parent.btnWidth
                            style: popup.style
                            variant: "secondary"
                            enabled: mainRoot.interactive
                            iconSource: Qt.resolvedUrl("assets/skip.svg")
                            iconSize: 20
                            hoverFill: popup.style.controlHover
                            textColor: skipBtn.hovered ? popup.style.accent : popup.style.text
                            onClicked: popup.quickBar.advancePhase(false)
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

                        PondIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            style: popup.style
                            size: 16
                            forceTint: true
                            source: Qt.resolvedUrl("assets/short-break.svg")
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Short Break"
                            font.family: popup.style.bodyFontFamily
                            font.pixelSize: popup.style.fontCaption
                            color: popup.style.text
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: popup.quickBar.breakDuration + "m"
                        font.family: popup.style.bodyFontFamily
                        font.pixelSize: popup.style.fontCaption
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

                        PondIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            style: popup.style
                            size: 16
                            forceTint: true
                            source: Qt.resolvedUrl("assets/long-break.svg")
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Long Break"
                            font.family: popup.style.bodyFontFamily
                            font.pixelSize: popup.style.fontCaption
                            color: popup.style.text
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: popup.quickBar.longBreakDuration + "m"
                        font.family: popup.style.bodyFontFamily
                        font.pixelSize: popup.style.fontCaption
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

            readonly property real naturalHeight: settingsCol.implicitHeight + popup.style.panelPadding * 2
            readonly property bool headerDividerVisible: false

            width: popup.style.panelWidth
            implicitWidth: width
            implicitHeight: naturalHeight

            Column {
                id: settingsCol
                x: popup.style.panelPadding
                y: popup.style.panelPadding
                width: settingsRoot.width - popup.style.panelPadding * 2
                spacing: popup.style.spaceLg

                Text {
                    text: "Timer Settings"
                    font.family: popup.style.titleFontFamily
                    font.pixelSize: popup.style.fontSectionTitle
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
                        valueText: popup.quickBar.sessionTarget === 0 ? "\u221e" : (popup.quickBar.sessionTarget + "")
                        onIncrement: popup.quickBar.adjustSetting("sessionTarget", 1, 0, 20)
                        onDecrement: popup.quickBar.adjustSetting("sessionTarget", -1, 0, 20)
                    }
                }

                // Divider between numeric settings and toggles
                PondDivider {
                    width: parent.width
                    style: popup.style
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
            font.pixelSize: sRow.style.fontBody
            color: sRow.style.text
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: sRow.style.spaceXs

            PondIconButton {
                style: sRow.style
                variant: "filled"
                size: 28
                iconSize: 16
                forceTint: true
                enabled: sRow.interactive
                iconSource: Qt.resolvedUrl("assets/minus.svg")
                onClicked: sRow.decrement()
            }

            Text {
                width: 48
                horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
                text: sRow.valueText
                font.family: sRow.style.bodyFontFamily
                font.pixelSize: sRow.style.fontBody
                color: sRow.style.text
            }

            PondIconButton {
                style: sRow.style
                variant: "filled"
                size: 28
                iconSize: 16
                forceTint: true
                enabled: sRow.interactive
                iconSource: Qt.resolvedUrl("assets/plus.svg")
                onClicked: sRow.increment()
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
            font.pixelSize: tRow.style.fontBody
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

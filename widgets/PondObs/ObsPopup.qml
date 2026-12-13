pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Common
import "../PondShared"

// PondOS OBS Studio Flyout with CardStack:
// - Root card ("drawer"): Status & Scene summary, 2x2 controls (Record, Pause, Stream, Virtual Cam), Studio Mode toggle
// - Stacked card ("settings"): OBS WebSocket Host, Port, Password configuration
BackdropPopup {
    id: popup

    required property PondStyle style
    required property var obsWidget
    required property ObsStudio obs
    property int openDuration: style.openDuration
    property int closeDuration: style.closeDuration
    property real reveal: 0

    function openStack() {
        stack.openRoot()
        open()
    }

    title: "OBS Studio"
    width: stack.width
    height: stack.height
    windowWidth: 440
    windowHeight: 540
    backdropItem: obsBackdropMask
    enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: popup.openDuration; easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: popup.closeDuration; easing.type: Easing.InCubic }
    onVisibleChanged: {
        if (!visible) {
            reveal = 0
            stack.reset()
        }
    }

    Rectangle {
        id: obsBackdropMask
        x: 0
        y: stack.frontInset
        width: popup.style.panelWidth
        height: Math.max(0, stack.height - stack.frontInset)
        radius: popup.style.panelRadius
        color: "transparent"
        opacity: popup.reveal
        scale: stack.scale
        transformOrigin: Item.TopLeft
    }

    CardStack {
        id: stack

        style: popup.style
        opacity: popup.reveal
        scale: popup.style.popupClosedScale + popup.reveal * (1 - popup.style.popupClosedScale)
        transformOrigin: Item.TopLeft
        onCloseRequested: popup.close()

        pageComponents: ({
            drawer: mainPage,
            settings: settingsPage
        })
    }

    // Page 1: OBS Studio Controls
    Component {
        id: mainPage

        Item {
            id: mainRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property real naturalHeight: mainCol.implicitHeight + popup.style.panelPadding * 2
            readonly property real headerDividerY: 63.5

            width: popup.style.panelWidth
            implicitWidth: width
            implicitHeight: naturalHeight

            Column {
                id: mainCol
                x: popup.style.panelPadding
                y: popup.style.panelPadding
                width: mainRoot.width - popup.style.panelPadding * 2
                spacing: popup.style.spaceLg

                // Header: Title + Settings gear
                Item {
                    width: parent.width
                    height: popup.style.iconButtonSize

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "OBS Studio"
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
                        iconSource: Qt.resolvedUrl("../PondShared/assets/settings.svg")
                        onClicked: mainRoot.stackController.push("settings", null)
                    }
                }

                // Spacer for CardLayer's built-in header divider at headerDividerY (63.5)
                Item {
                    width: parent.width
                    height: 1
                }

                // Connection & Active Scene Summary Box
                PondListRow {
                    width: parent.width
                    style: popup.style
                    rowHeight: popup.obsWidget.isConnected ? 62 : 56
                    rowRadius: popup.style.stackRowRadius
                    bordered: true
                    clickable: false

                    Column {
                        x: popup.style.spaceMd
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - popup.style.spaceMd * 2
                        spacing: 3

                        Row {
                            width: parent.width
                            spacing: 6

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 7
                                height: 7
                                radius: 3.5
                                color: popup.obsWidget.statusColor
                                opacity: popup.obsWidget.isConnected ? 1.0 : 0.4
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: popup.obsWidget.isConnected
                                    ? (popup.obsWidget.sceneName || "Connected")
                                    : (popup.obs.error ? "Connection Failed" : "OBS Not Running")
                                font.family: popup.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: popup.style.fontBody
                                color: popup.obs.error ? popup.style.errorText : popup.style.text
                                elide: Text.ElideRight
                                width: Math.max(40, parent.width - 78)
                            }
                        }

                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: {
                                if (!popup.obsWidget.isConnected)
                                    return popup.obs.error || `Waiting on ws://${popup.obsWidget.wsHost}:${popup.obsWidget.wsPort}`
                                const parts = []
                                if (popup.obsWidget.recActive)
                                    parts.push((popup.obsWidget.recPaused ? "Paused " : "REC ") + popup.obsWidget.formatDuration(popup.obs.recording.duration))
                                if (popup.obsWidget.streamActive)
                                    parts.push("LIVE " + popup.obsWidget.formatDuration(popup.obs.streaming.duration))
                                if (popup.obsWidget.vcamActive)
                                    parts.push("Virtual Cam")
                                return parts.length > 0 ? parts.join(" \u00b7 ") : "Connected \u00b7 Idle"
                            }
                            font.family: popup.style.bodyFontFamily
                            font.pixelSize: popup.style.fontCaption
                            color: popup.style.text
                            opacity: 0.6
                        }
                    }
                }

                // 2x2 Action Grid: Record, Pause, Stream, Virtual Cam
                Column {
                    width: parent.width
                    spacing: popup.style.spaceSm

                    readonly property real halfWidth: (width - popup.style.spaceSm) / 2

                    Row {
                        width: parent.width
                        spacing: popup.style.spaceSm

                        // Record
                        PondButton {
                            width: parent.parent.halfWidth
                            style: popup.style
                            variant: "secondary"
                            enabled: mainRoot.interactive && popup.obsWidget.isConnected
                            iconSource: Qt.resolvedUrl(popup.obsWidget.recActive ? "../PondShared/assets/obs/stop.svg" : "../PondShared/assets/obs/record.svg")
                            iconSize: 16
                            text: popup.obsWidget.recActive ? "Stop Rec" : "Record"
                            restFill: popup.obsWidget.recActive ? Qt.alpha(popup.style.recRed, 0.16) : popup.style.drawerFill
                            hoverFill: popup.obsWidget.recActive ? Qt.alpha(popup.style.recRed, 0.26) : popup.style.controlHover
                            textColor: popup.obsWidget.recActive ? popup.style.recRed : popup.style.text
                            onClicked: popup.obs.toggleRecord()
                        }

                        // Pause / Resume Record
                        PondButton {
                            width: parent.parent.halfWidth
                            style: popup.style
                            variant: "secondary"
                            enabled: mainRoot.interactive && popup.obsWidget.recActive
                            iconSource: Qt.resolvedUrl(popup.obsWidget.recPaused ? "../PondShared/assets/media/play.svg" : "../PondShared/assets/media/pause.svg")
                            iconSize: 16
                            text: popup.obsWidget.recPaused ? "Resume" : "Pause"
                            restFill: popup.obsWidget.recPaused ? Qt.alpha(popup.style.lowAmber, 0.16) : popup.style.drawerFill
                            hoverFill: popup.obsWidget.recPaused ? Qt.alpha(popup.style.lowAmber, 0.26) : popup.style.controlHover
                            textColor: popup.obsWidget.recPaused ? popup.style.lowAmber : popup.style.text
                            onClicked: popup.obs.toggleRecordPause()
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: popup.style.spaceSm

                        // Stream
                        PondButton {
                            width: parent.parent.halfWidth
                            style: popup.style
                            variant: "secondary"
                            enabled: mainRoot.interactive && popup.obsWidget.isConnected
                            iconSource: Qt.resolvedUrl("../PondShared/assets/obs/stream.svg")
                            iconSize: 16
                            text: popup.obsWidget.streamActive ? "Stop Live" : "Stream"
                            restFill: popup.obsWidget.streamActive ? Qt.alpha(popup.style.accent, 0.18) : popup.style.drawerFill
                            hoverFill: popup.obsWidget.streamActive ? Qt.alpha(popup.style.accent, 0.28) : popup.style.controlHover
                            textColor: popup.obsWidget.streamActive ? popup.style.accent : popup.style.text
                            onClicked: popup.obs.toggleStream()
                        }

                        // Virtual Camera
                        PondButton {
                            width: parent.parent.halfWidth
                            style: popup.style
                            variant: "secondary"
                            enabled: mainRoot.interactive && popup.obsWidget.isConnected
                            iconSource: Qt.resolvedUrl("../PondShared/assets/obs/camera.svg")
                            iconSize: 16
                            text: popup.obsWidget.vcamActive ? "Cam On" : "Virtual Cam"
                            restFill: popup.obsWidget.vcamActive ? Qt.alpha(popup.style.chargeGreen, 0.16) : popup.style.drawerFill
                            hoverFill: popup.obsWidget.vcamActive ? Qt.alpha(popup.style.chargeGreen, 0.26) : popup.style.controlHover
                            textColor: popup.obsWidget.vcamActive ? popup.style.chargeGreen : popup.style.text
                            onClicked: popup.obs.toggleVirtualCam()
                        }
                    }
                }

                // Studio Mode Toggle Row
                Item {
                    width: parent.width
                    height: 28

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Studio Mode"
                        font.family: popup.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: popup.style.fontBody
                        color: popup.style.text
                    }

                    PondToggle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        style: popup.style
                        enabled: mainRoot.interactive && popup.obsWidget.isConnected
                        checked: popup.obsWidget.studioActive
                        onToggled: popup.obs.toggleStudioMode()
                    }
                }
            }
        }
    }

    // Page 2: WebSocket Connection Settings
    Component {
        id: settingsPage

        Item {
            id: settingsRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property real naturalHeight: settingsCol.implicitHeight + popup.style.panelPadding * 2
            readonly property real headerDividerY: 63.5

            width: popup.style.panelWidth
            implicitWidth: width
            implicitHeight: naturalHeight

            Component.onCompleted: {
                hostField.text = popup.obsWidget.wsHost
                portField.text = String(popup.obsWidget.wsPort)
                passField.text = popup.obsWidget.wsPassword
            }

            Column {
                id: settingsCol
                x: popup.style.panelPadding
                y: popup.style.panelPadding
                width: settingsRoot.width - popup.style.panelPadding * 2
                spacing: popup.style.spaceMd

                Text {
                    height: popup.style.iconButtonSize
                    verticalAlignment: Text.AlignVCenter
                    text: "WebSocket"
                    font.family: popup.style.titleFontFamily
                    font.pixelSize: popup.style.fontSectionTitle
                    color: popup.style.text
                }

                // Spacer for CardLayer's built-in header divider at headerDividerY (63.5)
                Item {
                    width: parent.width
                    height: 1
                }

                Column {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Host"
                        color: popup.style.text
                        font.family: popup.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: popup.style.fontBody
                    }

                    PondField {
                        id: hostField
                        width: parent.width
                        style: popup.style
                        placeholderText: "localhost"
                    }
                }

                Column {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Port"
                        color: popup.style.text
                        font.family: popup.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: popup.style.fontBody
                    }

                    PondField {
                        id: portField
                        width: parent.width
                        style: popup.style
                        placeholderText: "4455"
                    }
                }

                Column {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: "Password (optional)"
                        color: popup.style.text
                        font.family: popup.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: popup.style.fontBody
                    }

                    PondField {
                        id: passField
                        width: parent.width
                        style: popup.style
                        password: true
                        placeholderText: "Leave empty if auth is off"
                        onAccepted: saveWsBtn.saveAndReturn()
                    }
                }

                PondButton {
                    id: saveWsBtn

                    function saveAndReturn() {
                        const portNum = parseInt(portField.text, 10)
                        popup.obsWidget.saveWsConfig(
                            hostField.text,
                            Number.isFinite(portNum) ? portNum : 4455,
                            passField.text
                        )
                        if (settingsRoot.stackController)
                            settingsRoot.stackController.pop(false)
                    }

                    width: parent.width
                    style: popup.style
                    variant: "primary"
                    text: "Save & Reconnect"
                    enabled: settingsRoot.interactive
                    onClicked: saveAndReturn()
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import Yasb
import Yasb.Common
import Yasb.Themes
import "../PondShared"

// PondOS Wi-Fi Modal with CardStack matching bflycomputer/pond-interface shell/wifi/*
BackdropPopup {
    id: popup

    required property PondStyle style
    required property WifiNetworks wifi
    required property NetworkConnections connections
    property string edge: "left"
    property int openDuration: 220
    property int closeDuration: 180
    property real reveal: 0

    property string pendingSsid: ""
    property string statusPhase: "idle" // idle, connecting, connected, failed, disconnected
    property string statusMessage: ""
    property bool returningToNetworks: false

    readonly property var errorTexts: ({
        accessDenied: "Location services are turned off",
        scanFailed: "Could not search for networks",
        radioDenied: "Could not turn Wi-Fi on or off",
        connectFailed: "Could not connect",
        invalidCredential: "Wrong password",
        networkNotAvailable: "Network not available",
        timeout: "The connection timed out",
        accessRevoked: "Access to Wi-Fi was revoked",
        unsupportedAuthenticationProtocol: "Security not supported"
    })

    function prepareStack() {
        closeDelay.stop()
        passwordErrorDelay.stop()
        returningToNetworks = false
        statusPhase = "idle"
        statusMessage = ""
        stack.openRoot()
    }

    function openStack() {
        prepareStack()
        open()
    }

    function connectNetwork(ssid: string, password: string, hidden: bool, autoConnect: bool) {
        closeDelay.stop()
        passwordErrorDelay.stop()
        pendingSsid = ssid || "Hidden network"
        statusPhase = "connecting"
        statusMessage = `Connecting to \u201c${pendingSsid}\u201d...`
        if (stack.currentPage !== "status")
            stack.push("status", { ssid: pendingSsid })
        if (hidden)
            wifi.connectHidden(ssid, password, autoConnect)
        else
            wifi.connectTo(ssid, password, autoConnect)
    }

    function disconnectActive() {
        closeDelay.stop()
        passwordErrorDelay.stop()
        statusPhase = "disconnected"
        statusMessage = "Disconnecting..."
        if (stack.currentPage !== "status")
            stack.push("status", null)
        wifi.disconnectNetwork()
        returningToNetworks = true
        disconnectReturnTimer.restart()
    }

    function forgetNetwork(ssid: string) {
        closeDelay.stop()
        passwordErrorDelay.stop()
        statusPhase = "disconnected"
        statusMessage = `Forgetting \u201c${ssid}\u201d...`
        if (stack.currentPage !== "status")
            stack.push("status", null)
        wifi.forget(ssid)
        returningToNetworks = true
        disconnectReturnTimer.restart()
    }

    function signalIconPath(quality: int): string {
        if (quality >= 66) return "../PondShared/assets/wifi/signal-3.svg"
        if (quality >= 33) return "../PondShared/assets/wifi/signal-2.svg"
        return "../PondShared/assets/wifi/signal-1.svg"
    }

    component ScrollShade: Rectangle {
        required property Flickable view
        height: 16
        visible: opacity > 0.001
        opacity: view && view.contentY > 0.5 ? 1 : 0
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.20) }
            GradientStop { position: 1; color: "transparent" }
        }
        Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.Linear } }
    }

    component PondCheckBox: Item {
        id: cbRoot
        required property PondStyle style
        property bool checked: false
        property bool interactive: true
        signal toggled(bool checked)
        implicitWidth: 24; implicitHeight: 24
        Rectangle {
            anchors.fill: parent; radius: 6
            color: cbHover.hovered ? cbRoot.style.checkHover : cbRoot.style.checkFill
            Behavior on color { ColorAnimation { duration: cbRoot.style.controlDuration } }
        }
        Shape {
            anchors.centerIn: parent; width: 20; height: 20; visible: cbRoot.checked
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: cbRoot.style.checkMark; strokeWidth: 2
                capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; fillColor: "transparent"
                startX: 4; startY: 10
                PathLine { x: 8; y: 14 }
                PathLine { x: 16; y: 6 }
            }
        }
        HoverHandler { id: cbHover; enabled: cbRoot.interactive; cursorShape: Qt.PointingHandCursor }
        TapHandler { enabled: cbRoot.interactive; onTapped: cbRoot.toggled(!cbRoot.checked) }
    }

    component PondDetailLine: Item {
        id: detLine
        required property PondStyle style
        property string label: ""
        property string value: "\u2014"
        implicitWidth: 276; implicitHeight: 30
        Text {
            x: 0; y: 0; text: detLine.label; color: detLine.style.text
            font.family: detLine.style.bodyFontFamily; font.weight: Font.Medium; font.pixelSize: 15
        }
        Text {
            x: 0; y: 21; width: parent.width; elide: Text.ElideRight; text: detLine.value
            color: detLine.style.text; opacity: 0.7
            font.family: detLine.style.bodyFontFamily; font.weight: Font.Normal; font.pixelSize: 13
        }
    }

    component PondActionButton: Rectangle {
        id: actBtn
        required property PondStyle style
        property string text: ""
        property real textOpacity: 0.8
        property bool interactive: true
        signal clicked
        implicitWidth: 146; implicitHeight: 40; radius: 10
        color: actMouse.containsMouse && actBtn.interactive ? actBtn.style.drawerHover : actBtn.style.drawerFill
        opacity: actBtn.interactive ? 1 : 0.4
        Behavior on color { ColorAnimation { duration: actBtn.style.controlDuration; easing.type: Easing.OutCubic } }
        Text {
            anchors.centerIn: parent; text: actBtn.text; color: actBtn.style.text; opacity: actBtn.textOpacity
            font.family: actBtn.style.bodyFontFamily; font.weight: Font.Medium; font.pixelSize: 13
        }
        MouseArea {
            id: actMouse; anchors.fill: parent; enabled: actBtn.interactive; hoverEnabled: true
            cursorShape: Qt.PointingHandCursor; onClicked: actBtn.clicked()
        }
    }

    component PondShadow: Item {
        id: shadowRoot
        property real cornerRadius: 0
        property var shadows: []
        Repeater {
            model: shadowRoot.shadows
            delegate: RectangularShadow {
                required property var modelData
                anchors.fill: parent
                offset: Qt.vector2d(modelData.x, modelData.y)
                radius: shadowRoot.cornerRadius; blur: modelData.blur; spread: 0
                color: Qt.rgba(0, 0, 0, modelData.alpha); antialiasing: true; cached: false
            }
        }
    }

    // Crisp 17.5x12.8 stretched signal icon inside 20x20 box matching shell/wifi/SignalIcon.qml
    component WifiSignalIcon: Item {
        id: sigRoot
        property int quality: 80
        property PondStyle iconStyle: popup.style

        implicitWidth: 20
        implicitHeight: 20

        Image {
            anchors.centerIn: parent
            width: 17.5
            height: 12.8
            source: Qt.resolvedUrl(popup.signalIconPath(sigRoot.quality))
            sourceSize: Qt.size(35, 26)
            fillMode: Image.Stretch
            smooth: true
            antialiasing: true
            layer.enabled: !Qt.colorEqual(sigRoot.iconStyle.text, "#FFFFFF")
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: sigRoot.iconStyle.text
            }
        }
    }

    title: "Wifi"
    width: stack.width
    height: stack.height
    windowWidth: 440
    windowHeight: 540
    backdropItem: wifiBackdropMask
    enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: popup.openDuration; easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: popup.closeDuration; easing.type: Easing.InCubic }
    onVisibleChanged: {
        if (!visible) {
            reveal = 0
            closeDelay.stop()
            passwordErrorDelay.stop()
            disconnectReturnTimer.stop()
            stack.reset()
        }
    }

    // Monitor WifiNetworks state changes to drive the Status card transitions
    Connections {
        target: popup.wifi

        function onStateChanged() {
            if (!popup.visible)
                return
            if (popup.wifi.error !== "") {
                popup.statusPhase = "failed"
                popup.statusMessage = popup.errorTexts[popup.wifi.error] ?? popup.wifi.error
                if (popup.stack.currentPage !== "status")
                    popup.stack.push("status", { ssid: popup.pendingSsid })
                if (popup.wifi.error === "invalidCredential")
                    passwordErrorDelay.restart()
            } else if (!popup.wifi.connecting && popup.statusPhase === "connecting") {
                if (popup.connections.primary.kind === "wifi") {
                    popup.statusPhase = "connected"
                    popup.statusMessage = `Connected to \u201c${popup.connections.primary.ssid || popup.pendingSsid}\u201d`
                    closeDelay.restart()
                }
            }
        }
    }

    Timer {
        id: closeDelay
        interval: 1200
        onTriggered: popup.close()
    }

    Timer {
        id: passwordErrorDelay
        interval: 1100
        onTriggered: {
            if (stack.currentPage === "status")
                stack.pop(true)
        }
    }

    Timer {
        id: disconnectReturnTimer
        interval: 450
        onTriggered: {
            if (stack.currentPage === "status")
                stack.pop(false)
        }
    }

    Rectangle {
        id: wifiBackdropMask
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
            drawer: networksPage,
            join: joinPage,
            details: detailsPage,
            add: addNetworkPage,
            status: statusPage
        })
    }

    // Page 1: Networks Drawer (306px tall, 300px wide rows, radius 12)
    Component {
        id: networksPage

        Item {
            id: netRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property bool showEthernet: popup.connections.primary.kind === "ethernet"
            readonly property int viewportHeight: 306
            readonly property string errMsg: popup.wifi.error !== ""
                ? (popup.errorTexts[popup.wifi.error] ?? popup.wifi.error) : ""

            implicitWidth: netRoot.style.panelWidth
            implicitHeight: viewportHeight + (errMsg !== "" ? 44 : 0)

            PondPanelSurface {
                anchors.fill: parent
                style: netRoot.style
                stacked: true

                Text {
                    x: 19.5
                    y: 19.5
                    text: "Wifi"
                    color: netRoot.style.text
                    font.family: netRoot.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: 20
                }

                PondToggle {
                    x: 241.5
                    y: 19.5
                    style: netRoot.style
                    trackAlpha: netRoot.style.drawerToggleAlpha
                    checked: popup.wifi.enabled
                    enabled: netRoot.interactive && popup.wifi.available
                    onToggled: checked => popup.wifi.setEnabled(checked)
                }

                // Wired Ethernet row when connected via cable
                Item {
                    id: ethRow
                    x: 8
                    y: 64
                    width: netRoot.style.rowWidth
                    height: netRoot.showEthernet ? netRoot.style.rowHeight : 0
                    visible: netRoot.showEthernet

                    Rectangle {
                        anchors.fill: parent
                        radius: netRoot.style.rowRadius
                        color: ethHover.hovered ? netRoot.style.drawerRowHover : "transparent"
                    }

                    Image {
                        x: 12
                        y: 12
                        width: 20
                        height: 20
                        source: Qt.resolvedUrl("../PondShared/assets/wifi/ethernet.svg")
                        sourceSize: Qt.size(40, 40)
                        fillMode: Image.PreserveAspectFit
                        layer.enabled: !Qt.colorEqual(netRoot.style.text, "#FFFFFF")
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: netRoot.style.text
                        }
                    }

                    Text {
                        x: 40
                        anchors.verticalCenter: parent.verticalCenter
                        width: 170
                        elide: Text.ElideRight
                        text: popup.connections.primary.name || "Ethernet"
                        color: netRoot.style.text
                        font.family: netRoot.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: 13
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Connected"
                        color: netRoot.style.text
                        opacity: 0.55
                        font.family: netRoot.style.bodyFontFamily
                        font.pixelSize: 12
                    }

                    HoverHandler { id: ethHover }
                }

                ListView {
                    id: netList

                    x: 8
                    y: netRoot.showEthernet ? 108 : 64
                    width: netRoot.style.rowWidth
                    height: Math.max(0, netRoot.viewportHeight - y)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: 0
                    visible: popup.wifi.available && popup.wifi.enabled
                    model: popup.wifi.networks
                    footerPositioning: ListView.InlineFooter
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                    readonly property int sbPad: 0

                    delegate: Item {
                        id: nRow

                        required property string ssid
                        required property bool hidden
                        required property int quality
                        required property bool secured
                        required property bool connected
                        required property bool known
                        required property bool autoConnect

                        readonly property string displayName: hidden ? "Hidden network" : ssid

                        width: netRoot.style.rowWidth
                        height: netRoot.style.rowHeight

                        Rectangle {
                            anchors.fill: parent
                            radius: netRoot.style.rowRadius
                            color: rowHover.hovered ? netRoot.style.drawerRowHover : "transparent"
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: netRoot.interactive
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                const payload = {
                                    ssid: nRow.ssid,
                                    hidden: nRow.hidden,
                                    quality: nRow.quality,
                                    secured: nRow.secured,
                                    connected: nRow.connected,
                                    known: nRow.known,
                                    autoConnect: nRow.autoConnect
                                }
                                if (mouse.button === Qt.RightButton) {
                                    if (nRow.connected || nRow.known)
                                        netRoot.stackController.push("details", payload)
                                    return
                                }
                                if (nRow.connected) {
                                    netRoot.stackController.push("details", payload)
                                } else if (nRow.hidden) {
                                    netRoot.stackController.push("add", null)
                                } else if (nRow.secured && !nRow.known) {
                                    netRoot.stackController.push("join", payload)
                                } else {
                                    popup.connectNetwork(nRow.ssid, "", false, nRow.autoConnect)
                                }
                            }
                        }

                        WifiSignalIcon {
                            x: 12
                            y: 12
                            quality: nRow.quality
                            iconStyle: netRoot.style
                        }

                        Text {
                            x: 40
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(40, (nRow.connected ? 202 : 264) - netList.sbPad - x)
                            elide: Text.ElideRight
                            text: nRow.displayName
                            color: netRoot.style.text
                            font.family: netRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 13
                        }

                        Image {
                            id: lockIcon
                            visible: nRow.secured && !nRow.connected
                            x: 272 - netList.sbPad
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            source: Qt.resolvedUrl("../PondShared/assets/wifi/lock.svg")
                            sourceSize: Qt.size(32, 32)
                            layer.enabled: !Qt.colorEqual(netRoot.style.text, "#FFFFFF")
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: netRoot.style.text
                            }
                        }

                        Rectangle {
                            id: discBtn
                            visible: nRow.connected
                            x: 208 - netList.sbPad
                            y: 2
                            width: 90
                            height: 40
                            radius: 10
                            color: discHover.hovered ? netRoot.style.controlHover : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "Disconnect"
                                color: netRoot.style.text
                                opacity: discHover.hovered ? 1 : 0.8
                                font.family: netRoot.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: 13
                            }

                            HoverHandler { id: discHover; enabled: netRoot.interactive; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                enabled: netRoot.interactive
                                cursorShape: Qt.PointingHandCursor
                                onClicked: popup.disconnectActive()
                            }
                        }

                        HoverHandler { id: rowHover; enabled: netRoot.interactive; cursorShape: Qt.PointingHandCursor }
                    }

                    footer: Item {
                        width: netRoot.style.rowWidth
                        height: netRoot.style.rowHeight

                        Rectangle {
                            anchors.fill: parent
                            radius: netRoot.style.rowRadius
                            color: addHover.containsMouse ? netRoot.style.drawerRowHover
                                : Qt.alpha(netRoot.style.drawerRowHover, 0)
                            Behavior on color {
                                ColorAnimation { duration: netRoot.style.controlDuration }
                            }
                        }

                        Row {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 12
                            opacity: 0.5

                            Image {
                                width: 20
                                height: 20
                                source: Qt.resolvedUrl("../PondShared/assets/wifi/add.svg")
                                sourceSize: Qt.size(40, 40)
                                layer.enabled: !Qt.colorEqual(netRoot.style.text, "#FFFFFF")
                                layer.effect: MultiEffect {
                                    colorization: 1.0
                                    colorizationColor: netRoot.style.text
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Add a network"
                                color: netRoot.style.text
                                font.family: netRoot.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: 15
                            }
                        }

                        MouseArea {
                            id: addHover
                            anchors.fill: parent
                            enabled: netRoot.interactive
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: netRoot.stackController.push("add", null)
                        }
                    }
                }

                ScrollShade {
                    view: netList
                    x: 0
                    y: (netRoot.showEthernet ? 108 : 64) - 4
                    z: 3
                    width: parent.width
                }

                Text {
                    x: 20
                    y: netList.y + 52
                    width: 276
                    visible: !popup.wifi.available || !popup.wifi.enabled || (netList.count === 0 && popup.wifi.enabled)
                    text: !popup.wifi.available ? "No Wi-Fi adapter available."
                        : !popup.wifi.enabled ? "Wi-Fi is turned off."
                        : popup.wifi.scanning ? "Looking for networks..." : "No networks found."
                    wrapMode: Text.Wrap
                    color: netRoot.style.text
                    opacity: 0.5
                    font.family: netRoot.style.bodyFontFamily
                    font.pixelSize: 13
                }

                Text {
                    x: 20
                    y: netRoot.viewportHeight
                    width: 276
                    height: 38
                    visible: netRoot.errMsg !== ""
                    text: netRoot.errMsg
                    wrapMode: Text.Wrap
                    color: netRoot.style.errorText
                    font.family: netRoot.style.bodyFontFamily
                    font.pixelSize: 12
                }
            }
        }
    }

    // Page 2: Join Password Card (stacked over Networks)
    Component {
        id: joinPage

        Item {
            id: joinRoot

            property var stackController: null
            property var selection: ({})
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property real headerDividerY: 63.5
            readonly property bool canConnect: pwdField.text.length > 0

            implicitWidth: joinRoot.style.panelWidth
            implicitHeight: canConnect ? 260 : 199

            Behavior on implicitHeight {
                NumberAnimation { duration: joinRoot.style.openDuration; easing.type: Easing.OutCubic }
            }

            Component.onCompleted: if (interactive) pwdField.focusEditor()
            onInteractiveChanged: if (interactive) pwdField.focusEditor()

            PondPanelSurface {
                anchors.fill: parent
                style: joinRoot.style
                stacked: true

                Text {
                    x: 19.5
                    y: 19.5
                    width: 260
                    elide: Text.ElideRight
                    text: `Join \u201c${String(joinRoot.selection?.ssid || "Wifi Network")}\u201d`
                    color: joinRoot.style.text
                    font.family: joinRoot.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: 20
                }

                Text {
                    x: 19.5
                    y: 79.5
                    text: "Password"
                    color: joinRoot.style.text
                    font.family: joinRoot.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: 15
                }

                PondField {
                    id: pwdField
                    x: 19.5
                    y: 102.5
                    style: joinRoot.style
                    password: true
                    placeholderText: "Enter password"
                    onAccepted: if (joinRoot.canConnect) connectBtn.trigger()
                }

                PondCheckBox {
                    id: autoCheck
                    x: 19.5
                    y: 158.5
                    style: joinRoot.style
                    checked: true
                    interactive: joinRoot.interactive
                    onToggled: nextChecked => checked = nextChecked
                }

                Text {
                    x: 51.5
                    anchors.verticalCenter: autoCheck.verticalCenter
                    text: "Connect automatically"
                    color: joinRoot.style.text
                    font.family: joinRoot.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: 13

                    TapHandler {
                        enabled: joinRoot.interactive
                        onTapped: autoCheck.checked = !autoCheck.checked
                    }
                }

                Rectangle {
                    id: connectBtn

                    function trigger() {
                        if (joinRoot.canConnect) {
                            popup.connectNetwork(
                                String(joinRoot.selection?.ssid || ""),
                                pwdField.text,
                                false,
                                autoCheck.checked
                            )
                        }
                    }

                    x: 19.5
                    y: 196.5
                    width: joinRoot.style.fieldWidth
                    height: 48
                    radius: 24
                    visible: opacity > 0.001
                    opacity: joinRoot.canConnect ? 1 : 0
                    color: btnHover.hovered ? "#D8B8FA" : joinRoot.style.accent

                    Behavior on opacity { NumberAnimation { duration: joinRoot.style.controlDuration } }

                    Text {
                        anchors.centerIn: parent
                        text: "Connect"
                        color: joinRoot.style.accentText
                        font.family: joinRoot.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: 15
                    }

                    HoverHandler { id: btnHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: connectBtn.trigger() }
                }
            }
        }
    }

    // Page 3: Network Details Card (matching PondOS DeviceDetails + wifi/Details)
    Component {
        id: detailsPage

        Item {
            id: detRoot

            property var stackController: null
            property var selection: ({})
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property string ssidName: String(selection?.ssid || popup.connections.primary.ssid || "")
            readonly property bool isConnected: !!selection?.connected
                || (popup.connections.primary.kind === "wifi" && popup.connections.primary.ssid === ssidName)
            readonly property var detailRows: [
                { label: "Status", value: isConnected ? (popup.connections.primary.connectivity === "internet" ? "Connected" : "No internet") : "Saved network" },
                { label: "Signal Quality", value: `${selection?.quality ?? popup.connections.primary.signal ?? 0}%` },
                { label: "IPv4 Address", value: isConnected ? (popup.connections.primary.ipAddress || "\u2014") : "\u2014" },
                { label: "Adapter", value: isConnected ? (popup.connections.primary.adapter || "\u2014") : "\u2014" },
                { label: "Security", value: selection?.secured ? "WPA2 / WPA3" : "Open" }
            ]

            implicitWidth: detRoot.style.panelWidth
            implicitHeight: 120 + detailRows.length * 50

            PondPanelSurface {
                anchors.fill: parent
                style: detRoot.style
                stacked: true

                Text {
                    x: 19.5
                    y: 19.5
                    width: 245
                    elide: Text.ElideRight
                    text: detRoot.ssidName
                    color: detRoot.style.text
                    font.family: detRoot.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: 20
                }

                WifiSignalIcon {
                    x: 275.5
                    y: 23.5
                    quality: detRoot.selection?.quality ?? 80
                    iconStyle: detRoot.style
                }

                Column {
                    x: 19.5
                    y: 75.5
                    spacing: 20

                    Repeater {
                        model: detRoot.detailRows
                        delegate: PondDetailLine {
                            required property var modelData
                            style: detRoot.style
                            label: modelData.label
                            value: String(modelData.value)
                        }
                    }
                }

                PondActionButton {
                    x: 7.5
                    y: parent.height - 48.5
                    style: detRoot.style
                    text: "Forget"
                    interactive: detRoot.interactive && !!(detRoot.selection?.known || detRoot.isConnected)
                    onClicked: popup.forgetNetwork(detRoot.ssidName)
                }

                PondActionButton {
                    x: 161.5
                    y: parent.height - 48.5
                    style: detRoot.style
                    text: detRoot.isConnected ? "Disconnect" : "Connect"
                    interactive: detRoot.interactive
                    onClicked: {
                        if (detRoot.isConnected)
                            popup.disconnectActive()
                        else
                            popup.connectNetwork(detRoot.ssidName, "", false, detRoot.selection?.autoConnect ?? true)
                    }
                }
            }
        }
    }

    // Page 4: Add Network Card + PondOS SecurityMenu Overlay
    Component {
        id: addNetworkPage

        Item {
            id: addRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style

            property string selectedSecurity: "WPA2/WPA3 Personal"
            property string selectedMode: "wpa-psk"
            property bool dropdownOpen: false
            property bool hiddenNetwork: false

            readonly property var securityOptions: [
                { label: "Open (No password)", mode: "open" },
                { label: "Enhanced Open (OWE)", mode: "owe" },
                { label: "WPA Personal (Legacy)", mode: "wpa" },
                { label: "WPA2 Personal", mode: "wpa2" },
                { label: "WPA2/WPA3 Personal", mode: "wpa-psk" },
                { label: "WPA3 Personal Only", mode: "sae" },
                { label: "WPA2/3 Enterprise", mode: "wpa-eap" },
                { label: "WEP Key (Legacy)", mode: "wep" }
            ]
            readonly property bool needsPassword: selectedMode !== "open" && selectedMode !== "owe"
            readonly property real headerDividerY: 63.5
            readonly property bool headerDividerVisible: !securityDropdown.visible || securityDropdown.y > headerDividerY
            readonly property bool canConnect: ssidInput.text.trim().length > 0
                && (!needsPassword || addPwdInput.text.length > 0)

            implicitWidth: addRoot.style.panelWidth
            implicitHeight: addSubmit.y + (canConnect ? 63.5 : -0.5)

            Behavior on implicitHeight {
                NumberAnimation { duration: addRoot.style.openDuration; easing.type: Easing.OutCubic }
            }

            Component.onCompleted: if (interactive) ssidInput.focusEditor()

            PondPanelSurface {
                anchors.fill: parent
                style: addRoot.style
                stacked: true

                Item {
                    id: cardContent
                    anchors.fill: parent
                    enabled: addRoot.interactive && !addRoot.dropdownOpen
                    opacity: addRoot.dropdownOpen ? 0.2 : 1

                    Behavior on opacity {
                        NumberAnimation { duration: addRoot.style.controlDuration }
                    }

                    Text {
                        x: 19.5
                        y: 19.5
                        text: "Add network"
                        color: addRoot.style.text
                        font.family: addRoot.style.titleFontFamily
                        font.weight: Font.Normal
                        font.pixelSize: 20
                    }

                    Item {
                        id: formArea
                        x: 0
                        y: 79.5
                        width: parent.width
                        height: addRoot.needsPassword ? 292 : 216

                        // 1. Network name (SSID)
                        Text {
                            x: 19.5
                            y: 0
                            text: "Network name (SSID)"
                            color: addRoot.style.text
                            font.family: addRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 13
                        }

                        PondField {
                            id: ssidInput
                            x: 19.5
                            y: 21
                            style: addRoot.style
                            placeholderText: "Enter network name"
                            onAccepted: if (addRoot.needsPassword) addPwdInput.focusEditor()
                        }

                        // 2. Security SelectField
                        Text {
                            x: 19.5
                            y: 85
                            text: "Security"
                            color: addRoot.style.text
                            font.family: addRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 13
                        }

                        Rectangle {
                            id: securitySelect
                            x: 19.5
                            y: 106
                            width: addRoot.style.fieldWidth
                            height: addRoot.style.fieldHeight
                            radius: addRoot.style.rowRadius
                            color: secHover.hovered ? addRoot.style.drawerHover : addRoot.style.selectFill

                            Behavior on color { ColorAnimation { duration: addRoot.style.controlDuration } }

                            Text {
                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 58
                                elide: Text.ElideRight
                                text: addRoot.selectedSecurity
                                color: addRoot.style.text
                                font.family: addRoot.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: 13
                            }

                            Image {
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                source: Qt.resolvedUrl("../PondShared/assets/wifi/chevron.svg")
                                sourceSize: Qt.size(32, 32)
                                layer.enabled: !Qt.colorEqual(addRoot.style.text, "#FFFFFF")
                                layer.effect: MultiEffect {
                                    colorization: 1.0
                                    colorizationColor: addRoot.style.text
                                }
                            }

                            HoverHandler { id: secHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                enabled: addRoot.interactive && !addRoot.dropdownOpen
                                onTapped: addRoot.dropdownOpen = true
                            }
                        }

                        // 3. Password (hidden for Open / OWE networks)
                        Text {
                            x: 19.5
                            y: 170
                            visible: addRoot.needsPassword
                            text: "Password"
                            color: addRoot.style.text
                            font.family: addRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 13
                        }

                        PondField {
                            id: addPwdInput
                            x: 19.5
                            y: 191
                            visible: addRoot.needsPassword
                            style: addRoot.style
                            password: true
                            placeholderText: "Enter password"
                            onAccepted: if (addRoot.canConnect) addSubmit.trigger()
                        }

                        // 4. Hidden network checkbox
                        PondCheckBox {
                            id: hiddenCheck
                            x: 19.5
                            y: addRoot.needsPassword ? 247 : 171
                            style: addRoot.style
                            checked: addRoot.hiddenNetwork
                            interactive: addRoot.interactive && !addRoot.dropdownOpen
                            onToggled: nextChecked => addRoot.hiddenNetwork = nextChecked
                        }

                        Text {
                            x: 51.5
                            anchors.verticalCenter: hiddenCheck.verticalCenter
                            text: "Hidden network"
                            color: addRoot.style.text
                            font.family: addRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 13

                            TapHandler {
                                enabled: addRoot.interactive && !addRoot.dropdownOpen
                                onTapped: addRoot.hiddenNetwork = !addRoot.hiddenNetwork
                            }
                        }
                    }

                    // Connect pill button
                    Rectangle {
                        id: addSubmit

                        function trigger() {
                            if (addRoot.canConnect) {
                                const pwd = addRoot.needsPassword ? addPwdInput.text : ""
                                popup.connectNetwork(ssidInput.text.trim(), pwd, addRoot.hiddenNetwork, true)
                            }
                        }

                        x: 19.5
                        y: formArea.y + formArea.height
                        width: addRoot.style.fieldWidth
                        height: 48
                        radius: 24
                        visible: opacity > 0.001
                        opacity: addRoot.canConnect ? 1 : 0
                        color: addSubmitHover.hovered ? "#D8B8FA" : addRoot.style.accent

                        Behavior on opacity { NumberAnimation { duration: addRoot.style.controlDuration } }

                        Text {
                            anchors.centerIn: parent
                            text: "Connect"
                            color: addRoot.style.accentText
                            font.family: addRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 15
                        }

                        HoverHandler { id: addSubmitHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: addSubmit.trigger() }
                    }
                }

                // Outside-click dismiss layer while security menu is open
                Item {
                    anchors.fill: parent
                    enabled: addRoot.interactive && addRoot.dropdownOpen
                    TapHandler { onTapped: addRoot.dropdownOpen = false }
                }

                // Floating SecurityMenu matching shell/wifi/SecurityMenu.qml
                Item {
                    id: securityDropdown

                    readonly property real anchorY: formArea.y + securitySelect.y
                    readonly property real menuHeight: Math.min(272, addRoot.securityOptions.length * 40 + 16)

                    x: 19.5
                    y: Math.max(16, Math.min(addRoot.implicitHeight - menuHeight - 16, anchorY - menuHeight / 2))
                    z: 20
                    width: 276
                    height: menuHeight
                    visible: addRoot.dropdownOpen || opacity > 0.001
                    enabled: addRoot.dropdownOpen
                    opacity: addRoot.dropdownOpen ? 1 : 0
                    scale: addRoot.dropdownOpen ? 1 : 0.96
                    transformOrigin: Item.Top

                    onVisibleChanged: {
                        if (visible && addRoot.dropdownOpen) {
                            const idx = Math.max(0, addRoot.securityOptions.findIndex(o => o.mode === addRoot.selectedMode))
                            optionList.currentIndex = idx
                            optionList.positionViewAtIndex(idx, ListView.Contain)
                            optionList.forceActiveFocus()
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                    }

                    PondShadow {
                        anchors.fill: parent
                        cornerRadius: 16
                        shadows: addRoot.style.controlShadows
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 16
                        color: addRoot.style.menuSurface
                        border.color: addRoot.style.menuBorder
                        border.width: 1
                        clip: true

                        ListView {
                            id: optionList

                            x: 8
                            y: 8
                            width: 259
                            height: securityDropdown.height - 16
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: addRoot.securityOptions
                            keyNavigationEnabled: true
                            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                            Keys.onEscapePressed: addRoot.dropdownOpen = false
                            Keys.onReturnPressed: {
                                const opt = addRoot.securityOptions[currentIndex]
                                if (opt) {
                                    addRoot.selectedSecurity = opt.label
                                    addRoot.selectedMode = opt.mode
                                    addRoot.dropdownOpen = false
                                }
                            }

                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                            delegate: Rectangle {
                                id: secOpt
                                required property var modelData
                                required property int index

                                width: optionList.width
                                height: 40
                                radius: 12
                                color: modelData.mode === addRoot.selectedMode || secOptHover.hovered
                                    || (optionList.activeFocus && index === optionList.currentIndex)
                                    ? addRoot.style.menuRowHover : "transparent"

                                Text {
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 24
                                    elide: Text.ElideRight
                                    text: secOpt.modelData.label
                                    color: addRoot.style.text
                                    font.family: addRoot.style.bodyFontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: 13
                                }

                                HoverHandler { id: secOptHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler {
                                    onTapped: {
                                        addRoot.selectedSecurity = secOpt.modelData.label
                                        addRoot.selectedMode = secOpt.modelData.mode
                                        addRoot.dropdownOpen = false
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Page 5: Connection Status Card (112px stacked card)
    Component {
        id: statusPage

        Item {
            id: statRoot

            property var stackController: null
            property var selection: ({})
            property bool interactive: true
            property PondStyle style: popup.style
            readonly property bool headerDividerVisible: false

            implicitWidth: statRoot.style.panelWidth
            implicitHeight: 112

            PondPanelSurface {
                anchors.fill: parent
                style: statRoot.style
                stacked: true

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 40
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: popup.statusMessage
                    color: popup.statusPhase === "failed" ? statRoot.style.accent : statRoot.style.text
                    font.family: statRoot.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: 20
                }
            }
        }
    }
}

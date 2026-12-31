pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import Yasb
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS Wi-Fi Modal with CardStack matching bflycomputer/pond-interface shell/wifi/*
BackdropPopup {
    id: popup

    required property PondStyle style
    required property WifiNetworks wifi
    required property NetworkConnections connections
    property string edge: "left"
    property int openDuration: style.openDuration
    property int closeDuration: style.closeDuration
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
        if (quality >= 66) return "../Shared/assets/wifi/signal-3.svg"
        if (quality >= 33) return "../Shared/assets/wifi/signal-2.svg"
        return "../Shared/assets/wifi/signal-1.svg"
    }

    // Crisp 17.5x12.8 stretched signal icon inside 20x20 box
    component WifiSignalIcon: Item {
        id: sigRoot
        property int quality: 80
        property PondStyle iconStyle: popup.style

        implicitWidth: 20
        implicitHeight: 20

        PondIcon {
            anchors.centerIn: parent
            style: sigRoot.iconStyle
            iconWidth: 17.5
            iconHeight: 12.8
            fillMode: Image.Stretch
            source: Qt.resolvedUrl(popup.signalIconPath(sigRoot.quality))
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

    readonly property bool _targetWifiConnected: {
        if (!popup.visible || popup.statusPhase !== "connecting")
            return false
        if (popup.wifi.connecting || popup.wifi.error !== "")
            return false
        if (popup.connections.primary?.kind === "wifi") {
            const primarySsid = popup.connections.primary.ssid || ""
            if (!primarySsid || !popup.pendingSsid || primarySsid === popup.pendingSsid || popup.pendingSsid === "Hidden network")
                return true
        }
        for (let i = 0; i < networkModelTracker.count; i++) {
            const n = networkModelTracker.itemAt(i)
            if (n && n.connected && (!popup.pendingSsid || popup.pendingSsid === "Hidden network" || n.ssid === popup.pendingSsid))
                return true
        }
        return false
    }

    function markWifiConnected() {
        if (popup.statusPhase !== "connecting")
            return
        const connectedSsid = popup.connections.primary?.ssid || popup.pendingSsid
        popup.statusPhase = "connected"
        popup.statusMessage = `Connected to \u201c${connectedSsid}\u201d`
        closeDelay.restart()
    }

    on_TargetWifiConnectedChanged: {
        if (_targetWifiConnected)
            markWifiConnected()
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
                if (stack.currentPage !== "status")
                    stack.push("status", { ssid: popup.pendingSsid })
                if (popup.wifi.error === "invalidCredential")
                    passwordErrorDelay.restart()
            } else if (popup._targetWifiConnected) {
                popup.markWifiConnected()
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

    Repeater {
        id: networkModelTracker

        model: popup.visible ? popup.wifi.networks : null
        delegate: Item {
            required property string ssid
            required property bool hidden
            required property int quality
            required property bool secured
            required property bool connected
            required property bool known
            required property bool autoConnect

            visible: false
            width: 0
            height: 0
        }
    }

    CardStack {
        id: stack

        style: popup.style
        opacity: popup.reveal
        scale: popup.style.popupClosedScale + popup.reveal * (1 - popup.style.popupClosedScale)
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
            readonly property bool captivePortal: popup.connections.primary.connectivity === "constrained"
            readonly property int viewportHeight: 306
            readonly property string errMsg: popup.wifi.error !== ""
                ? (popup.errorTexts[popup.wifi.error] ?? popup.wifi.error) : ""

            implicitWidth: netRoot.style.panelWidth
            implicitHeight: viewportHeight + (errMsg !== "" ? 44 : 0) + (captivePortal ? 48 : 0)

            Text {
                x: netRoot.style.panelPadding
                y: netRoot.style.panelPadding
                text: "Wifi"
                color: netRoot.style.text
                font.family: netRoot.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: netRoot.style.fontSectionTitle
            }

            PondToggle {
                x: 242
                y: netRoot.style.panelPadding
                style: netRoot.style
                trackAlpha: netRoot.style.drawerToggleAlpha
                checked: popup.wifi.enabled
                enabled: netRoot.interactive && popup.wifi.available
                onToggled: checked => popup.wifi.setEnabled(checked)
            }

            // Captive portal sign-in prompt when network requires web login
            PondListRow {
                id: portalRow
                x: netRoot.style.stackInset
                y: 64
                width: netRoot.style.rowWidth
                style: netRoot.style
                rowHeight: netRoot.captivePortal ? netRoot.style.rowHeight : 0
                rowRadius: netRoot.style.stackRowRadius
                visible: netRoot.captivePortal
                bordered: true
                restFill: Qt.alpha(netRoot.style.accent, 0.14)
                hoverFill: Qt.alpha(netRoot.style.accent, 0.24)
                borderColor: Qt.alpha(netRoot.style.accent, 0.45)
                onClicked: Qt.openUrlExternally("http://www.msftconnecttest.com/redirect")

                PondIcon {
                    x: 12
                    y: 12
                    style: netRoot.style
                    size: 18
                    source: Qt.resolvedUrl("../Shared/assets/wifi/no-internet.svg")
                    tintColor: netRoot.style.accent
                    tinted: true
                    forceTint: true
                }

                Text {
                    x: 38
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 70
                    elide: Text.ElideRight
                    text: "Sign in to network"
                    color: netRoot.style.accent
                    font.family: netRoot.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: netRoot.style.fontBody
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u2197"
                    color: netRoot.style.accent
                    font.family: netRoot.style.bodyFontFamily
                    font.pixelSize: 13
                }
            }

            // Wired Ethernet row when connected via cable
            PondListRow {
                id: ethRow
                x: netRoot.style.stackInset
                y: netRoot.captivePortal ? 112 : 64
                width: netRoot.style.rowWidth
                style: netRoot.style
                rowHeight: netRoot.showEthernet ? netRoot.style.rowHeight : 0
                rowRadius: netRoot.style.stackRowRadius
                clickable: false
                visible: netRoot.showEthernet

                PondIcon {
                    x: 12
                    y: 12
                    style: netRoot.style
                    size: 20
                    source: Qt.resolvedUrl("../Shared/assets/wifi/ethernet.svg")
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
                    font.pixelSize: netRoot.style.fontBody
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: netRoot.style.spaceMd
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Connected"
                    color: netRoot.style.text
                    opacity: 0.55
                    font.family: netRoot.style.bodyFontFamily
                    font.pixelSize: netRoot.style.fontCaption
                }
            }

            ListView {
                id: netList

                x: netRoot.style.stackInset
                y: (netRoot.captivePortal ? 112 : 64) + (netRoot.showEthernet ? 44 : 0)
                width: netRoot.style.rowWidth
                height: Math.max(0, netRoot.viewportHeight + (netRoot.captivePortal ? 48 : 0) - y - netRoot.style.stackInset)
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
                        radius: netRoot.style.stackRowRadius
                        color: rowHover.hovered ? netRoot.style.drawerRowHover : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: netRoot.style.controlDuration; easing.type: Easing.OutCubic }
                        }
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
                        font.pixelSize: netRoot.style.fontBody
                    }

                    PondIcon {
                        visible: nRow.secured && !nRow.connected
                        x: 272 - netList.sbPad
                        anchors.verticalCenter: parent.verticalCenter
                        style: netRoot.style
                        size: 16
                        source: Qt.resolvedUrl("../Shared/assets/wifi/lock.svg")
                    }

                    PondButton {
                        id: discBtn
                        visible: nRow.connected
                        x: 208 - netList.sbPad
                        y: 2
                        width: 90
                        style: netRoot.style
                        variant: "ghost"
                        text: "Disconnect"
                        labelOpacity: discBtn.hovered ? 1.0 : 0.8
                        enabled: netRoot.interactive
                        onClicked: popup.disconnectActive()
                    }

                    HoverHandler { id: rowHover; enabled: netRoot.interactive; cursorShape: Qt.PointingHandCursor }
                }

                footer: PondListRow {
                    width: netRoot.style.rowWidth
                    style: netRoot.style
                    rowHeight: netRoot.style.rowHeight
                    rowRadius: netRoot.style.stackRowRadius
                    enabled: netRoot.interactive
                    onClicked: netRoot.stackController.push("add", null)

                    Row {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: netRoot.style.spaceMd
                        opacity: 0.5

                        PondIcon {
                            style: netRoot.style
                            size: 20
                            source: Qt.resolvedUrl("../Shared/assets/wifi/add.svg")
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Add a network"
                            color: netRoot.style.text
                            font.family: netRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: netRoot.style.fontBody
                        }
                    }
                }
            }

            PondScrollShade {
                style: netRoot.style
                shown: netList.contentY > 0.5
                x: 0
                y: (netRoot.showEthernet ? 108 : 64) - 4
                z: 3
                width: parent.width
            }

            Text {
                x: netRoot.style.panelPadding
                y: netList.y + 52
                width: netRoot.style.fieldWidth
                visible: !popup.wifi.available || !popup.wifi.enabled || (netList.count === 0 && popup.wifi.enabled)
                text: !popup.wifi.available ? "No Wi-Fi adapter available."
                    : !popup.wifi.enabled ? "Wi-Fi is turned off."
                    : popup.wifi.scanning ? "Looking for networks..." : "No networks found."
                wrapMode: Text.Wrap
                color: netRoot.style.text
                opacity: 0.5
                font.family: netRoot.style.bodyFontFamily
                font.pixelSize: netRoot.style.fontBody
            }

            Text {
                x: netRoot.style.panelPadding
                y: netRoot.viewportHeight
                width: netRoot.style.fieldWidth
                height: 38
                visible: netRoot.errMsg !== ""
                text: netRoot.errMsg
                wrapMode: Text.Wrap
                color: netRoot.style.errorText
                font.family: netRoot.style.bodyFontFamily
                font.pixelSize: netRoot.style.fontCaption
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

            Text {
                x: joinRoot.style.panelPadding
                y: joinRoot.style.panelPadding
                width: 260
                elide: Text.ElideRight
                text: `Join \u201c${String(joinRoot.selection?.ssid || "Wifi Network")}\u201d`
                color: joinRoot.style.text
                font.family: joinRoot.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: joinRoot.style.fontSectionTitle
            }

            Text {
                x: joinRoot.style.panelPadding
                y: 80
                text: "Password"
                color: joinRoot.style.text
                font.family: joinRoot.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: joinRoot.style.fontBody
            }

            PondField {
                id: pwdField
                x: joinRoot.style.panelPadding
                y: 102
                style: joinRoot.style
                password: true
                placeholderText: "Enter password"
                onAccepted: if (joinRoot.canConnect) connectBtn.trigger()
            }

            PondCheckBox {
                id: autoCheck
                x: joinRoot.style.panelPadding
                y: 158
                style: joinRoot.style
                checked: true
                enabled: joinRoot.interactive
                onToggled: checked = !checked
            }

            Text {
                x: 52
                anchors.verticalCenter: autoCheck.verticalCenter
                text: "Connect automatically"
                color: joinRoot.style.text
                font.family: joinRoot.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: joinRoot.style.fontBody

                TapHandler {
                    enabled: joinRoot.interactive
                    onTapped: autoCheck.checked = !autoCheck.checked
                }
            }

            PondButton {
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

                x: joinRoot.style.panelPadding
                y: 196
                width: joinRoot.style.fieldWidth
                style: joinRoot.style
                variant: "primary"
                text: "Connect"
                visible: opacity > 0.001
                opacity: joinRoot.canConnect ? 1 : 0
                enabled: joinRoot.interactive && joinRoot.canConnect
                onClicked: connectBtn.trigger()
            }
        }
    }

    // Page 3: Network Details Card
    Component {
        id: detailsPage

        Item {
            id: detRoot

            property var stackController: null
            property var selection: ({})
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property string ssidName: String(selection?.ssid || popup.connections.primary.ssid || "")
            readonly property var liveNetwork: {
                if (ssidName !== "") {
                    for (let i = 0; i < networkModelTracker.count; i++) {
                        const n = networkModelTracker.itemAt(i)
                        if (n && n.ssid === ssidName)
                            return n
                    }
                }
                return null
            }
            readonly property bool isConnected: {
                if (popup.connections.primary.kind === "wifi" && popup.connections.primary.ssid === ssidName)
                    return true
                if (liveNetwork !== null)
                    return !!liveNetwork.connected
                return false
            }
            readonly property bool isKnown: !!(liveNetwork?.known ?? selection?.known)
            readonly property int liveQuality: liveNetwork?.quality ?? selection?.quality ?? popup.connections.primary.signal ?? 0
            readonly property bool liveSecured: !!(liveNetwork?.secured ?? selection?.secured)
            readonly property bool liveAutoConnect: liveNetwork?.autoConnect ?? selection?.autoConnect ?? true
            readonly property var detailRows: [
                { label: "Status", value: isConnected ? (popup.connections.primary.connectivity === "internet" ? "Connected" : popup.connections.primary.connectivity === "constrained" ? "Sign in required" : "No internet") : (isKnown ? "Saved network" : "Disconnected") },
                { label: "Signal Quality", value: `${liveQuality}%` },
                { label: "IPv4 Address", value: isConnected ? (popup.connections.primary.ipAddress || "\u2014") : "\u2014" },
                { label: "Adapter", value: isConnected ? (popup.connections.primary.adapter || "\u2014") : "\u2014" },
                { label: "Security", value: liveSecured ? "WPA2 / WPA3" : "Open" }
            ]

            implicitWidth: detRoot.style.panelWidth
            implicitHeight: 120 + detailRows.length * 50

            Text {
                x: detRoot.style.panelPadding
                y: detRoot.style.panelPadding
                width: 245
                elide: Text.ElideRight
                text: detRoot.ssidName
                color: detRoot.style.text
                font.family: detRoot.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: detRoot.style.fontSectionTitle
            }

            WifiSignalIcon {
                x: 276
                y: 24
                quality: detRoot.liveQuality
                iconStyle: detRoot.style
            }

            Column {
                x: detRoot.style.panelPadding
                y: 76
                spacing: detRoot.style.panelPadding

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

            PondButton {
                x: detRoot.style.stackInset
                y: parent.height - 48
                width: 146
                style: detRoot.style
                variant: "secondary"
                text: "Forget"
                enabled: detRoot.interactive && (detRoot.isKnown || detRoot.isConnected)
                onClicked: popup.forgetNetwork(detRoot.ssidName)
            }

            PondButton {
                x: 162
                y: parent.height - 48
                width: 146
                style: detRoot.style
                variant: "secondary"
                text: detRoot.isConnected ? "Disconnect" : "Connect"
                enabled: detRoot.interactive
                onClicked: {
                    if (detRoot.isConnected)
                        popup.disconnectActive()
                    else
                        popup.connectNetwork(detRoot.ssidName, "", false, detRoot.liveAutoConnect)
                }
            }
        }
    }

    // Page 4: Add Network Card + SecurityMenu Overlay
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
            implicitHeight: addSubmit.y + (canConnect ? 64 : 0)

            Behavior on implicitHeight {
                NumberAnimation { duration: addRoot.style.openDuration; easing.type: Easing.OutCubic }
            }

            Component.onCompleted: if (interactive) ssidInput.focusEditor()

            Item {
                id: cardContent
                anchors.fill: parent
                enabled: addRoot.interactive && !addRoot.dropdownOpen
                opacity: addRoot.dropdownOpen ? 0.2 : 1

                Behavior on opacity {
                    NumberAnimation { duration: addRoot.style.controlDuration; easing.type: Easing.OutCubic }
                }

                Text {
                    x: addRoot.style.panelPadding
                    y: addRoot.style.panelPadding
                    text: "Add network"
                    color: addRoot.style.text
                    font.family: addRoot.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: addRoot.style.fontSectionTitle
                }

                Item {
                    id: formArea
                    x: 0
                    y: 80
                    width: parent.width
                    height: addRoot.needsPassword ? 292 : 216

                    // 1. Network name (SSID)
                    Text {
                        x: addRoot.style.panelPadding
                        y: 0
                        text: "Network name (SSID)"
                        color: addRoot.style.text
                        font.family: addRoot.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: addRoot.style.fontBody
                    }

                    PondField {
                        id: ssidInput
                        x: addRoot.style.panelPadding
                        y: 21
                        style: addRoot.style
                        placeholderText: "Enter network name"
                        onAccepted: if (addRoot.needsPassword) addPwdInput.focusEditor()
                    }

                    // 2. Security SelectField
                    Text {
                        x: addRoot.style.panelPadding
                        y: 85
                        text: "Security"
                        color: addRoot.style.text
                        font.family: addRoot.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: addRoot.style.fontBody
                    }

                    Rectangle {
                        id: securitySelect
                        x: addRoot.style.panelPadding
                        y: 106
                        width: addRoot.style.fieldWidth
                        height: addRoot.style.fieldHeight
                        radius: addRoot.style.rowRadius
                        color: secHover.hovered ? addRoot.style.drawerHover : addRoot.style.selectFill

                        Behavior on color { ColorAnimation { duration: addRoot.style.controlDuration; easing.type: Easing.OutCubic } }

                        Text {
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 58
                            elide: Text.ElideRight
                            text: addRoot.selectedSecurity
                            color: addRoot.style.text
                            font.family: addRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: addRoot.style.fontBody
                        }

                        PondIcon {
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            style: addRoot.style
                            size: 16
                            source: Qt.resolvedUrl("../Shared/assets/wifi/chevron.svg")
                        }

                        HoverHandler { id: secHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            enabled: addRoot.interactive && !addRoot.dropdownOpen
                            onTapped: addRoot.dropdownOpen = true
                        }
                    }

                    // 3. Password (hidden for Open / OWE networks)
                    Text {
                        x: addRoot.style.panelPadding
                        y: 170
                        visible: addRoot.needsPassword
                        text: "Password"
                        color: addRoot.style.text
                        font.family: addRoot.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: addRoot.style.fontBody
                    }

                    PondField {
                        id: addPwdInput
                        x: addRoot.style.panelPadding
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
                        x: addRoot.style.panelPadding
                        y: addRoot.needsPassword ? 247 : 171
                        style: addRoot.style
                        checked: addRoot.hiddenNetwork
                        enabled: addRoot.interactive && !addRoot.dropdownOpen
                        onToggled: addRoot.hiddenNetwork = !addRoot.hiddenNetwork
                    }

                    Text {
                        x: 52
                        anchors.verticalCenter: hiddenCheck.verticalCenter
                        text: "Hidden network"
                        color: addRoot.style.text
                        font.family: addRoot.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: addRoot.style.fontBody

                        TapHandler {
                            enabled: addRoot.interactive && !addRoot.dropdownOpen
                            onTapped: addRoot.hiddenNetwork = !addRoot.hiddenNetwork
                        }
                    }
                }

                // Connect pill button
                PondButton {
                    id: addSubmit

                    function trigger() {
                        if (addRoot.canConnect) {
                            const pwd = addRoot.needsPassword ? addPwdInput.text : ""
                            popup.connectNetwork(ssidInput.text.trim(), pwd, addRoot.hiddenNetwork, true)
                        }
                    }

                    x: addRoot.style.panelPadding
                    y: formArea.y + formArea.height
                    width: addRoot.style.fieldWidth
                    style: addRoot.style
                    variant: "primary"
                    text: "Connect"
                    visible: opacity > 0.001
                    opacity: addRoot.canConnect ? 1 : 0
                    enabled: addRoot.interactive && addRoot.canConnect
                    onClicked: addSubmit.trigger()
                }
            }

            // Outside-click dismiss layer while security menu is open
            Item {
                anchors.fill: parent
                enabled: addRoot.interactive && addRoot.dropdownOpen
                TapHandler { onTapped: addRoot.dropdownOpen = false }
            }

            // Floating SecurityMenu
            Item {
                id: securityDropdown

                readonly property real anchorY: formArea.y + securitySelect.y
                readonly property real menuHeight: Math.min(272, addRoot.securityOptions.length * addRoot.style.compactRowHeight + 16)

                x: addRoot.style.panelPadding
                y: Math.max(16, Math.min(addRoot.implicitHeight - menuHeight - 16, anchorY - menuHeight / 2))
                z: 20
                width: addRoot.style.fieldWidth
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
                    NumberAnimation { duration: addRoot.style.controlDuration; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: addRoot.style.controlDuration; easing.type: Easing.OutCubic }
                }

                PondShadow {
                    anchors.fill: parent
                    cornerRadius: addRoot.style.panelRadius
                    shadows: addRoot.style.controlShadows
                }

                Rectangle {
                    anchors.fill: parent
                    radius: addRoot.style.panelRadius
                    color: addRoot.style.menuSurface
                    border.color: addRoot.style.menuBorder
                    border.width: 1
                    clip: true

                    ListView {
                        id: optionList

                        x: addRoot.style.stackInset
                        y: addRoot.style.stackInset
                        width: parent.width - addRoot.style.stackInset * 2
                        height: securityDropdown.height - addRoot.style.stackInset * 2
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

                        delegate: PondListRow {
                            id: secOpt
                            required property var modelData
                            required property int index

                            width: optionList.width
                            style: addRoot.style
                            rowHeight: addRoot.style.compactRowHeight
                            rowRadius: addRoot.style.stackRowRadius
                            hoverFill: addRoot.style.menuRowHover
                            selectedFill: addRoot.style.menuRowHover
                            selected: modelData.mode === addRoot.selectedMode
                                || (optionList.activeFocus && index === optionList.currentIndex)
                            onClicked: {
                                addRoot.selectedSecurity = secOpt.modelData.label
                                addRoot.selectedMode = secOpt.modelData.mode
                                addRoot.dropdownOpen = false
                            }

                            Text {
                                x: addRoot.style.spaceMd
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - addRoot.style.spaceMd * 2
                                elide: Text.ElideRight
                                text: secOpt.modelData.label
                                color: addRoot.style.text
                                font.family: addRoot.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: addRoot.style.fontBody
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

            Text {
                anchors.centerIn: parent
                width: parent.width - statRoot.style.panelPadding * 2
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: popup.statusMessage
                color: (popup.statusPhase === "connected" || popup.statusPhase === "failed") ? statRoot.style.accent : statRoot.style.text
                font.family: statRoot.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: statRoot.style.fontSectionTitle
            }
        }
    }
}

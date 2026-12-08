pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Yasb
import Yasb.Common
import Yasb.Themes
import "../PondShared"

// PondOS Bluetooth popup with CardStack matching bflycomputer/pond-interface shell/bluetooth/*
BackdropPopup {
    id: popup

    required property PondStyle style
    required property BluetoothMonitor bt
    property int openDuration: 220
    property int closeDuration: 180
    property real reveal: 0

    function openStack() {
        stack.openRoot()
        open()
    }

    function iconForKind(kind: string): string {
        const k = (kind || "").toLowerCase()
        if (k === "headphones" || k === "headset")
            return "../PondShared/assets/bluetooth/headphone.svg"
        if (k === "speaker")
            return "../PondShared/assets/bluetooth/speaker.svg"
        if (k === "keyboard")
            return "../PondShared/assets/bluetooth/keyboard.svg"
        if (k === "mouse")
            return "../PondShared/assets/bluetooth/mouse.svg"
        if (k === "phone")
            return "../PondShared/assets/bluetooth/phone.svg"
        return "../PondShared/assets/bluetooth/bluetooth.svg"
    }

    function typeLabelForKind(kind: string): string {
        const k = (kind || "").toLowerCase()
        if (k === "headphones") return "Headphones"
        if (k === "headset") return "Headset"
        if (k === "speaker") return "Speaker"
        if (k === "keyboard") return "Keyboard"
        if (k === "mouse") return "Mouse"
        if (k === "phone") return "Phone"
        if (k === "tablet") return "Tablet"
        if (k === "laptop") return "Laptop"
        if (k === "computer") return "Computer"
        if (k === "controller") return "Controller"
        if (k === "watch") return "Watch"
        if (k === "camera") return "Camera"
        return "Bluetooth device"
    }

    title: "Bluetooth"
    width: stack.width
    height: stack.height
    windowWidth: 440
    windowHeight: 520
    backdropItem: btBackdropMask
    enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: popup.openDuration; easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: popup.closeDuration; easing.type: Easing.InCubic }
    onVisibleChanged: {
        if (!visible) {
            reveal = 0
            stack.reset()
        }
    }

    component PondBatteryIndicator: Item {
        id: batRoot
        property real percentage: 0
        property bool charging: false
        property color color: "#FFFFFF"
        readonly property real level: Math.max(0, Math.min(100, percentage)) / 100
        implicitWidth: 16
        implicitHeight: 16

        Image {
            anchors.fill: parent
            source: Qt.resolvedUrl("../PondShared/assets/battery/outline.svg")
            sourceSize: Qt.size(32, 32)
            layer.enabled: !Qt.colorEqual(batRoot.color, "#FFFFFF")
            layer.effect: MultiEffect { colorization: 1; colorizationColor: batRoot.color }
        }
        Rectangle {
            x: batRoot.width * 6 / 16
            width: batRoot.width * 4 / 16
            height: batRoot.height * 9 / 16 * batRoot.level
            y: batRoot.height * 13 / 16 - height
            color: batRoot.color
        }
    }

    component ScrollShade: Rectangle {
        id: shadeRoot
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

    component PondDetailLine: Item {
        id: detLine
        required property PondStyle style
        property string label: ""
        property string value: "\u2014"
        implicitWidth: 276
        implicitHeight: 30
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

    // Shared device row matching PondOS bluetooth/Row.qml + bluetooth/DeviceRow.qml
    component BtDeviceRow: Item {
        id: rowItem

        required property string name
        required property string address
        required property string kind
        required property bool connected
        required property bool known
        required property bool canConnect
        required property int battery
        required property var profiles
        property PondStyle rowStyle: popup.style
        property bool rowInteractive: true
        property string pendingAddress: ""
        property int sbPad: 0

        signal clicked
        signal infoClicked

        readonly property bool isBusy: pendingAddress !== "" && pendingAddress === address
        readonly property bool showBattery: connected && battery >= 0
        readonly property bool hovered: (rowHover.hovered || infoArea.containsMouse) && rowInteractive
        readonly property real labelRight: (showBattery ? (hovered ? 171 : 203) : (hovered ? 232 : 264)) - sbPad

        property bool animSecond: false

        width: rowStyle.rowWidth
        height: rowStyle.rowHeight

        Timer {
            interval: 750
            running: rowItem.isBusy && rowItem.visible
            repeat: true
            onTriggered: rowItem.animSecond = !rowItem.animSecond
        }

        Rectangle {
            anchors.fill: parent
            radius: rowItem.rowStyle.rowRadius
            color: rowItem.hovered ? rowItem.rowStyle.drawerRowHover : "transparent"
        }

        MouseArea {
            anchors.fill: parent
            enabled: rowItem.rowInteractive
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    rowItem.infoClicked()
                else
                    rowItem.clicked()
            }
        }

        Image {
            x: 12
            y: 12
            width: 20
            height: 20
            source: Qt.resolvedUrl(popup.iconForKind(rowItem.kind))
            sourceSize: Qt.size(40, 40)
            fillMode: Image.PreserveAspectFit
            layer.enabled: !Qt.colorEqual(rowItem.rowStyle.text, "#FFFFFF")
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: rowItem.rowStyle.text
            }
        }

        Text {
            x: 40
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, rowItem.labelRight - x)
            elide: Text.ElideRight
            text: rowItem.name || rowItem.address || "Bluetooth device"
            color: rowItem.rowStyle.text
            font.family: rowItem.rowStyle.bodyFontFamily
            font.weight: Font.Medium
            font.pixelSize: 13
        }

        // Right-side vertical separator before status circle
        Rectangle {
            x: 264 - rowItem.sbPad
            y: 14
            width: 1
            height: 16
            visible: rowItem.showBattery || rowItem.hovered
            color: rowItem.rowStyle.outline
        }

        // Extra vertical separator between info button and battery when both visible
        Rectangle {
            x: 203 - rowItem.sbPad
            y: 14
            width: 1
            height: 16
            visible: rowItem.showBattery && rowItem.hovered
            color: rowItem.rowStyle.outline
        }

        PondBatteryIndicator {
            x: 211 - rowItem.sbPad
            y: 14
            visible: rowItem.showBattery
            percentage: rowItem.battery
            color: rowItem.rowStyle.text
        }

        Text {
            x: 229 - rowItem.sbPad
            anchors.verticalCenter: parent.verticalCenter
            width: 35
            visible: rowItem.showBattery
            text: `${Math.round(rowItem.battery)}%`
            color: rowItem.rowStyle.text
            font.family: rowItem.rowStyle.bodyFontFamily
            font.weight: Font.Medium
            font.pixelSize: 13
        }

        // Info (i) button revealed on row hover
        MouseArea {
            id: infoArea
            x: (rowItem.showBattery ? 171 : 232) - rowItem.sbPad
            y: 6
            width: 32
            height: 32
            visible: rowItem.hovered
            enabled: rowItem.rowInteractive
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: rowItem.infoClicked()

            Image {
                anchors.centerIn: parent
                width: 16
                height: 16
                source: Qt.resolvedUrl("../PondShared/assets/bluetooth/info.svg")
                sourceSize: Qt.size(32, 32)
                opacity: infoArea.containsMouse ? 1.0 : 0.6
                layer.enabled: !Qt.colorEqual(rowItem.rowStyle.text, "#FFFFFF")
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: rowItem.rowStyle.text
                }
            }
        }

        // Circular connection status ring / check
        Rectangle {
            x: 272 - rowItem.sbPad
            y: 14
            width: 16
            height: 16
            radius: 8
            visible: !rowItem.isBusy
            color: rowItem.connected ? rowItem.rowStyle.text : "transparent"
            border.width: rowItem.connected ? 0 : 1
            border.color: Qt.rgba(1, 1, 1, 0.3)

            Image {
                anchors.centerIn: parent
                width: 12
                height: 12
                visible: rowItem.connected
                source: Qt.resolvedUrl("../PondShared/assets/bluetooth/check.svg")
                sourceSize: Qt.size(24, 24)
            }
        }

        // Connecting animation
        Image {
            x: 272 - rowItem.sbPad
            y: 14
            width: 16
            height: 16
            visible: rowItem.isBusy
            source: Qt.resolvedUrl(rowItem.animSecond
                ? "../PondShared/assets/bluetooth/connecting-2.svg"
                : "../PondShared/assets/bluetooth/connecting-1.svg")
            sourceSize: Qt.size(32, 32)
        }

        HoverHandler {
            id: rowHover
            enabled: rowItem.rowInteractive
            cursorShape: Qt.PointingHandCursor
        }
    }

    Rectangle {
        id: btBackdropMask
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
            drawer: devicesPage,
            nearby: nearbyPage,
            details: detailsPage
        })
    }

    // Page 1: Paired Bluetooth Devices + Inline "Search nearby devices" Footer
    Component {
        id: devicesPage

        Item {
            id: btRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property int viewportHeight: 292
            readonly property string errMsg: popup.bt.error || ""

            implicitWidth: btRoot.style.panelWidth
            implicitHeight: viewportHeight + (errMsg !== "" ? 44 : 0)

            PondPanelSurface {
                anchors.fill: parent
                style: btRoot.style
                stacked: true

                Image {
                    x: 19.5
                    y: 23.5
                    width: 20
                    height: 20
                    source: Qt.resolvedUrl("../PondShared/assets/bluetooth/bluetooth.svg")
                    sourceSize: Qt.size(40, 40)
                    layer.enabled: !Qt.colorEqual(btRoot.style.text, "#FFFFFF")
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: btRoot.style.text
                    }
                }

                Text {
                    x: 43.5
                    y: 19.5
                    text: "Bluetooth"
                    color: btRoot.style.text
                    font.family: btRoot.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: 20
                }

                PondToggle {
                    x: 241.5
                    y: 19.5
                    style: btRoot.style
                    trackAlpha: btRoot.style.drawerToggleAlpha
                    checked: popup.bt.radioOn
                    enabled: btRoot.interactive
                    onToggled: checked => popup.bt.setRadio(checked)
                }

                ListView {
                    id: btList

                    x: 8
                    y: 64
                    width: btRoot.style.rowWidth
                    height: btRoot.viewportHeight - y - 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: 0
                    model: popup.bt.radioOn ? popup.bt.devices : null
                    footerPositioning: ListView.InlineFooter
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                    readonly property int sbPad: 0

                    delegate: BtDeviceRow {
                        id: devRow
                        rowStyle: btRoot.style
                        rowInteractive: btRoot.interactive
                        pendingAddress: popup.bt.pending
                        sbPad: btList.sbPad

                        onClicked: {
                            if (devRow.connected)
                                popup.bt.disconnectDevice(devRow.address)
                            else if (devRow.canConnect)
                                popup.bt.connectDevice(devRow.address)
                            else
                                btRoot.stackController.push("details", {
                                    address: devRow.address,
                                    name: devRow.name,
                                    kind: devRow.kind,
                                    connected: devRow.connected,
                                    known: devRow.known,
                                    canConnect: devRow.canConnect,
                                    battery: devRow.battery,
                                    profiles: devRow.profiles
                                })
                        }

                        onInfoClicked: {
                            btRoot.stackController.push("details", {
                                address: devRow.address,
                                name: devRow.name,
                                kind: devRow.kind,
                                connected: devRow.connected,
                                known: devRow.known,
                                canConnect: devRow.canConnect,
                                battery: devRow.battery,
                                profiles: devRow.profiles
                            })
                        }
                    }

                    footer: Item {
                        id: nearbyFooter
                        width: btRoot.style.rowWidth
                        height: btRoot.style.rowHeight
                        readonly property bool enabledAction: btRoot.interactive && popup.bt.radioOn
                        opacity: popup.bt.radioOn ? 1.0 : 0.35

                        Rectangle {
                            anchors.fill: parent
                            radius: btRoot.style.rowRadius
                            color: nearbyHover.hovered && nearbyFooter.enabledAction
                                ? btRoot.style.drawerRowHover : "transparent"
                        }

                        Image {
                            x: 12
                            y: 12
                            width: 20
                            height: 20
                            opacity: 0.5
                            source: Qt.resolvedUrl("../PondShared/assets/bluetooth/search.svg")
                            sourceSize: Qt.size(40, 40)
                            layer.enabled: !Qt.colorEqual(btRoot.style.text, "#FFFFFF")
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: btRoot.style.text
                            }
                        }

                        Text {
                            x: 44
                            anchors.verticalCenter: parent.verticalCenter
                            width: 246
                            elide: Text.ElideRight
                            text: "Search nearby devices"
                            color: btRoot.style.text
                            opacity: 0.5
                            font.family: btRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: 15
                        }

                        HoverHandler {
                            id: nearbyHover
                            enabled: nearbyFooter.enabledAction
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            enabled: nearbyFooter.enabledAction
                            onTapped: {
                                popup.bt.scan()
                                btRoot.stackController.push("nearby", null)
                            }
                        }
                    }
                }

                ScrollShade {
                    view: btList
                    x: 0
                    y: 60
                    z: 3
                    width: parent.width
                }

                // Empty / Off state positioned directly below footer
                Text {
                    x: 20
                    y: 116
                    width: 276
                    wrapMode: Text.Wrap
                    visible: !popup.bt.radioOn || popup.bt.devices.count === 0
                    text: !popup.bt.radioOn
                        ? "Bluetooth is off."
                        : "No paired devices. Search nearby to pair a device."
                    color: btRoot.style.text
                    opacity: 0.5
                    font.family: btRoot.style.bodyFontFamily
                    font.pixelSize: 13
                }

                Text {
                    x: 20
                    y: btRoot.viewportHeight
                    width: 276
                    height: 38
                    visible: btRoot.errMsg !== ""
                    text: btRoot.errMsg
                    wrapMode: Text.Wrap
                    color: btRoot.style.errorText
                    font.family: btRoot.style.bodyFontFamily
                    font.pixelSize: 12
                }
            }
        }
    }

    // Page 2: Nearby Devices Card (stacked over Bluetooth)
    Component {
        id: nearbyPage

        Item {
            id: nearbyRoot

            property var stackController: null
            property var selection: ({})
            property bool interactive: true
            property PondStyle style: popup.style
            property int loaderFrame: 0

            readonly property real headerDividerY: 63.5
            readonly property int viewportHeight: 316
            readonly property bool isScanning: popup.bt.busy
            readonly property int nearbyCount: popup.bt.nearby ? popup.bt.nearby.count : 0
            readonly property string errMsg: popup.bt.error || ""

            implicitWidth: nearbyRoot.style.panelWidth
            implicitHeight: viewportHeight + (errMsg !== "" ? 44 : 0)

            Timer {
                interval: 750
                repeat: true
                running: nearbyRoot.interactive && nearbyRoot.isScanning && nearbyRoot.visible
                onTriggered: nearbyRoot.loaderFrame = (nearbyRoot.loaderFrame + 1) % 2
            }

            PondPanelSurface {
                anchors.fill: parent
                style: nearbyRoot.style
                stacked: true

                Text {
                    x: 19.5
                    y: 19.5
                    text: "Nearby devices"
                    color: nearbyRoot.style.text
                    font.family: nearbyRoot.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: 20
                }

                // Authentic 28x28 searching hourglass badge (or rescan trigger when idle)
                Item {
                    x: 266.5
                    y: 19.5
                    width: 28
                    height: 28

                    Image {
                        anchors.fill: parent
                        visible: nearbyRoot.isScanning
                        source: Qt.resolvedUrl(nearbyRoot.loaderFrame === 0
                            ? "../PondShared/assets/bluetooth/searching-1.svg"
                            : "../PondShared/assets/bluetooth/searching-2.svg")
                        sourceSize: Qt.size(56, 56)
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        visible: !nearbyRoot.isScanning && popup.bt.radioOn
                        color: rescanHover.hovered ? nearbyRoot.style.drawerRowHover : "transparent"

                        Image {
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: Qt.resolvedUrl("../PondShared/assets/rotate.svg")
                            sourceSize: Qt.size(32, 32)
                            opacity: rescanHover.hovered ? 1.0 : 0.65
                            layer.enabled: !Qt.colorEqual(nearbyRoot.style.text, "#FFFFFF")
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: nearbyRoot.style.text
                            }
                        }
                    }

                    HoverHandler {
                        id: rescanHover
                        enabled: nearbyRoot.interactive && popup.bt.radioOn
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        enabled: nearbyRoot.interactive && popup.bt.radioOn
                        onTapped: popup.bt.scan()
                    }
                }

                ListView {
                    id: nearbyList

                    x: 8
                    y: 68
                    width: nearbyRoot.style.rowWidth
                    height: nearbyRoot.viewportHeight - y - 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: 0
                    visible: popup.bt.radioOn && nearbyRoot.nearbyCount > 0
                    model: popup.bt.radioOn ? popup.bt.nearby : null
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

                    readonly property int sbPad: 0

                    delegate: BtDeviceRow {
                        id: nearbyRow
                        rowStyle: nearbyRoot.style
                        rowInteractive: nearbyRoot.interactive
                        pendingAddress: popup.bt.pending
                        sbPad: nearbyList.sbPad

                        onClicked: {
                            if (nearbyRow.connected)
                                popup.bt.disconnectDevice(nearbyRow.address)
                            else if (nearbyRow.canConnect)
                                popup.bt.connectDevice(nearbyRow.address)
                            else {
                                Qt.openUrlExternally("ms-settings:bluetooth")
                                popup.close()
                            }
                        }

                        onInfoClicked: {
                            nearbyRoot.stackController.push("details", {
                                address: nearbyRow.address,
                                name: nearbyRow.name,
                                kind: nearbyRow.kind,
                                connected: nearbyRow.connected,
                                known: nearbyRow.known,
                                canConnect: nearbyRow.canConnect,
                                battery: nearbyRow.battery,
                                profiles: nearbyRow.profiles
                            })
                        }
                    }
                }

                ScrollShade {
                    view: nearbyList
                    x: 0
                    y: 64
                    z: 3
                    width: parent.width
                }

                Text {
                    x: 20
                    y: 84
                    width: 276
                    visible: !popup.bt.radioOn || nearbyRoot.nearbyCount === 0
                    wrapMode: Text.Wrap
                    text: !popup.bt.radioOn
                        ? "Bluetooth is off."
                        : nearbyRoot.isScanning
                            ? "Searching for devices...\nMake sure your device is in pairing mode."
                            : "No nearby devices found."
                    color: nearbyRoot.style.text
                    opacity: 0.5
                    font.family: nearbyRoot.style.bodyFontFamily
                    font.pixelSize: 13
                }

                Text {
                    x: 20
                    y: nearbyRoot.viewportHeight
                    width: 276
                    height: 38
                    visible: nearbyRoot.errMsg !== ""
                    text: nearbyRoot.errMsg
                    wrapMode: Text.Wrap
                    color: nearbyRoot.style.errorText
                    font.family: nearbyRoot.style.bodyFontFamily
                    font.pixelSize: 12
                }
            }
        }
    }

    // Page 3: Bluetooth Device Info Card (matching PondOS bluetooth/Details.qml + DeviceDetails.qml)
    Component {
        id: detailsPage

        Item {
            id: detRoot

            property var stackController: null
            property var selection: ({})
            property bool interactive: true
            property PondStyle style: popup.style

            readonly property string targetAddress: String(selection?.address || "")
            property var liveSnapshot: null

            function syncSnapshot(src: var) {
                liveSnapshot = {
                    address: src.address,
                    name: src.name,
                    kind: src.kind,
                    connected: !!src.connected,
                    known: !!src.known,
                    canConnect: !!src.canConnect,
                    battery: src.battery,
                    profiles: src.profiles
                }
            }

            onTargetAddressChanged: liveSnapshot = null

            component LiveTracker: Instantiator {
                delegate: QtObject {
                    id: trackerObj
                    required property string address
                    required property string name
                    required property string kind
                    required property bool connected
                    required property bool known
                    required property bool canConnect
                    required property int battery
                    required property var profiles
                    readonly property bool isMatch: detRoot.targetAddress !== "" && address === detRoot.targetAddress
                    onIsMatchChanged: if (isMatch) detRoot.syncSnapshot(trackerObj)
                    onConnectedChanged: if (isMatch) detRoot.syncSnapshot(trackerObj)
                    onBatteryChanged: if (isMatch) detRoot.syncSnapshot(trackerObj)
                    onKnownChanged: if (isMatch) detRoot.syncSnapshot(trackerObj)
                    onCanConnectChanged: if (isMatch) detRoot.syncSnapshot(trackerObj)
                    onNameChanged: if (isMatch) detRoot.syncSnapshot(trackerObj)
                    Component.onCompleted: if (isMatch) detRoot.syncSnapshot(trackerObj)
                }
            }

            LiveTracker { model: popup.bt.devices }
            LiveTracker { model: popup.bt.nearby }

            readonly property var activeDevice: liveSnapshot || selection
            readonly property bool hasDevice: !!activeDevice && !!(activeDevice.address || activeDevice.name)
            readonly property bool isBusy: targetAddress !== "" && popup.bt.pending === targetAddress
            readonly property bool isConnected: !!(activeDevice?.connected)
            readonly property bool isKnown: !!(activeDevice?.known)
            readonly property bool canConnect: !!(activeDevice?.canConnect)
            readonly property int batteryLevel: activeDevice && ("battery" in activeDevice) ? Number(activeDevice.battery) : -1
            readonly property string errMsg: popup.bt.error || ""

            readonly property var detailRows: {
                if (!hasDevice)
                    return [{ label: "Status", value: "This device is no longer available." }]
                const rows = [
                    { label: "Device type", value: popup.typeLabelForKind(activeDevice.kind || "") },
                    { label: "Bluetooth address", value: activeDevice.address || "\u2014" },
                    { label: "Connection", value: isBusy ? (isConnected ? "Disconnecting..." : "Connecting...") : (isConnected ? "Connected" : "Disconnected") },
                    { label: "Pairing", value: isKnown ? "Paired" : "Not paired" }
                ]
                if (batteryLevel >= 0 && isConnected)
                    rows.push({ label: "Battery", value: `${batteryLevel}%` })
                return rows
            }

            implicitWidth: detRoot.style.panelWidth
            implicitHeight: 120 + detailRows.length * 50 + (errMsg !== "" ? 40 : 0)

            PondPanelSurface {
                anchors.fill: parent
                style: detRoot.style
                stacked: true

                Text {
                    x: 19.5
                    y: 19.5
                    width: 276
                    elide: Text.ElideRight
                    text: detRoot.hasDevice ? String(detRoot.activeDevice.name || detRoot.activeDevice.address) : "Device unavailable"
                    color: detRoot.style.text
                    font.family: detRoot.style.titleFontFamily
                    font.weight: Font.Normal
                    font.pixelSize: 20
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

                Text {
                    x: 20
                    y: parent.height - 88
                    width: 276
                    height: 36
                    visible: detRoot.errMsg !== ""
                    text: detRoot.errMsg
                    wrapMode: Text.Wrap
                    color: detRoot.style.errorText
                    font.family: detRoot.style.bodyFontFamily
                    font.pixelSize: 12
                }

                PondActionButton {
                    x: 7.5
                    y: parent.height - 48.5
                    style: detRoot.style
                    text: "Forget"
                    interactive: detRoot.interactive && detRoot.hasDevice && detRoot.isKnown && !detRoot.isBusy
                    onClicked: {
                        Qt.openUrlExternally("ms-settings:bluetooth")
                        popup.close()
                    }
                }

                PondActionButton {
                    x: 161.5
                    y: parent.height - 48.5
                    style: detRoot.style
                    text: detRoot.isBusy ? "Working\u2026"
                        : detRoot.isConnected ? "Disconnect"
                        : (detRoot.isKnown && detRoot.canConnect) ? "Connect"
                        : detRoot.isKnown ? "Manage" : "Pair"
                    interactive: detRoot.interactive && detRoot.hasDevice && popup.bt.radioOn && !detRoot.isBusy
                    onClicked: {
                        if (detRoot.isConnected)
                            popup.bt.disconnectDevice(detRoot.targetAddress)
                        else if (detRoot.canConnect)
                            popup.bt.connectDevice(detRoot.targetAddress)
                        else {
                            Qt.openUrlExternally("ms-settings:bluetooth")
                            popup.close()
                        }
                    }
                }
            }
        }
    }
}

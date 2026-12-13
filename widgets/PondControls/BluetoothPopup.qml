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
    property int openDuration: style.openDuration
    property int closeDuration: style.closeDuration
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
        readonly property bool hovered: (rowHover.hovered || infoBtn.hovered) && rowInteractive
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
            radius: rowItem.rowStyle.stackRowRadius
            color: rowItem.hovered ? rowItem.rowStyle.drawerRowHover : "transparent"

            Behavior on color {
                ColorAnimation { duration: rowItem.rowStyle.controlDuration; easing.type: Easing.OutCubic }
            }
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

        PondIcon {
            x: 12
            y: 12
            style: rowItem.rowStyle
            size: 20
            source: Qt.resolvedUrl(popup.iconForKind(rowItem.kind))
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
            font.pixelSize: rowItem.rowStyle.fontBody
        }

        // Right-side vertical separator before status circle
        PondDivider {
            x: 264 - rowItem.sbPad
            y: 14
            style: rowItem.rowStyle
            orientation: Qt.Vertical
            height: 16
            visible: rowItem.showBattery || rowItem.hovered
        }

        // Extra vertical separator between info button and battery when both visible
        PondDivider {
            x: 203 - rowItem.sbPad
            y: 14
            style: rowItem.rowStyle
            orientation: Qt.Vertical
            height: 16
            visible: rowItem.showBattery && rowItem.hovered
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
            font.pixelSize: rowItem.rowStyle.fontBody
        }

        // Info (i) button revealed on row hover
        PondIconButton {
            id: infoBtn
            x: (rowItem.showBattery ? 171 : 232) - rowItem.sbPad
            y: 6
            style: rowItem.rowStyle
            variant: "ghost"
            size: 32
            iconSize: 16
            restIconOpacity: 0.6
            visible: rowItem.hovered
            enabled: rowItem.rowInteractive
            iconSource: Qt.resolvedUrl("../PondShared/assets/bluetooth/info.svg")
            onClicked: rowItem.infoClicked()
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
            border.color: Qt.alpha(rowItem.rowStyle.text, 0.3)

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
        scale: popup.style.popupClosedScale + popup.reveal * (1 - popup.style.popupClosedScale)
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

            PondIcon {
                x: btRoot.style.panelPadding
                y: 24
                style: btRoot.style
                size: 20
                source: Qt.resolvedUrl("../PondShared/assets/bluetooth/bluetooth.svg")
            }

            Text {
                x: 44
                y: btRoot.style.panelPadding
                text: "Bluetooth"
                color: btRoot.style.text
                font.family: btRoot.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: btRoot.style.fontSectionTitle
            }

            PondToggle {
                x: 242
                y: btRoot.style.panelPadding
                style: btRoot.style
                trackAlpha: btRoot.style.drawerToggleAlpha
                checked: popup.bt.radioOn
                enabled: btRoot.interactive
                onToggled: checked => popup.bt.setRadio(checked)
            }

            ListView {
                id: btList

                x: btRoot.style.stackInset
                y: 64
                width: btRoot.style.rowWidth
                height: btRoot.viewportHeight - y - btRoot.style.stackInset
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

                footer: PondListRow {
                    id: nearbyFooter
                    width: btRoot.style.rowWidth
                    style: btRoot.style
                    rowHeight: btRoot.style.rowHeight
                    rowRadius: btRoot.style.stackRowRadius
                    enabled: btRoot.interactive && popup.bt.radioOn
                    opacity: popup.bt.radioOn ? 1.0 : 0.35
                    onClicked: {
                        popup.bt.scan()
                        btRoot.stackController.push("nearby", null)
                    }

                    PondIcon {
                        x: 12
                        y: 12
                        style: btRoot.style
                        size: 20
                        opacity: 0.5
                        source: Qt.resolvedUrl("../PondShared/assets/bluetooth/search.svg")
                    }

                    Text {
                        x: 40
                        anchors.verticalCenter: parent.verticalCenter
                        width: 248
                        elide: Text.ElideRight
                        text: "Search nearby devices"
                        color: btRoot.style.text
                        opacity: 0.5
                        font.family: btRoot.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: btRoot.style.fontBody
                    }
                }
            }

            PondScrollShade {
                style: btRoot.style
                shown: btList.contentY > 0.5
                x: 0
                y: 60
                z: 3
                width: parent.width
            }

            // Empty / Off state positioned directly below footer
            Text {
                x: btRoot.style.panelPadding
                y: 116
                width: btRoot.style.fieldWidth
                wrapMode: Text.Wrap
                visible: !popup.bt.radioOn || popup.bt.devices.count === 0
                text: !popup.bt.radioOn
                    ? "Bluetooth is off."
                    : "No paired devices. Search nearby to pair a device."
                color: btRoot.style.text
                opacity: 0.5
                font.family: btRoot.style.bodyFontFamily
                font.pixelSize: btRoot.style.fontBody
            }

            Text {
                x: btRoot.style.panelPadding
                y: btRoot.viewportHeight
                width: btRoot.style.fieldWidth
                height: 38
                visible: btRoot.errMsg !== ""
                text: btRoot.errMsg
                wrapMode: Text.Wrap
                color: btRoot.style.errorText
                font.family: btRoot.style.bodyFontFamily
                font.pixelSize: btRoot.style.fontCaption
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

            Text {
                x: nearbyRoot.style.panelPadding
                y: nearbyRoot.style.panelPadding
                text: "Nearby devices"
                color: nearbyRoot.style.text
                font.family: nearbyRoot.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: nearbyRoot.style.fontSectionTitle
            }

            // Searching hourglass badge (or rescan icon button when idle)
            Item {
                x: 266
                y: nearbyRoot.style.panelPadding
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

                PondIconButton {
                    anchors.fill: parent
                    style: nearbyRoot.style
                    variant: "subtle"
                    size: 28
                    iconSize: 16
                    buttonRadius: nearbyRoot.style.radiusSm
                    restIconOpacity: 0.65
                    visible: !nearbyRoot.isScanning && popup.bt.radioOn
                    enabled: nearbyRoot.interactive && popup.bt.radioOn
                    iconSource: Qt.resolvedUrl("../PondShared/assets/rotate.svg")
                    onClicked: popup.bt.scan()
                }
            }

            ListView {
                id: nearbyList

                x: nearbyRoot.style.stackInset
                y: 68
                width: nearbyRoot.style.rowWidth
                height: nearbyRoot.viewportHeight - y - nearbyRoot.style.stackInset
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

            PondScrollShade {
                style: nearbyRoot.style
                shown: nearbyList.contentY > 0.5
                x: 0
                y: 64
                z: 3
                width: parent.width
            }

            Text {
                x: nearbyRoot.style.panelPadding
                y: 84
                width: nearbyRoot.style.fieldWidth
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
                font.pixelSize: nearbyRoot.style.fontBody
            }

            Text {
                x: nearbyRoot.style.panelPadding
                y: nearbyRoot.viewportHeight
                width: nearbyRoot.style.fieldWidth
                height: 38
                visible: nearbyRoot.errMsg !== ""
                text: nearbyRoot.errMsg
                wrapMode: Text.Wrap
                color: nearbyRoot.style.errorText
                font.family: nearbyRoot.style.bodyFontFamily
                font.pixelSize: nearbyRoot.style.fontCaption
            }
        }
    }

    // Page 3: Bluetooth Device Info Card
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

            Text {
                x: detRoot.style.panelPadding
                y: detRoot.style.panelPadding
                width: detRoot.style.fieldWidth
                elide: Text.ElideRight
                text: detRoot.hasDevice ? String(detRoot.activeDevice.name || detRoot.activeDevice.address) : "Device unavailable"
                color: detRoot.style.text
                font.family: detRoot.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: detRoot.style.fontSectionTitle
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

            Text {
                x: detRoot.style.panelPadding
                y: parent.height - 88
                width: detRoot.style.fieldWidth
                height: 36
                visible: detRoot.errMsg !== ""
                text: detRoot.errMsg
                wrapMode: Text.Wrap
                color: detRoot.style.errorText
                font.family: detRoot.style.bodyFontFamily
                font.pixelSize: detRoot.style.fontCaption
            }

            PondButton {
                x: detRoot.style.stackInset
                y: parent.height - 48
                width: 146
                style: detRoot.style
                variant: "secondary"
                text: "Forget"
                enabled: detRoot.interactive && detRoot.hasDevice && detRoot.isKnown && !detRoot.isBusy
                onClicked: {
                    Qt.openUrlExternally("ms-settings:bluetooth")
                    popup.close()
                }
            }

            PondButton {
                x: 162
                y: parent.height - 48
                width: 146
                style: detRoot.style
                variant: "secondary"
                text: detRoot.isBusy ? "Working\u2026"
                    : detRoot.isConnected ? "Disconnect"
                    : (detRoot.isKnown && detRoot.canConnect) ? "Connect"
                    : detRoot.isKnown ? "Manage" : "Pair"
                enabled: detRoot.interactive && detRoot.hasDevice && popup.bt.radioOn && !detRoot.isBusy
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

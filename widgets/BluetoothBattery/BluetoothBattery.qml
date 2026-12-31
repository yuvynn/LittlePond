pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Yasb
import Yasb.Bar
import Yasb.Themes
import "../Shared"

// PondOS Bluetooth Battery sidebar widget:
// - Automatically visible only when at least one connected Bluetooth device reports battery >= 0
// - Displays circular battery ring(s) with device-type icon and percentage
// - Adapts cleanly between expanded (156px) and collapsed (48px) sidebar modes
Item {
    id: pondBtBat

    component Settings: QtObject {
        required property Theme theme
        property int lowThreshold: 20
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondBtBat.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondBtBat.theme
        overrideName: ("activePondTheme" in pondBtBat.bar) ? pondBtBat.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    BluetoothMonitor {
        id: bt
        watching: bt.radioOn && bt.connected.length > 0
    }

    function iconForKind(kind: string): string {
        const k = (kind || "").toLowerCase()
        if (k === "headphones" || k === "headset")
            return "../Shared/assets/bluetooth/headphone.svg"
        if (k === "speaker")
            return "../Shared/assets/bluetooth/speaker.svg"
        if (k === "keyboard")
            return "../Shared/assets/bluetooth/keyboard.svg"
        if (k === "mouse")
            return "../Shared/assets/bluetooth/mouse.svg"
        if (k === "phone")
            return "../Shared/assets/bluetooth/phone.svg"
        return "../Shared/assets/bluetooth/bluetooth.svg"
    }

    function ringColorFor(pct: int): color {
        if (pct <= settings.lowThreshold)
            return style.dangerRed
        return style.sidebarForeground
    }

    // Track qualified Bluetooth devices (connected && battery >= 0) from the Qt model
    Item {
        id: devTracker
        visible: false

        property var qualifiedDevices: []
        readonly property int deviceCount: qualifiedDevices.length
        readonly property string headerTitle: deviceCount === 1
            ? (qualifiedDevices[0].name || "Bluetooth")
            : `Bluetooth (${deviceCount})`

        function rebuild() {
            const list = []
            for (let i = 0; i < trackerRep.count; i++) {
                const it = trackerRep.itemAt(i)
                if (it && it.qualifies) {
                    list.push({
                        address: it.address,
                        name: it.name || "Bluetooth device",
                        kind: it.kind || "generic",
                        battery: it.battery
                    })
                }
            }
            qualifiedDevices = list
        }

        Repeater {
            id: trackerRep
            model: bt.devices
            onCountChanged: Qt.callLater(devTracker.rebuild)

            delegate: Item {
                required property string address
                required property string name
                required property string kind
                required property bool connected
                required property int battery
                readonly property bool qualifies: bt.radioOn && connected && battery >= 0

                onQualifiesChanged: Qt.callLater(devTracker.rebuild)
                onBatteryChanged: Qt.callLater(devTracker.rebuild)
                onNameChanged: Qt.callLater(devTracker.rebuild)
                onKindChanged: Qt.callLater(devTracker.rebuild)
            }
        }
    }

    Connections {
        target: bt
        function onRadioOnChanged() { Qt.callLater(devTracker.rebuild) }
    }

    readonly property bool shown: bt.radioOn && devTracker.deviceCount > 0
    readonly property real expandedTargetHeight: shown ? (expandedCol.implicitHeight + style.cardPadding * 2) : 0
    readonly property real collapsedTargetHeight: shown ? Math.max(48, compactCol.implicitHeight + style.spaceSm * 2) : 0

    implicitWidth: cardWidth
    implicitHeight: shown ? Math.round(style.lerp(expandedTargetHeight, collapsedTargetHeight, heightProgress)) : 0
    width: implicitWidth
    height: implicitHeight
    visible: height > 0

    component BatteryRing: Item {
        id: ringRoot

        required property int percentage
        required property string iconSource
        required property color strokeColor
        property int ringSize: 42
        property real strokeWidth: 3.5
        property int iconSize: 18

        implicitWidth: ringSize
        implicitHeight: ringSize
        width: ringSize
        height: ringSize

        readonly property real clampedPct: Math.max(0, Math.min(100, percentage))
        readonly property real sweepDeg: (clampedPct / 100) * 360

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                strokeWidth: ringRoot.strokeWidth
                strokeColor: Qt.alpha(pondBtBat.style.sidebarForeground, 0.16)
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: ringRoot.ringSize / 2
                    centerY: ringRoot.ringSize / 2
                    radiusX: (ringRoot.ringSize - ringRoot.strokeWidth) / 2
                    radiusY: (ringRoot.ringSize - ringRoot.strokeWidth) / 2
                    startAngle: -90
                    sweepAngle: 360
                }
            }

            ShapePath {
                strokeWidth: ringRoot.strokeWidth
                strokeColor: ringRoot.strokeColor
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: ringRoot.ringSize / 2
                    centerY: ringRoot.ringSize / 2
                    radiusX: (ringRoot.ringSize - ringRoot.strokeWidth) / 2
                    radiusY: (ringRoot.ringSize - ringRoot.strokeWidth) / 2
                    startAngle: -90
                    sweepAngle: ringRoot.sweepDeg
                }
            }
        }

        PondIcon {
            anchors.centerIn: parent
            style: pondBtBat.style
            size: ringRoot.iconSize
            source: Qt.resolvedUrl(ringRoot.iconSource)
            tintColor: pondBtBat.style.sidebarForeground
            tinted: true
            forceTint: true
            opacity: 0.92
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondBtBat.cardWidth
        height: parent.height
        style: pondBtBat.style
        collapseWidthProgress: pondBtBat.widthProgress
        visible: pondBtBat.shown

        // Expanded layout (156px width)
        Column {
            id: expandedCol

            x: pondBtBat.style.cardPadding
            y: pondBtBat.style.cardPadding
            width: Math.max(0, card.width - pondBtBat.style.cardPadding * 2)
            spacing: pondBtBat.style.spaceSm
            opacity: 1.0 - pondBtBat.style.ramp(pondBtBat.collapseProgress, 0.24, 0.56)
            visible: opacity > 0.001

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: devTracker.headerTitle
                color: pondBtBat.style.sidebarForeground
                opacity: 0.78
                font.family: pondBtBat.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: pondBtBat.style.fontSmall
            }

            Flow {
                id: ringFlow

                width: parent.width
                spacing: devTracker.deviceCount === 2 ? 8 : 6

                readonly property int cols: devTracker.deviceCount <= 1 ? 1 : (devTracker.deviceCount === 2 ? 2 : 3)
                readonly property real cellWidth: cols === 1
                    ? width
                    : Math.floor((width - spacing * (cols - 1)) / cols)
                readonly property int ringDim: cols === 1 ? 44 : (cols === 2 ? 40 : 36)
                readonly property int iconDim: cols === 1 ? 18 : (cols === 2 ? 16 : 14)

                Repeater {
                    model: devTracker.qualifiedDevices

                    delegate: Item {
                        id: devTile

                        required property var modelData

                        width: ringFlow.cellWidth
                        height: tileCol.implicitHeight

                        Column {
                            id: tileCol
                            width: parent.width
                            spacing: 4

                            BatteryRing {
                                anchors.horizontalCenter: parent.horizontalCenter
                                percentage: devTile.modelData.battery
                                iconSource: pondBtBat.iconForKind(devTile.modelData.kind)
                                strokeColor: pondBtBat.ringColorFor(devTile.modelData.battery)
                                ringSize: ringFlow.ringDim
                                strokeWidth: ringFlow.cols >= 3 ? 3 : 3.5
                                iconSize: ringFlow.iconDim
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: `${Math.round(devTile.modelData.battery)}%`
                                color: devTile.modelData.battery <= pondBtBat.settings.lowThreshold
                                    ? pondBtBat.style.dangerRed
                                    : pondBtBat.style.sidebarForeground
                                opacity: 0.92
                                font.family: pondBtBat.style.bodyFontFamily
                                font.weight: Font.Medium
                                font.pixelSize: ringFlow.cols >= 3 ? pondBtBat.style.fontSmall : pondBtBat.style.fontCaption
                            }

                            Text {
                                width: parent.width
                                visible: devTracker.deviceCount > 1
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: devTile.modelData.name
                                color: pondBtBat.style.sidebarForeground
                                opacity: 0.58
                                font.family: pondBtBat.style.bodyFontFamily
                                font.pixelSize: pondBtBat.style.fontMicro
                            }
                        }

                        HoverHandler { id: tileHover }
                        ToolTip.visible: tileHover.hovered
                        ToolTip.delay: 350
                        ToolTip.text: `${devTile.modelData.name} \u00B7 ${Math.round(devTile.modelData.battery)}%`
                    }
                }
            }
        }

        // Compact layout (48px width)
        Column {
            id: compactCol

            x: 0
            y: pondBtBat.style.spaceSm
            width: card.width
            spacing: 6
            opacity: pondBtBat.style.ramp(pondBtBat.collapseProgress, 0.56, 0.88)
            visible: opacity > 0.001

            Repeater {
                model: devTracker.qualifiedDevices

                delegate: Item {
                    id: cTile

                    required property var modelData

                    width: compactCol.width
                    height: cCol.implicitHeight

                    Column {
                        id: cCol
                        width: parent.width
                        spacing: 2

                        BatteryRing {
                            anchors.horizontalCenter: parent.horizontalCenter
                            percentage: cTile.modelData.battery
                            iconSource: pondBtBat.iconForKind(cTile.modelData.kind)
                            strokeColor: pondBtBat.ringColorFor(cTile.modelData.battery)
                            ringSize: 26
                            strokeWidth: 2.5
                            iconSize: 12
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: `${Math.round(cTile.modelData.battery)}%`
                            color: cTile.modelData.battery <= pondBtBat.settings.lowThreshold
                                ? pondBtBat.style.dangerRed
                                : pondBtBat.style.sidebarForeground
                            opacity: 0.9
                            font.family: pondBtBat.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: pondBtBat.style.fontMicro
                        }
                    }

                    HoverHandler { id: cHover }
                    ToolTip.visible: cHover.hovered
                    ToolTip.delay: 350
                    ToolTip.text: `${cTile.modelData.name} \u00B7 ${Math.round(cTile.modelData.battery)}%`
                }
            }
        }
    }
}

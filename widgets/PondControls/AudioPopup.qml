pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Templates as T
import Yasb
import Yasb.Common
import Yasb.Themes
import "../PondShared"

// PondOS Audio popup with CardStack: Output/Input device switcher + stacked Master App Mixer.
BackdropPopup {
    id: popup

    required property PondStyle style
    required property AudioOutput audio
    required property AudioInput mic
    property int openDuration: style.openDuration
    property int closeDuration: style.closeDuration
    property real reveal: 0

    function openStack() {
        audio.refreshApps()
        stack.openRoot()
        open()
    }

    title: "Sound"
    width: stack.width
    height: stack.height
    windowWidth: 440
    windowHeight: 560
    backdropItem: audioBackdropMask
    enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: popup.openDuration; easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: popup.closeDuration; easing.type: Easing.InCubic }
    onVisibleChanged: {
        if (!visible) {
            reveal = 0
            stack.reset()
        } else {
            audio.refreshApps()
        }
    }

    Rectangle {
        id: audioBackdropMask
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
            mixer: mixerPage
        })
    }

    // Page 1: Output / Input Tabs + Volume Slider + Device List
    Component {
        id: devicesPage

        Item {
            id: devRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style
            property string selectedTab: "output"

            readonly property real headerDividerY: 97
            readonly property var devices: selectedTab === "output" ? popup.audio.devices : popup.mic.devices
            readonly property int deviceCount: devices.length
            readonly property int visibleDeviceRows: Math.max(1, Math.min(4, deviceCount))
            readonly property real selectedVolume: (selectedTab === "output" ? popup.audio.volume : popup.mic.volume) / 100
            readonly property bool selectedMuted: selectedTab === "output" ? popup.audio.muted : popup.mic.muted
            readonly property bool selectedAvailable: selectedTab === "output" ? popup.audio.available : popup.mic.available

            implicitWidth: devRoot.style.panelWidth
            implicitHeight: 114 + visibleDeviceRows * devRoot.style.audioRowHeight

            Behavior on implicitHeight {
                NumberAnimation {
                    duration: devRoot.style.pageDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.19, 1, 0.22, 1, 1, 1]
                }
            }

            // Output / Input Tabs
            Repeater {
                model: [
                    { tab: "output", label: "Output", x: 16, width: 75, labelX: 3.5, labelWidth: 65 },
                    { tab: "input", label: "Input", x: 91, width: 65, labelX: 5.5, labelWidth: 49 }
                ]
                delegate: MouseArea {
                    id: tabBtn
                    required property var modelData
                    x: modelData.x
                    y: 12
                    width: modelData.width
                    height: 40
                    enabled: devRoot.interactive
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: devRoot.selectedTab = modelData.tab

                    Text {
                        x: tabBtn.modelData.labelX
                        y: 4
                        width: tabBtn.modelData.labelWidth
                        height: 32
                        text: tabBtn.modelData.label
                        color: devRoot.style.text
                        opacity: devRoot.selectedTab === tabBtn.modelData.tab ? 1.0
                            : tabBtn.containsMouse ? 0.6 : 0.3
                        font.family: devRoot.style.titleFontFamily
                        font.weight: Font.Normal
                        font.pixelSize: devRoot.style.fontSectionTitle
                        verticalAlignment: Text.AlignVCenter
                        Behavior on opacity { NumberAnimation { duration: devRoot.style.controlDuration; easing.type: Easing.OutCubic } }
                    }
                }
            }

            // Mixer stack trigger button
            PondIconButton {
                x: 264
                y: 18
                style: devRoot.style
                variant: "ghost"
                iconWidth: 18
                iconHeight: 16.5
                iconRotation: -90
                iconSource: Qt.resolvedUrl("../PondShared/assets/audio/mixer.svg")
                enabled: devRoot.interactive
                onClicked: {
                    popup.audio.refreshApps()
                    devRoot.stackController.push("mixer", null)
                }
            }

            // Master Output or Input Volume Slider
            PondSlider {
                id: volSlider
                x: devRoot.style.panelPadding
                y: 55
                width: devRoot.style.fieldWidth
                height: 32
                style: devRoot.style
                trackColor: devRoot.style.drawerSliderTrack
                externalValue: devRoot.selectedVolume
                muted: devRoot.selectedMuted
                interactive: devRoot.interactive && devRoot.selectedAvailable
                onMoved: {
                    const pct = Math.round(volSlider.value * 100)
                    if (devRoot.selectedTab === "output")
                        popup.audio.setVolume(pct)
                    else
                        popup.mic.setVolume(pct)
                }
            }

            // Device List (300px wide, 40px rows, concentric stackRowRadius)
            ListView {
                id: deviceList
                x: devRoot.style.stackInset
                y: 98
                width: devRoot.style.rowWidth
                height: Math.max(0, parent.height - y)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                topMargin: devRoot.style.stackInset
                bottomMargin: devRoot.style.stackInset
                interactive: devRoot.deviceCount > 4
                model: devRoot.devices
                ScrollBar.vertical: ScrollBar {
                    policy: devRoot.deviceCount > 4 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                }

                readonly property int sbPad: (contentHeight > height) ? 10 : 0

                delegate: PondListRow {
                    id: devRow
                    required property var modelData
                    readonly property bool selectedRow: !!modelData.current

                    width: deviceList.width
                    style: devRoot.style
                    rowHeight: devRoot.style.compactRowHeight
                    rowRadius: devRoot.style.stackRowRadius
                    enabled: devRoot.interactive
                    onClicked: {
                        if (devRoot.selectedTab === "output")
                            popup.audio.setDevice(devRow.modelData.id)
                        else
                            popup.mic.setDevice(devRow.modelData.id)
                    }

                    Text {
                        x: devRoot.style.spaceMd
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(40, 244 - deviceList.sbPad)
                        elide: Text.ElideRight
                        text: devRow.modelData?.name ?? ""
                        color: devRoot.style.text
                        font.family: devRoot.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: devRoot.style.fontBody
                    }

                    // Circular selection indicator
                    Rectangle {
                        x: 272 - deviceList.sbPad
                        y: 12
                        width: 16
                        height: 16
                        radius: 8
                        color: devRow.selectedRow ? devRoot.style.text : "transparent"
                        border.width: devRow.selectedRow ? 0 : 1
                        border.color: devRoot.style.text
                        opacity: devRow.selectedRow ? 1 : 0.3

                        Image {
                            anchors.centerIn: parent
                            width: 12
                            height: 12
                            visible: devRow.selectedRow
                            source: Qt.resolvedUrl("../PondShared/assets/check.svg")
                            sourceSize: Qt.size(24, 24)
                        }
                    }
                }
            }

            PondScrollShade {
                x: 0
                y: 98
                z: 3
                width: parent.width
                style: devRoot.style
                shown: deviceList.contentY > 0.5
            }

            Text {
                x: devRoot.style.panelPadding
                y: 114
                width: devRoot.style.fieldWidth
                height: 24
                visible: devRoot.deviceCount === 0
                text: devRoot.selectedTab === "output" ? "No output devices" : "No input devices"
                color: devRoot.style.text
                opacity: 0.5
                font.family: devRoot.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: devRoot.style.fontBody
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    // Page 2: Stacked Master + 4-Channel App Mixer
    Component {
        id: mixerPage

        Item {
            id: mixRoot

            property var stackController: null
            property bool interactive: true
            property PondStyle style: popup.style
            property int page: 0

            readonly property real headerDividerY: 91.5
            readonly property var apps: popup.audio.apps
            readonly property int pageCount: Math.max(1, Math.ceil(apps.length / 4))
            onPageCountChanged: page = Math.min(page, pageCount - 1)

            implicitWidth: mixRoot.style.panelWidth
            implicitHeight: pageCount > 1 ? 417 : 372

            function columnX(column: int): real {
                return Math.round(37 + column * (mixRoot.style.panelWidth - 74) / 3)
            }

            Text {
                x: mixRoot.style.panelPadding
                y: 16
                text: "Master"
                color: mixRoot.style.text
                font.family: mixRoot.style.titleFontFamily
                font.weight: Font.Normal
                font.pixelSize: mixRoot.style.fontSectionTitle
            }

            PondSlider {
                id: masterSlider
                x: mixRoot.style.panelPadding
                y: 48
                width: mixRoot.style.fieldWidth
                height: 32
                style: mixRoot.style
                trackColor: mixRoot.style.drawerSliderTrack
                externalValue: popup.audio.volume / 100
                muted: popup.audio.muted
                interactive: mixRoot.interactive && popup.audio.available
                onMoved: popup.audio.setVolume(Math.round(masterSlider.value * 100))
            }

            // Midpoint horizontal reference lines across channels
            Repeater {
                model: 5
                delegate: Rectangle {
                    required property int index
                    x: index === 0 ? mixRoot.columnX(0) - 28 : mixRoot.columnX(index - 1) + 20
                    y: 226
                    width: (index === 4 ? x + 8 : mixRoot.columnX(index) - 20) - x
                    height: 1
                    color: mixRoot.style.outline
                    antialiasing: false
                }
            }

            // '+' and '-' markers
            Repeater {
                model: 4
                delegate: Text {
                    required property int index
                    x: (index % 2 ? mixRoot.columnX(3) + 24 : mixRoot.columnX(0) - 24) - width / 2
                    y: (index < 2 ? 141.5 : 310.5) - height / 2
                    text: index < 2 ? "+" : "-"
                    color: mixRoot.style.text
                    opacity: 0.4
                    font.family: mixRoot.style.bodyFontFamily
                    font.pixelSize: mixRoot.style.fontButton
                }
            }

            // 4 Vertical Mixer Channels
            Repeater {
                model: 4
                delegate: Item {
                    id: chan
                    required property int index
                    readonly property var app: mixRoot.apps[mixRoot.page * 4 + index] ?? null
                    readonly property bool hasApp: app !== null
                    readonly property bool appMuted: hasApp && !!app.muted
                    readonly property int appVol: hasApp ? Math.round(app.volume) : 50
                    readonly property real handleCenterY: vSlider.y + vSlider.topPadding + vSlider.visualPosition * vSlider.availableHeight

                    x: mixRoot.columnX(index) - width / 2
                    y: 112
                    width: 26
                    height: 236

                    // Top active / mute dot
                    Rectangle {
                        x: 7
                        width: 12
                        height: 12
                        radius: 6
                        color: chan.hasApp && !chan.appMuted ? mixRoot.style.chargeGreen : "transparent"
                        border.width: chan.hasApp && !chan.appMuted ? 0 : 1
                        border.color: Qt.alpha(mixRoot.style.text, 0.2)

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            enabled: mixRoot.interactive && chan.hasApp
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.audio.setAppMuted(chan.app.key, !chan.appMuted)
                        }
                    }

                    // Vertical fader track
                    Rectangle {
                        x: 7
                        y: 24
                        width: 12
                        height: 180
                        radius: mixRoot.style.radiusSm
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.alpha(mixRoot.style.text, 0.2)
                    }

                    // Center-relative fill bar (from 50% midpoint)
                    Rectangle {
                        x: 9
                        y: Math.min(114, chan.handleCenterY)
                        width: 8
                        height: Math.abs(chan.handleCenterY - 114)
                        visible: chan.hasApp && !chan.appMuted
                        color: Qt.alpha(mixRoot.style.sliderFill, 0.5)
                    }

                    T.Slider {
                        id: vSlider
                        y: 24
                        width: 26
                        height: 180
                        orientation: Qt.Vertical
                        from: 0
                        to: 100
                        topPadding: 13
                        bottomPadding: 13
                        visible: chan.hasApp
                        enabled: mixRoot.interactive && chan.hasApp
                        wheelEnabled: true
                        focusPolicy: Qt.NoFocus
                        handle: Item { width: 0; height: 0 }
                        Binding on value {
                            value: chan.hasApp ? chan.app.volume : 50
                            when: !vSlider.pressed
                            restoreMode: Binding.RestoreNone
                        }
                        onMoved: popup.audio.setAppVolume(chan.app.key, Math.round(vSlider.value))

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }

                    // Circular volume handle
                    Rectangle {
                        id: vHandle
                        y: chan.handleCenterY - 13
                        width: 26
                        height: 26
                        radius: 13
                        visible: chan.hasApp
                        color: vSlider.pressed ? mixRoot.style.accent
                            : chan.appMuted ? mixRoot.style.subtleHover : mixRoot.style.sliderFill
                        border.width: 1
                        border.color: mixRoot.style.border
                        antialiasing: true

                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 1
                            text: String(Math.round(vSlider.value))
                            color: chan.appMuted ? mixRoot.style.text : mixRoot.style.surface
                            font.family: mixRoot.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: mixRoot.style.fontBody
                        }
                    }

                    // Bottom app icon or empty slot ring
                    Image {
                        x: 3
                        y: 216
                        width: 20
                        height: 20
                        visible: chan.hasApp
                        source: chan.hasApp ? (chan.app.icon ?? "") : ""
                        sourceSize: Qt.size(40, 40)
                        opacity: chan.appMuted ? 0.45 : 1.0

                        ToolTip.visible: appIconArea.containsMouse && chan.hasApp
                        ToolTip.delay: 400
                        ToolTip.text: chan.hasApp ? `${chan.app.name} (${chan.appMuted ? "Muted" : chan.appVol + "%"})` : ""

                        MouseArea {
                            id: appIconArea
                            anchors.fill: parent
                            anchors.margins: -4
                            enabled: mixRoot.interactive && chan.hasApp
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.audio.setAppMuted(chan.app.key, !chan.appMuted)
                        }
                    }

                    Rectangle {
                        x: 3
                        y: 216
                        width: 20
                        height: 20
                        radius: 10
                        visible: !chan.hasApp
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.alpha(mixRoot.style.text, 0.2)
                    }
                }
            }

            // Pagination controls when >4 apps
            PondIconButton {
                x: mixRoot.columnX(0) - 12
                y: 368
                style: mixRoot.style
                variant: "ghost"
                size: mixRoot.style.iconButtonCompactSize
                iconSize: 16
                iconRotation: 90
                tinted: false
                visible: mixRoot.pageCount > 1
                iconSource: Qt.resolvedUrl("../PondShared/assets/appearance/chevron.svg")
                onClicked: mixRoot.page = (mixRoot.page + mixRoot.pageCount - 1) % mixRoot.pageCount
            }

            PondIconButton {
                x: mixRoot.columnX(3) - 12
                y: 368
                style: mixRoot.style
                variant: "ghost"
                size: mixRoot.style.iconButtonCompactSize
                iconSize: 16
                iconRotation: -90
                tinted: false
                visible: mixRoot.pageCount > 1
                iconSource: Qt.resolvedUrl("../PondShared/assets/appearance/chevron.svg")
                onClicked: mixRoot.page = (mixRoot.page + 1) % mixRoot.pageCount
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 376
                spacing: mixRoot.style.spaceSm
                visible: mixRoot.pageCount > 1

                Repeater {
                    model: mixRoot.pageCount
                    delegate: Rectangle {
                        required property int index
                        width: 8
                        height: 8
                        radius: 4
                        color: index === mixRoot.page ? mixRoot.style.sliderFill : "transparent"
                        border.width: index === mixRoot.page ? 0 : 1
                        border.color: Qt.alpha(mixRoot.style.sliderFill, 0.6)
                    }
                }
            }
        }
    }
}

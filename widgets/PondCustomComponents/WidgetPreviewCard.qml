import QtQuick
import QtQuick.Effects
import "../PondShared"

// Crisp lightweight preview cards for Pond Essentials & custom widgets inside Customize Sidebar & drag ghost
Item {
    id: root

    property PondStyle style: null
    property var telemetry: null
    property string widgetName: ""
    property var config: ({})

    readonly property color fg: style ? style.text : "#F8F9F9"
    readonly property color accent: style ? style.accent : "#CBA6F7"
    readonly property string bodyFont: style ? style.bodyFontFamily : "Onest"
    readonly property string monoFont: style ? style.monoFontFamily : "Consolas"
    readonly property var cfg: config || ({})

    // E1. PondClock (Essentials)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "PondClock"

        readonly property bool is24h: !!root.cfg.hour24
        readonly property bool showBat: root.cfg.showBatteryStrip !== false
        readonly property int pct: root.telemetry ? Math.max(0, Math.min(100, Math.round(root.telemetry.batteryPercent))) : 82

        Text {
            id: clkPrevTime
            x: 12
            y: 8
            text: parent.is24h ? "23:20" : "11:20"
            color: root.fg
            renderType: Text.QtRendering
            font.family: "Advent Pro"
            font.weight: Font.Normal
            font.pixelSize: 34
            font.letterSpacing: -1.1
        }

        Text {
            x: clkPrevTime.x + clkPrevTime.paintedWidth + 4
            y: 28
            visible: !parent.is24h
            text: "PM"
            color: root.fg
            opacity: 0.7
            renderType: Text.QtRendering
            font.family: root.bodyFont
            font.weight: Font.Medium
            font.pixelSize: 10
        }

        Rectangle {
            x: 104
            y: 9
            width: 40
            height: 40
            radius: 12
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(root.fg, 0.25)
            antialiasing: true

            Column {
                anchors.centerIn: parent
                spacing: 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Fri"
                    color: root.fg
                    renderType: Text.QtRendering
                    font.family: root.bodyFont
                    font.pixelSize: 12
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "14"
                    color: root.fg
                    renderType: Text.QtRendering
                    font.family: root.bodyFont
                    font.pixelSize: 12
                }
            }
        }

        Rectangle {
            x: 12
            y: 61
            width: 132
            height: 2
            radius: 1
            visible: parent.showBat
            color: root.fg
            opacity: 0.22
        }

        Rectangle {
            x: 12
            y: 61
            width: Math.max(8, 132 * (parent.pct / 100))
            height: 2
            radius: 1
            visible: parent.showBat
            color: root.fg
            opacity: 0.78
        }
    }

    // E2. PondMinimap (Essentials)
    Column {
        anchors.centerIn: parent
        width: parent.width - 16
        readonly property int rowCount: Math.max(2, Math.min(5, Number(root.cfg.minimumRows || 3)))
        readonly property bool showPinned: root.cfg.pinnedAppsEnabled !== false
        readonly property int rowH: (rowCount >= 5 && showPinned) ? 20 : (rowCount >= 4 ? 23 : 27)
        spacing: rowCount >= 5 ? 5 : 6
        visible: root.widgetName === "PondMinimap"

        Repeater {
            model: parent.rowCount

            delegate: Rectangle {
                required property int index
                width: parent.width
                height: parent.rowH
                radius: 7
                color: index === 0 ? Qt.rgba(1, 1, 1, 0.08) : "transparent"

                Row {
                    anchors.centerIn: parent
                    spacing: 14

                    Repeater {
                        model: 3
                        delegate: Item {
                            required property int index
                            readonly property int rowIdx: parent.parent.index
                            width: 22
                            height: 22

                            Rectangle {
                                anchors.centerIn: parent
                                visible: rowIdx === 0 && index < 2
                                width: Math.min(20, parent.parent.parent.height - 2)
                                height: width
                                radius: width / 2
                                color: Qt.rgba(1, 1, 1, 0.08)
                                border.width: 1
                                border.color: Qt.alpha(root.fg, 0.35)

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.max(7, Math.round(parent.width * 0.45))
                                    height: width
                                    radius: width / 2
                                    color: index === 0 ? root.accent : "#74C7EC"
                                }
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                visible: !(rowIdx === 0 && index < 2)
                                width: 4
                                height: 4
                                radius: 2
                                color: root.fg
                                opacity: 0.38
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: parent.showPinned
            width: parent.width - 12
            anchors.horizontalCenter: parent.horizontalCenter
            height: 1
            color: Qt.alpha(root.fg, 0.14)
        }

        Row {
            visible: parent.showPinned
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14

            Repeater {
                model: 3
                delegate: Item {
                    required property int index
                    width: 22
                    height: 22

                    Rectangle {
                        anchors.centerIn: parent
                        visible: index < 2
                        width: 18
                        height: 18
                        radius: 9
                        color: Qt.rgba(1, 1, 1, 0.06)

                        Rectangle {
                            anchors.centerIn: parent
                            width: 8
                            height: 8
                            radius: 4
                            color: index === 0 ? "#FAB387" : "#A6E3A1"
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: index === 2
                        text: "+"
                        color: root.fg
                        opacity: 0.45
                        font.pixelSize: 12
                    }
                }
            }
        }
    }

    // E3. PondMedia (Essentials)
    Row {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10
        visible: root.widgetName === "PondMedia"

        Item {
            width: 40
            height: 40
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                anchors.fill: parent
                radius: 8
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#2D5A7B" }
                    GradientStop { position: 1.0; color: "#152536" }
                }

                Image {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: Qt.resolvedUrl("../PondShared/assets/media/music-note.svg")
                    sourceSize: Qt.size(32, 32)
                    opacity: 0.85
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 6
                width: 13
                height: 13
                radius: 6.5
                color: "#1ED760"
                border.width: 1.5
                border.color: "#1A1B1D"
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 50
            spacing: 2

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "Kill Bill"
                color: root.fg
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.weight: Font.Medium
                font.pixelSize: 12
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "SOS \u00B7 SZA"
                color: root.fg
                opacity: 0.55
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.pixelSize: 10
            }
        }
    }

    // E4. PondNotifications (Essentials)
    Row {
        anchors.verticalCenter: parent.verticalCenter
        x: 16
        spacing: 8
        visible: root.widgetName === "PondNotifications"

        Image {
            id: bellPrevImg
            anchors.verticalCenter: parent.verticalCenter
            width: 15
            height: 15
            source: Qt.resolvedUrl("../PondShared/assets/bell.svg")
            sourceSize: Qt.size(30, 30)
            visible: false
        }

        MultiEffect {
            anchors.verticalCenter: parent.verticalCenter
            width: 15
            height: 15
            source: bellPrevImg
            colorization: 1.0
            colorizationColor: root.fg
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Notifications"
            color: root.fg
            opacity: 0.78
            renderType: Text.QtRendering
            font.family: root.bodyFont
            font.weight: Font.Medium
            font.pixelSize: 12
        }
    }

    // E5. PondControls (Essentials)
    Row {
        anchors.centerIn: parent
        spacing: 2
        visible: root.widgetName === "PondControls"

        Repeater {
            model: [
                { icon: "../PondShared/assets/wifi.svg", w: 36, tl: 12, tr: 4, bl: 12, br: 4 },
                { icon: "../PondShared/assets/sound.svg", w: 34, tl: 4, tr: 4, bl: 4, br: 4 },
                { icon: "../PondShared/assets/settings.svg", w: 34, tl: 4, tr: 4, bl: 4, br: 4 },
                { icon: "../PondShared/assets/navigation/collapse.svg", w: 36, tl: 4, tr: 12, bl: 4, br: 12, rot: 90 }
            ]

            delegate: Rectangle {
                required property var modelData
                width: modelData.w
                height: 38
                topLeftRadius: modelData.tl
                topRightRadius: modelData.tr
                bottomLeftRadius: modelData.bl
                bottomRightRadius: modelData.br
                color: Qt.rgba(1, 1, 1, 0.06)

                Image {
                    id: ctrlPrevIco
                    anchors.centerIn: parent
                    width: modelData.rot ? 10 : 13
                    height: modelData.rot ? 12 : 13
                    rotation: modelData.rot || 0
                    source: Qt.resolvedUrl(modelData.icon)
                    sourceSize: Qt.size(26, 26)
                    visible: false
                }

                MultiEffect {
                    anchors.fill: ctrlPrevIco
                    rotation: ctrlPrevIco.rotation
                    source: ctrlPrevIco
                    colorization: 1.0
                    colorizationColor: root.fg
                    opacity: 0.78
                }
            }
        }
    }

    // 1. PondWeather (156 x 76)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "PondWeather"

        Image {
            id: wthPrevImg
            x: 12
            y: 12
            width: 32
            height: 32
            source: Qt.resolvedUrl("../PondShared/assets/weather/cloudy-day.svg")
            sourceSize: Qt.size(64, 64)
            fillMode: Image.PreserveAspectFit
            visible: false
        }

        MultiEffect {
            anchors.fill: wthPrevImg
            source: wthPrevImg
            colorization: 1.0
            colorizationColor: root.fg
            opacity: 0.78
        }

        Text {
            x: 48
            y: 20
            text: "82%"
            color: root.fg
            opacity: 0.72
            renderType: Text.QtRendering
            font.family: root.bodyFont
            font.weight: Font.Medium
            font.pixelSize: 13
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 7
            text: "27\u00B0"
            color: root.fg
            renderType: Text.QtRendering
            font.family: "Advent Pro"
            font.weight: Font.Normal
            font.pixelSize: 31
            font.letterSpacing: -1.0
        }

        Text {
            x: 12
            y: 50
            width: parent.width - 24
            elide: Text.ElideRight
            text: "Local"
            color: root.fg
            opacity: 0.62
            renderType: Text.QtRendering
            font.family: root.bodyFont
            font.pixelSize: 12
        }
    }

    // 2. PondLyrics (active line only with word-by-word highlight + glow)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "PondLyrics"

        Row {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
                text: "I know you "
                color: root.fg
                opacity: 0.98
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.weight: Font.Medium
                font.pixelSize: 12
            }

            Text {
                text: "want it too"
                color: root.fg
                opacity: 0.34
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.weight: Font.Medium
                font.pixelSize: 12
            }
        }
    }

    // 3. PondDownloads (Updating row + active download row with app icon & radial progress)
    Column {
        anchors.centerIn: parent
        width: parent.width - 24
        spacing: 8
        visible: root.widgetName === "PondDownloads"

        Item {
            width: parent.width
            height: 22

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "Updating"
                color: root.fg
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            // PondOS 5-dot plus loader
            Item {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18

                Rectangle { x: 7; y: 1; width: 4; height: 4; radius: 2; color: root.accent }
                Rectangle { x: 13; y: 7; width: 4; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.35) }
                Rectangle { x: 7; y: 13; width: 4; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.35) }
                Rectangle { x: 1; y: 7; width: 4; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.35) }
                Rectangle { x: 7; y: 7; width: 4; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.35) }
            }
        }

        Item {
            width: parent.width
            height: 24

            Image {
                id: dlPrevIcon
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                source: Qt.resolvedUrl("../PondShared/assets/updates/available.svg")
                sourceSize: Qt.size(28, 28)
                visible: false
            }

            MultiEffect {
                anchors.fill: dlPrevIcon
                source: dlPrevIcon
                colorization: 1.0
                colorizationColor: root.fg
                opacity: 0.85
            }

            Text {
                anchors.left: dlPrevIcon.right
                anchors.leftMargin: 8
                anchors.right: dlRingPrev.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: "archive.zip"
                color: root.fg
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.weight: Font.Medium
                font.pixelSize: 13
            }

            Canvas {
                id: dlRingPrev
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 17
                height: 17
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    ctx.beginPath()
                    ctx.arc(8.5, 8.5, 6.2, 0, Math.PI * 2)
                    ctx.lineWidth = 2.3
                    ctx.strokeStyle = "rgba(255,255,255,0.22)"
                    ctx.stroke()
                    ctx.beginPath()
                    ctx.arc(8.5, 8.5, 6.2, -Math.PI / 2, -Math.PI / 2 + Math.PI * 1.35)
                    ctx.lineWidth = 2.3
                    ctx.lineCap = "round"
                    ctx.strokeStyle = "#FFFFFF"
                    ctx.stroke()
                }
                Component.onCompleted: requestPaint()
            }
        }
    }

    // 4. PondObs (156 x 48 idle status row)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "PondObs"

        Item {
            x: 4
            y: 4
            width: Math.max(0, parent.width - 8)
            height: 40

            Row {
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: root.fg
                    opacity: 0.35
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "OBS Studio"
                    color: root.fg
                    renderType: Text.QtRendering
                    font.family: root.bodyFont
                    font.pixelSize: 13
                    font.weight: Font.Medium
                }
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: "Ready"
                color: root.fg
                opacity: 0.55
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.pixelSize: 12
            }
        }
    }

    // 5. PondTodo (156 x 48 summary row + bottom progress bar)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "PondTodo"

        Image {
            id: todoPrevImg
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            source: Qt.resolvedUrl("../PondShared/assets/todo.svg")
            sourceSize: Qt.size(32, 32)
            visible: false
        }

        MultiEffect {
            anchors.fill: todoPrevImg
            source: todoPrevImg
            colorization: 1.0
            colorizationColor: root.accent
        }

        Text {
            x: 40
            anchors.verticalCenter: parent.verticalCenter
            text: "Todo"
            color: root.fg
            renderType: Text.QtRendering
            font.family: root.bodyFont
            font.pixelSize: 13
            font.weight: Font.Medium
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: "2/5"
            color: root.fg
            opacity: 0.75
            renderType: Text.QtRendering
            font.family: root.monoFont
            font.pixelSize: 12
            font.weight: Font.Medium
        }

        Rectangle {
            x: 14
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            width: parent.width - 28
            height: 2
            radius: 1
            color: Qt.alpha(root.fg, 0.14)

            Rectangle {
                width: Math.round(parent.width * 0.4)
                height: parent.height
                radius: 1
                color: root.accent
            }
        }
    }

    // 6. PondBluetoothBattery (header + 2 rings with inner icons + % + device name)
    Column {
        anchors.centerIn: parent
        width: parent.width - 24
        spacing: 8
        visible: root.widgetName === "PondBluetoothBattery"

        Text {
            text: "Bluetooth"
            color: root.fg
            opacity: 0.78
            renderType: Text.QtRendering
            font.family: root.bodyFont
            font.weight: Font.Medium
            font.pixelSize: 11
        }

        Row {
            width: parent.width
            spacing: 8

            Repeater {
                model: [
                    { pct: 100, col: "#FFFFFF", lbl: "100%", name: "Headphones", icon: "../PondShared/assets/bluetooth/headphone.svg" },
                    { pct: 80,  col: "#FFFFFF", lbl: "80%",  name: "Mouse",      icon: "../PondShared/assets/bluetooth/mouse.svg" }
                ]

                delegate: Column {
                    id: btRingCol
                    required property var modelData
                    width: Math.floor((parent.width - 8) / 2)
                    spacing: 4

                    Item {
                        width: 40
                        height: 40
                        anchors.horizontalCenter: parent.horizontalCenter

                        Canvas {
                            anchors.fill: parent
                            onPaint: {
                                const ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.beginPath()
                                ctx.arc(20, 20, 16, 0, Math.PI * 2)
                                ctx.lineWidth = 3.5
                                ctx.strokeStyle = "rgba(255,255,255,0.16)"
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.arc(20, 20, 16, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * (btRingCol.modelData.pct / 100))
                                ctx.lineWidth = 3.5
                                ctx.lineCap = "round"
                                ctx.strokeStyle = btRingCol.modelData.col
                                ctx.stroke()
                            }
                            Component.onCompleted: requestPaint()
                        }

                        Image {
                            id: btDevImg
                            anchors.centerIn: parent
                            width: 16
                            height: 16
                            source: Qt.resolvedUrl(btRingCol.modelData.icon)
                            sourceSize: Qt.size(32, 32)
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: btDevImg
                            source: btDevImg
                            colorization: 1.0
                            colorizationColor: root.fg
                            opacity: 0.9
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btRingCol.modelData.lbl
                        color: root.fg
                        opacity: 0.92
                        renderType: Text.QtRendering
                        font.family: root.bodyFont
                        font.weight: Font.Medium
                        font.pixelSize: 12
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: btRingCol.modelData.name
                        color: root.fg
                        opacity: 0.58
                        renderType: Text.QtRendering
                        font.family: root.bodyFont
                        font.pixelSize: 10
                    }
                }
            }
        }
    }

    // 7. PondQuickBar (156 x 48, 3 equal segmented buttons: Mic, DND, Pomodoro)
    Row {
        anchors.centerIn: parent
        spacing: 2
        visible: root.widgetName === "PondQuickBar"

        Repeater {
            model: [
                { icon: "../PondQuickBar/assets/mic.svg",      tl: 10, tr: 4,  bl: 10, br: 4  },
                { icon: "../PondQuickBar/assets/dnd.svg",      tl: 4,  tr: 4,  bl: 4,  br: 4  },
                { icon: "../PondQuickBar/assets/pomodoro.svg", tl: 4,  tr: 10, bl: 4,  br: 10 }
            ]

            delegate: Rectangle {
                required property var modelData
                width: 48
                height: 40
                topLeftRadius: modelData.tl
                topRightRadius: modelData.tr
                bottomLeftRadius: modelData.bl
                bottomRightRadius: modelData.br
                color: Qt.rgba(1, 1, 1, 0.06)

                Image {
                    id: qbPrevImg
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    source: Qt.resolvedUrl(modelData.icon)
                    sourceSize: Qt.size(28, 28)
                    visible: false
                }

                MultiEffect {
                    anchors.fill: qbPrevImg
                    source: qbPrevImg
                    colorization: 1.0
                    colorizationColor: root.fg
                    opacity: 0.78
                }
            }
        }
    }
}

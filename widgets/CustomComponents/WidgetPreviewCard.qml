import QtQuick
import QtQuick.Effects
import "../Shared"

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

    // E1. Clock (Essentials)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "Clock"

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

    // E2. Minimap (Essentials — exact 156px Minimap geometry without pinned apps)
    Item {
        id: minimapPrev
        anchors.fill: parent
        visible: root.widgetName === "Minimap"

        readonly property int rowCount: Math.max(2, Math.min(5, Number(root.cfg.minimumRows || 3)))
        readonly property int controlSize: 40
        readonly property int controlGap: 8
        readonly property int rowGap: 10
        readonly property int rowPitch: controlSize + rowGap
        readonly property int contentPad: 10
        readonly property real naturalH: contentPad * 2 + rowCount * controlSize + Math.max(0, rowCount - 1) * rowGap
        readonly property real fitScale: Math.min(1.0, root.height / Math.max(1, naturalH))

        Column {
            x: 0
            y: minimapPrev.contentPad * minimapPrev.fitScale
            width: parent.width
            spacing: minimapPrev.rowGap
            transformOrigin: Item.Top
            scale: minimapPrev.fitScale

            Repeater {
                model: minimapPrev.rowCount

                delegate: Item {
                    id: prevRow
                    required property int index
                    width: minimapPrev.width
                    height: minimapPrev.controlSize

                    // Active workspace highlight pill
                    Rectangle {
                        x: 5
                        y: -minimapPrev.rowGap / 2
                        width: Math.max(0, parent.width - 10)
                        height: minimapPrev.rowPitch
                        radius: 10
                        color: prevRow.index === 0
                            ? (root.style ? root.style.workspaceActive : Qt.rgba(1, 1, 1, 0.04))
                            : "transparent"
                    }

                    Row {
                        x: minimapPrev.contentPad
                        spacing: minimapPrev.controlGap

                        Repeater {
                            model: 3
                            delegate: Item {
                                required property int index
                                readonly property int rowIdx: prevRow.index
                                readonly property bool isOpenApp: rowIdx === 0 && index < 2
                                width: minimapPrev.controlSize
                                height: minimapPrev.controlSize

                                // Open application circle (matching Minimap.qml slotItem)
                                Rectangle {
                                    anchors.fill: parent
                                    visible: isOpenApp
                                    radius: width / 2
                                    antialiasing: true
                                    color: index === 0 ? Qt.alpha(root.accent, 0.16) : "transparent"
                                    border.width: index === 0 ? 1.5 : 1
                                    border.color: index === 0
                                        ? root.accent
                                        : (root.style ? root.style.workspaceOutline : Qt.alpha(root.fg, 0.12))

                                    Image {
                                        id: prevAppIco
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        source: Qt.resolvedUrl(index === 0
                                            ? "../Shared/assets/manual/discord.svg"
                                            : "../Shared/assets/quicklaunch/folder.svg")
                                        sourceSize: Qt.size(36, 36)
                                        fillMode: Image.PreserveAspectFit
                                        visible: false
                                    }

                                    MultiEffect {
                                        anchors.fill: prevAppIco
                                        source: prevAppIco
                                        colorization: 1.0
                                        colorizationColor: root.fg
                                        opacity: 0.92
                                    }
                                }

                                // Placeholder dot "•"
                                Rectangle {
                                    anchors.centerIn: parent
                                    visible: !isOpenApp
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: root.style ? root.style.workspacePlaceholder : Qt.alpha(root.fg, 0.30)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // E3. Media (Essentials — matches idle/no-cover Media.qml: semi-transparent box + music-note, Title / Artist)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "Media"

        Rectangle {
            id: mediaPrevArt
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 40
            radius: root.style ? root.style.radiusXs : 6
            color: root.style ? root.style.drawerFill : Qt.rgba(1, 1, 1, 0.08)

            Image {
                id: mediaPrevNote
                anchors.centerIn: parent
                width: 18
                height: 18
                source: Qt.resolvedUrl("../Shared/assets/media/music-note.svg")
                sourceSize: Qt.size(36, 36)
                visible: false
            }

            MultiEffect {
                anchors.fill: mediaPrevNote
                source: mediaPrevNote
                colorization: 1.0
                colorizationColor: root.fg
                opacity: 0.55
            }
        }

        Column {
            x: mediaPrevArt.x + mediaPrevArt.width + 8
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, parent.width - x - 12)
            spacing: 1

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "Title"
                color: root.fg
                renderType: Text.QtRendering
                font.family: "IBM Plex Sans"
                font.weight: Font.Medium
                font.pixelSize: 13
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "Artist"
                color: root.fg
                opacity: 0.5
                renderType: Text.QtRendering
                font.family: "IBM Plex Sans"
                font.weight: Font.Normal
                font.pixelSize: 11
            }
        }
    }

    // E4. Notifications (Essentials)
    Row {
        anchors.verticalCenter: parent.verticalCenter
        x: 16
        spacing: 8
        visible: root.widgetName === "Notifications"

        Image {
            id: bellPrevImg
            anchors.verticalCenter: parent.verticalCenter
            width: 15
            height: 15
            source: Qt.resolvedUrl("../Shared/assets/bell.svg")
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

    // E5. Controls (Essentials — exact rest state from Controls.qml without hover fill)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "Controls"

        Repeater {
            model: [
                { icon: "../Shared/assets/wifi/signal-3.svg",     x: 4,   w: 38, iw: 14, ih: 10.5 },
                { icon: "../Shared/assets/sound.svg",             x: 42,  w: 36, iw: 14, ih: 14   },
                { icon: "../Shared/assets/settings.svg",          x: 78,  w: 36, iw: 14, ih: 14   },
                { icon: "../Shared/assets/navigation/collapse.svg", x: 114, w: 38, iw: 11, ih: 13, rot: 90 }
            ]

            delegate: Item {
                required property var modelData
                x: modelData.x
                y: 4
                width: modelData.w
                height: 40

                Image {
                    id: ctrlPrevIco
                    anchors.centerIn: parent
                    width: modelData.iw
                    height: modelData.ih
                    rotation: modelData.rot || 0
                    source: Qt.resolvedUrl(modelData.icon)
                    sourceSize: Qt.size(28, 28)
                    fillMode: Image.PreserveAspectFit
                    visible: false
                }

                MultiEffect {
                    anchors.fill: ctrlPrevIco
                    rotation: ctrlPrevIco.rotation
                    source: ctrlPrevIco
                    colorization: 1.0
                    colorizationColor: root.fg
                    opacity: (root.style && root.style.translucent) ? 1.0 : 0.6
                }
            }
        }
    }

    // 1. Weather (156 x 76)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "Weather"

        Image {
            id: wthPrevImg
            x: 12
            y: 12
            width: 32
            height: 32
            source: Qt.resolvedUrl("../Shared/assets/weather/cloudy-day.svg")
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

    // 2. Lyrics (156x156 square with 16px IBM Plex Sans matching Lyrics.qml)
    Item {
        id: lyricPrev
        anchors.fill: parent
        visible: root.widgetName === "Lyrics"

        readonly property string lyricFont: {
            const fams = Qt.fontFamilies()
            for (let i = 0; i < fams.length; ++i) {
                if (fams[i] === "IBM Plex Sans")
                    return "IBM Plex Sans"
            }
            return root.bodyFont
        }
        readonly property string colorId: root.cfg.color ? String(root.cfg.color) : "white"
        readonly property color lyricFg: {
            switch (colorId) {
            case "dark":   return "#E7E7EC"
            case "gold":   return "#E7C46D"
            case "accent": return "#CBA6F7"
            case "mint":   return "#A6E3A1"
            case "coral":  return "#FAB387"
            default:       return root.fg
            }
        }

        Column {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 20
            spacing: 8

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "fog was swirling,"
                color: lyricPrev.lyricFg
                opacity: 0.22
                renderType: Text.QtRendering
                font.family: lyricPrev.lyricFont
                font.weight: Font.Medium
                font.pixelSize: 16
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "the leaves were"
                color: lyricPrev.lyricFg
                opacity: 0.44
                renderType: Text.QtRendering
                font.family: lyricPrev.lyricFont
                font.weight: Font.Medium
                font.pixelSize: 16
            }

            Row {
                spacing: 0
                Text {
                    text: "rustling "
                    color: lyricPrev.lyricFg
                    opacity: 0.98
                    renderType: Text.QtRendering
                    font.family: lyricPrev.lyricFont
                    font.weight: Font.Medium
                    font.pixelSize: 16
                }
                Text {
                    text: "in the"
                    color: lyricPrev.lyricFg
                    opacity: 0.34
                    renderType: Text.QtRendering
                    font.family: lyricPrev.lyricFont
                    font.weight: Font.Medium
                    font.pixelSize: 16
                }
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "ravine under"
                color: lyricPrev.lyricFg
                opacity: 0.48
                renderType: Text.QtRendering
                font.family: lyricPrev.lyricFont
                font.weight: Font.Medium
                font.pixelSize: 16
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: "the mountain"
                color: lyricPrev.lyricFg
                opacity: 0.22
                renderType: Text.QtRendering
                font.family: lyricPrev.lyricFont
                font.weight: Font.Medium
                font.pixelSize: 16
            }
        }
    }

    // 4. Obs (156 x 48 idle status row matching Obs.qml)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "Obs"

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
                    color: "#CBE25B"
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "OBS"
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
                font.pixelSize: 11
            }
        }
    }

    // 5. Todo (156 x 72 stylized header pill + 22-segment progress meter)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "Todo"

        Item {
            x: 13
            y: 12
            width: Math.max(0, parent.width - 26)
            height: 22

            Image {
                id: todoPrevImg
                x: 0
                anchors.verticalCenter: parent.verticalCenter
                width: 15
                height: 15
                source: Qt.resolvedUrl("../Shared/assets/todo.svg")
                sourceSize: Qt.size(30, 30)
                visible: false
            }

            MultiEffect {
                anchors.fill: todoPrevImg
                source: todoPrevImg
                colorization: 1.0
                colorizationColor: root.accent
            }

            Text {
                x: 23
                anchors.verticalCenter: parent.verticalCenter
                text: "Todo"
                color: root.fg
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.pixelSize: 13
                font.weight: Font.Medium
            }

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                width: todoPrevCount.implicitWidth + 12
                radius: 6
                color: Qt.alpha(root.fg, 0.09)
                border.width: 1
                border.color: Qt.alpha(root.fg, 0.08)

                Text {
                    id: todoPrevCount
                    anchors.centerIn: parent
                    text: "2/5"
                    color: root.fg
                    opacity: 0.90
                    renderType: Text.QtRendering
                    font.family: root.monoFont
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                }
            }
        }

        Row {
            id: todoPrevSegRow
            x: 13
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            width: Math.max(0, parent.width - 26)
            height: 18
            spacing: 2

            readonly property real segW: Math.max(2, (width - spacing * 21) / 22)

            Repeater {
                model: 22
                delegate: Rectangle {
                    required property int index
                    width: todoPrevSegRow.segW
                    height: todoPrevSegRow.height
                    topLeftRadius: index === 0 ? 5 : 1
                    bottomLeftRadius: index === 0 ? 5 : 1
                    topRightRadius: index === 21 ? 5 : 1
                    bottomRightRadius: index === 21 ? 5 : 1
                    color: index < 9 ? Qt.alpha(root.fg, 0.95) : Qt.alpha(root.fg, 0.18)
                    antialiasing: true
                }
            }
        }
    }

    // 6. BluetoothBattery (header + 2 rings with inner icons + % + device name)
    Column {
        anchors.centerIn: parent
        width: parent.width - 24
        spacing: 8
        visible: root.widgetName === "BluetoothBattery"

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
                    { pct: 100, col: "#FFFFFF", lbl: "100%", name: "Headphones", icon: "../Shared/assets/bluetooth/headphone.svg" },
                    { pct: 80,  col: "#FFFFFF", lbl: "80%",  name: "Mouse",      icon: "../Shared/assets/bluetooth/mouse.svg" }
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

    // 7. QuickBar (156 x 48, 3 equal segmented buttons: Mic, DND, Pomodoro)
    Row {
        anchors.centerIn: parent
        spacing: 2
        visible: root.widgetName === "QuickBar"

        Repeater {
            model: [
                { icon: "../QuickBar/assets/mic.svg",      tl: 10, tr: 4,  bl: 10, br: 4  },
                { icon: "../QuickBar/assets/dnd.svg",      tl: 4,  tr: 4,  bl: 4,  br: 4  },
                { icon: "../QuickBar/assets/pomodoro.svg", tl: 4,  tr: 10, bl: 4,  br: 10 }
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

    // 8. Screenshot Preview (156 x 104, thumbnail card + top lavender Copy'd pill + white X & Copy circles)
    Item {
        anchors.fill: parent
        visible: root.widgetName === "Screenshot"

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 10
            radius: 12
            color: Qt.rgba(0.14, 0.14, 0.17, 0.92)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.20)
            antialiasing: true

            // Subtle mock screenshot window lines inside
            Rectangle {
                x: 18
                y: 26
                width: parent.width - 36
                height: 46
                radius: 8
                color: Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.09)

                Rectangle { x: 10; y: 12; width: 46; height: 5; radius: 2.5; color: Qt.rgba(1, 1, 1, 0.28) }
                Rectangle { x: 10; y: 23; width: 78; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.16) }
                Rectangle { x: 10; y: 31; width: 62; height: 4; radius: 2; color: Qt.rgba(1, 1, 1, 0.12) }
            }

            // Top-left white Dismiss circle
            Rectangle {
                x: 7
                y: 7
                width: 22
                height: 22
                radius: 11
                color: "#FFFFFF"
                antialiasing: true

                Text {
                    anchors.centerIn: parent
                    text: "\u00D7"
                    color: "#141416"
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }
            }

            // Top-right white Copy circle
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 7
                y: 7
                width: 22
                height: 22
                radius: 11
                color: "#FFFFFF"
                antialiasing: true

                Image {
                    id: shotPrevCopy
                    anchors.centerIn: parent
                    width: 11
                    height: 11
                    source: Qt.resolvedUrl("../Shared/assets/quicklaunch/copy.svg")
                    sourceSize: Qt.size(22, 22)
                    visible: false
                }

                MultiEffect {
                    anchors.fill: shotPrevCopy
                    source: shotPrevCopy
                    colorization: 1.0
                    colorizationColor: "#141416"
                }
            }
        }

        // Top-center lavender Copy'd pill
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1
            width: shotPrevPillTxt.implicitWidth + 16
            height: 20
            radius: 10
            color: root.accent
            antialiasing: true

            Text {
                id: shotPrevPillTxt
                anchors.centerIn: parent
                text: "Copy'd"
                color: root.style ? root.style.accentText : "#221830"
                renderType: Text.QtRendering
                font.family: root.bodyFont
                font.weight: Font.Medium
                font.pixelSize: 10
            }
        }
    }
}

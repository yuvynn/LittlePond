pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import Yasb
import "../PondShared"

// PondOS Information Dialog matching bflycomputer/pond-interface shell/settings/information/*
Item {
    id: root

    required property PondStyle style
    property real availableHeight: 800
    property var cachedInfo: ({})
    property bool alreadyProbed: false
    signal infoUpdated(var data, bool probed)
    signal backRequested
    signal closeAllRequested

    implicitWidth: 580
    implicitHeight: Math.min(contentHeight + 82, availableHeight)
    readonly property real contentHeight: 556

    property string osText: String(cachedInfo?.os || "Windows 11")
    property string hostText: String(cachedInfo?.host || "Reading...")
    property string boardText: String(cachedInfo?.board || "Reading...")
    property string cpuText: String(cachedInfo?.cpu || "Reading...")
    property string gpuText: String(cachedInfo?.gpu || "Reading...")
    property string memoryText: String(cachedInfo?.memory || "Reading...")
    property string diskText: String(cachedInfo?.disk || "Reading...")

    function publishInfo(probed: bool) {
        infoUpdated({
            os: root.osText,
            host: root.hostText,
            board: root.boardText,
            cpu: root.cpuText,
            gpu: root.gpuText,
            memory: root.memoryText,
            disk: root.diskText
        }, probed)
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
                radius: shadowRoot.cornerRadius
                blur: modelData.blur
                spread: 0
                color: Qt.rgba(0, 0, 0, modelData.alpha)
                antialiasing: true
                cached: false
            }
        }
    }

    component InfoLabel: Text {
        id: lbl
        property real capY: 0
        y: capY - baselineOffset + metrics.capitalHeight
        textFormat: Text.PlainText
        font.family: root.style.bodyFontFamily
        font.pixelSize: 11
        font.letterSpacing: 0.11
        color: Qt.alpha(root.style.text, 0.5)
        FontMetrics { id: metrics; font: lbl.font }
    }

    component PlusGlyph: Shape {
        id: plusRoot
        property color ink: Qt.rgba(1, 1, 1, 0.5)
        implicitWidth: 8
        implicitHeight: 8
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillColor: plusRoot.ink
            PathSvg { path: "M4.44531 8L3.55642 8L3.55642 0L4.44531 0L4.44531 8Z M0 4.44444V3.55556L8 3.55556V4.44444L0 4.44444Z" }
        }

        Behavior on ink {
            ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
        }
    }

    // Use native YASB monitors for instant RAM & GPU name while Process fetches detailed CIM info once
    CpuMonitor {
        id: cpuMon
        updateInterval: 5000
    }
    MemoryMonitor {
        id: memMon
        updateInterval: 5000
        onDataChanged: {
            if (memMon.data?.virtual?.total > 0) {
                const gb = (memMon.data.virtual.total / (1024 * 1024 * 1024)).toFixed(1)
                const nextMem = `${gb} GB`
                if (root.memoryText !== nextMem) {
                    root.memoryText = nextMem
                    root.publishInfo(false)
                }
            }
        }
    }
    GpuMonitor {
        id: gpuMon
        updateInterval: 5000
        onDataChanged: {
            if (gpuMon.data?.name && root.gpuText === "Reading...")
                root.gpuText = gpuMon.data.name
        }
    }

    Process {
        id: sysProbe
        format: "json"
        command: [
            "powershell", "-NoProfile", "-Command",
            "$cachePath = '" + FileStore.resolve("pond-sysinfo.json").replace(/'/g, "''") + "'; $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem; $bb = Get-CimInstance Win32_BaseBoard; $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1; $gpu = Get-CimInstance Win32_VideoController | Select-Object -First 1; $disk = Get-CimInstance Win32_LogicalDisk -Filter \"DeviceID='C:'\"; $json = [PSCustomObject]@{ os = ($os.Caption -replace 'Microsoft ', '') + ' (' + $os.BuildNumber + ')'; host = $cs.Manufacturer + ' ' + $cs.Model; board = ($bb.Manufacturer + ' ' + $bb.Product).Trim(); cpu = $cpu.Name.Trim(); gpu = $gpu.Name.Trim(); memory = [string]([math]::Round($cs.TotalPhysicalMemory / 1GB, 1)) + ' GB'; disk = [string]([math]::Round($disk.Size / 1GB)) + ' GB (' + [string]([math]::Round($disk.FreeSpace / 1GB)) + ' GB free)' } | ConvertTo-Json -Compress; [IO.File]::WriteAllText($cachePath, $json, (New-Object Text.UTF8Encoding $false)); $json"
        ]
        onFinished: {
            if (sysProbe.data) {
                if (sysProbe.data.os) root.osText = String(sysProbe.data.os)
                if (sysProbe.data.host) root.hostText = String(sysProbe.data.host)
                if (sysProbe.data.board) root.boardText = String(sysProbe.data.board)
                if (sysProbe.data.cpu) root.cpuText = String(sysProbe.data.cpu)
                if (sysProbe.data.gpu) root.gpuText = String(sysProbe.data.gpu)
                if (sysProbe.data.memory && root.memoryText === "Reading...") root.memoryText = String(sysProbe.data.memory)
                if (sysProbe.data.disk) root.diskText = String(sysProbe.data.disk)
                root.publishInfo(true)
            }
        }
        onFailed: {
            if (root.hostText === "Reading...") root.hostText = "Windows PC"
            if (root.boardText === "Reading...") root.boardText = "System Board"
            if (root.cpuText === "Reading...") root.cpuText = `${cpuMon.data.cores.physical}C / ${cpuMon.data.cores.total}T`
            if (root.diskText === "Reading...") root.diskText = "Local Disk"
            root.publishInfo(true)
        }
    }

    Component.onCompleted: {
        if (!root.alreadyProbed)
            sysProbe.run()
    }

    readonly property var rows: [
        { key: "os", label: "OS", value: osText, y: 92, line: 130 },
        { key: "host", label: "Host", value: hostText, y: 144, line: 184 },
        { key: "board", label: "Board", value: boardText, y: 198, line: 236 },
        { key: "cpu", label: "CPU", value: cpuText, y: 250, line: 288 },
        { key: "gpu", label: "GPU", value: gpuText, y: 302, line: 340 },
        { key: "memory", label: "Memory", value: memoryText, y: 354, line: 392 },
        { key: "disk", label: "Disk", value: diskText, y: 406, line: 0 }
    ]

    PondShadow {
        anchors.fill: parent
        cornerRadius: 32
        shadows: root.style.frontShadows
    }

    PondPanelSurface {
        anchors.fill: parent
        style: root.style
        modalMode: true
        borderRadius: 32
    }

    // Prevent clicks inside modal from closing parent overlay
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    Text {
        x: 30
        y: 20
        text: "Information"
        color: root.style.text
        font.family: root.style.titleFontFamily
        font.pixelSize: 32
        font.letterSpacing: -0.64
    }

    Flickable {
        id: scrollBody

        x: 0
        y: 82
        width: parent.width
        height: Math.max(0, parent.height - 82)
        contentHeight: root.contentHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        // 7 numbered hardware spec rows (x: 30, width: 520, capY optical alignment)
        Repeater {
            model: root.rows

            delegate: Item {
                id: specRow

                required property var modelData
                required property int index

                x: 30
                y: modelData.y - 82
                width: 520
                height: 24

                Rectangle {
                    width: 24
                    height: 24
                    radius: 12
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.15)

                    InfoLabel {
                        x: 0
                        width: 24
                        capY: 8
                        text: String(specRow.index + 1)
                        color: "#80ffffff"
                        font.family: root.style.monoFontFamily
                        font.weight: Font.DemiBold
                        font.pixelSize: 11
                        font.letterSpacing: -0.22
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                InfoLabel {
                    x: 54
                    capY: 7
                    text: specRow.modelData.label
                    color: Qt.alpha(root.style.text, 0.6)
                    font.pixelSize: 15
                    font.weight: Font.Medium
                    font.letterSpacing: 0
                }

                InfoLabel {
                    x: 130
                    capY: 6
                    width: 390
                    elide: Text.ElideRight
                    text: specRow.modelData.value
                    color: root.style.text
                    font.family: root.style.titleFontFamily
                    font.pixelSize: 17
                    font.letterSpacing: 0
                    ToolTip.visible: valHover.hovered && truncated
                    ToolTip.text: text
                    HoverHandler { id: valHover }
                }

                Rectangle {
                    visible: specRow.modelData.line > 0
                    y: specRow.modelData.line - specRow.modelData.y - 1
                    width: 520
                    height: 1
                    color: root.style.outline
                }
            }
        }

        // Open YASB Config Folder card (matching PondOS Manual card slot: x: 30, width: 520)
        Rectangle {
            x: 30
            y: 376
            width: 520
            height: 64
            radius: 12
            color: manualHover.hovered ? root.style.drawerRowHover : Qt.alpha(root.style.drawerRowHover, 0)
            border.width: 1
            border.color: root.style.outline

            Behavior on color { ColorAnimation { duration: 100; easing.type: Easing.OutCubic } }

            Image {
                x: 20
                y: 20
                width: 24
                height: 24
                source: Qt.resolvedUrl("../PondShared/assets/manual/book.svg")
                sourceSize: Qt.size(48, 48)
            }

            InfoLabel {
                x: 54
                capY: 26
                text: "Open YASB Config Folder"
                color: root.style.text
                font.family: root.style.titleFontFamily
                font.pixelSize: 17
                font.letterSpacing: 0
            }

            InfoLabel {
                anchors.right: parent.right
                anchors.rightMargin: 20
                capY: 28
                text: "themes \u00b7 widgets \u00b7 config.yaml"
                color: Qt.alpha(root.style.text, 0.45)
                font.pixelSize: 12
                font.letterSpacing: 0
            }

            HoverHandler { id: manualHover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                onTapped: {
                    Qt.openUrlExternally("file:///" + FileStore.resolve(".").replace(/\\/g, "/"))
                    root.closeAllRequested()
                }
            }
        }

        // PondOS Information Footer with Pond logo, Version pill, 4-circle cluster, and animated '+' grid
        Item {
            id: footer

            y: 438
            width: 580
            height: 118

            property int hoveredContact: 0
            property var disappearDelays: []
            readonly property var hiddenCells: [[], [7, 8, 9, 10, 11, 17, 18, 19], [2, 3, 4, 15, 16, 17, 18], [8, 9, 10, 16, 17, 18, 19], [4, 5, 8, 9, 10, 11, 12]]
            readonly property var contacts: [
                { key: 1, label: "X / Twitter", x: 158.8359375, y: 35, size: 25, plus: 7, url: "https://x.com/bflycomputer" },
                { key: 2, label: "Instagram", x: 185, y: 46, size: 17, plus: 5, url: "https://www.instagram.com/bflycomputer/" },
                { key: 3, label: "Website", x: 204, y: 36, size: 28, plus: 6, url: "https://butterfly.so" },
                { key: 4, label: "Email", x: 193, y: 65, size: 24, plus: 6, url: "mailto:hello@butterfly.so" }
            ]
            readonly property var labels: [
                { key: 1, x: 248, y: 57, value: "@", accent: true },
                { key: 1, x: 270, y: 57, value: "bflycomputer", accent: true },
                { key: 1, x: 306, y: 77, value: "X / Twitter", accent: false },
                { key: 2, x: 286, y: 37, value: "Instagram", accent: false },
                { key: 2, x: 264, y: 77, value: "@bflycomputer", accent: true },
                { key: 3, x: 270, y: 57, value: "Website", accent: false },
                { key: 3, x: 293, y: 77, value: "butterfly.so", accent: true },
                { key: 4, x: 331, y: 37, value: "Email", accent: false },
                { key: 4, x: 267, y: 57, value: "hello@butterfly.so", accent: true }
            ]

            onHoveredContactChanged: {
                const order = Array.from({ length: 21 }, (_, i) => i)
                for (let i = order.length - 1; i > 0; --i) {
                    const j = Math.floor(Math.random() * (i + 1))
                    const tmp = order[i]
                    order[i] = order[j]
                    order[j] = tmp
                }
                const delays = []
                order.forEach((cell, rank) => delays[cell] = rank * 3)
                disappearDelays = delays
            }

            Image {
                x: 30
                y: 31
                width: 60
                height: 60
                source: Qt.resolvedUrl("../PondShared/assets/information/pond.svg")
                sourceSize: Qt.size(120, 120)
            }

            Rectangle {
                x: 98
                y: 31
                width: 44
                height: 18
                radius: 9
                color: "transparent"
                border.width: 1
                border.color: Qt.alpha(root.style.text, 0.5)

                InfoLabel {
                    anchors.horizontalCenter: parent.horizontalCenter
                    capY: 5
                    text: "V3.0"
                }
            }

            InfoLabel {
                x: 98
                capY: 62
                text: "Pond\nYASB"
                color: root.style.text
                font.family: root.style.titleFontFamily
                font.pixelSize: 17
                font.letterSpacing: 0
                lineHeightMode: Text.FixedHeight
                lineHeight: 17
            }

            // YASB 3.0 badge aligned to 30px right margin (x: 399..550)
            Column {
                x: 399
                y: 38
                width: 151
                spacing: 3

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: "YASB 3.0"
                    color: Qt.alpha(root.style.text, 0.5)
                    font.family: root.style.monoFontFamily
                    font.weight: Font.Bold
                    font.pixelSize: 20
                    font.letterSpacing: 0.6
                }
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignRight
                    text: `Theme: ${root.style.pondName}`
                    color: root.style.accent
                    opacity: 0.85
                    font.family: root.style.bodyFontFamily
                    font.weight: Font.Medium
                    font.pixelSize: 12
                }
            }

            Image {
                x: 155
                y: 31
                width: 80.8359375
                height: 61
                source: Qt.resolvedUrl("../PondShared/assets/information/icons.svg")
                sourceSize: Qt.size(162, 122)
            }

            Repeater {
                model: footer.contacts
                delegate: Item {
                    id: contactDot
                    required property var modelData
                    x: modelData.x
                    y: modelData.y
                    width: modelData.size
                    height: width

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: root.style.accent
                        opacity: footer.hoveredContact === contactDot.modelData.key ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                        PlusGlyph {
                            anchors.centerIn: parent
                            scale: contactDot.modelData.plus / 8
                            ink: "#1d1d1d"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        containmentMask: QtObject {
                            function contains(point: point): bool {
                                const r = contactDot.width / 2
                                return Math.pow(point.x - r, 2) + Math.pow(point.y - r, 2) <= r * r
                            }
                        }
                        onEntered: footer.hoveredContact = contactDot.modelData.key
                        onExited: if (footer.hoveredContact === contactDot.modelData.key) footer.hoveredContact = 0
                        onClicked: {
                            Qt.openUrlExternally(contactDot.modelData.url)
                            root.closeAllRequested()
                        }
                    }
                }
            }

            // 7x3 '+' dot matrix
            Repeater {
                model: 21
                delegate: Item {
                    id: plusCell
                    required property int index
                    x: 244 + (index % 7) * 20
                    y: 31 + Math.floor(index / 7) * 20
                    width: 20
                    height: 20

                    readonly property bool concealed: footer.hiddenCells[footer.hoveredContact].indexOf(index) >= 0
                    opacity: concealed ? 0 : 1

                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation { duration: footer.disappearDelays[plusCell.index] || 0 }
                            NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
                        }
                    }

                    PlusGlyph {
                        anchors.centerIn: parent
                        ink: footer.hoveredContact ? root.style.accent : Qt.rgba(1, 1, 1, 0.5)
                    }
                }
            }

            Repeater {
                model: footer.labels
                delegate: InfoLabel {
                    required property var modelData
                    x: modelData.x
                    capY: modelData.y
                    text: modelData.value
                    color: modelData.accent ? root.style.accent : Qt.rgba(1, 1, 1, 0.5)
                    opacity: footer.hoveredContact === modelData.key ? 1 : 0
                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation { duration: 50 }
                            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }
    }

    PondCloseButton {
        style: root.style
        x: parent.width - 20
        y: -13
        z: 5
        accessibleLabel: "Back to settings"
        onClicked: root.backRequested()
    }
}

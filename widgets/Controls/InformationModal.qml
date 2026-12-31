pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Shapes
import Yasb
import "../Shared"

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

    implicitWidth: style.modalWidth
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

    component InfoLabel: Text {
        id: lbl
        property real capY: 0
        y: capY - baselineOffset + metrics.capitalHeight
        textFormat: Text.PlainText
        font.family: root.style.bodyFontFamily
        font.pixelSize: root.style.fontSmall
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

    function formatDiskSize(bytes: real): string {
        const gb = bytes / (1024 * 1024 * 1024)
        if (gb >= 1024)
            return `${(gb / 1024).toFixed(2)} TB`
        if (gb >= 100)
            return `${Math.round(gb)} GB`
        return `${gb.toFixed(1)} GB`
    }

    // Use native YASB monitors for periodic (5s / 10s) RAM & combined Disk usage
    CpuMonitor {
        id: cpuMon
        updateInterval: 5000
    }
    MemoryMonitor {
        id: memMon
        updateInterval: 5000
        onDataChanged: {
            const v = memMon.data?.virtual
            if (v && v.total > 0) {
                const usedGb = (Number(v.used || 0) / (1024 * 1024 * 1024)).toFixed(1)
                const totalGb = (Number(v.total) / (1024 * 1024 * 1024)).toFixed(1)
                const nextMem = `${usedGb} GB / ${totalGb} GB`
                if (root.memoryText !== nextMem) {
                    root.memoryText = nextMem
                    root.publishInfo(false)
                }
            }
        }
    }
    DiskMonitor {
        id: diskMon
        updateInterval: 10000
        onDrivesChanged: {
            const list = diskMon.drives
            if (!list || list.length === 0)
                return
            let usedSum = 0
            let totalSum = 0
            for (let i = 0; i < list.length; i++) {
                const d = list[i]
                if (!d || !(d.total > 0))
                    continue
                if (d.type === "USB" || d.type === "SD")
                    continue
                const t = Number(d.total || 0)
                const u = (d.used !== undefined) ? Number(d.used) : Math.max(0, t - Number(d.free || 0))
                totalSum += t
                usedSum += u
            }
            if (totalSum > 0) {
                const nextDisk = `${root.formatDiskSize(usedSum)} / ${root.formatDiskSize(totalSum)}`
                if (root.diskText !== nextDisk) {
                    root.diskText = nextDisk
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

    readonly property PondData pondData: PondData {}

    Process {
        id: sysProbe
        format: "json"
        command: [
            "powershell", "-NoProfile", "-Command",
            "$cachePath = '" + root.pondData.file("pond-sysinfo.json").replace(/'/g, "''") + "'; $os = Get-CimInstance Win32_OperatingSystem; $cs = Get-CimInstance Win32_ComputerSystem; $bb = Get-CimInstance Win32_BaseBoard; $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1; $gpu = Get-CimInstance Win32_VideoController | Select-Object -First 1; $disks = Get-CimInstance Win32_LogicalDisk -Filter \"DriveType=3\"; $dTot = ($disks | Measure-Object Size -Sum).Sum; $dFree = ($disks | Measure-Object FreeSpace -Sum).Sum; $dUsed = [math]::Max(0, $dTot - $dFree); function fmtD($b){ $gb = $b / 1GB; if ($gb -ge 1024) { return ('{0:N2} TB' -f ($gb / 1024)) } elseif ($gb -ge 100) { return ([string][math]::Round($gb) + ' GB') } else { return ('{0:N1} GB' -f $gb) } }; $mTot = $cs.TotalPhysicalMemory; $mUsed = [math]::Max(0, $mTot - ($os.FreePhysicalMemory * 1KB)); $json = [PSCustomObject]@{ os = ($os.Caption -replace 'Microsoft ', '') + ' (' + $os.BuildNumber + ')'; host = $cs.Manufacturer + ' ' + $cs.Model; board = ($bb.Manufacturer + ' ' + $bb.Product).Trim(); cpu = $cpu.Name.Trim(); gpu = $gpu.Name.Trim(); memory = ('{0:N1} GB / {1:N1} GB' -f ($mUsed / 1GB), ($mTot / 1GB)); disk = (fmtD $dUsed) + ' / ' + (fmtD $dTot) } | ConvertTo-Json -Compress; [IO.File]::WriteAllText($cachePath, $json, (New-Object Text.UTF8Encoding $false)); $json"
        ]
        onFinished: {
            if (sysProbe.data) {
                if (sysProbe.data.os) root.osText = String(sysProbe.data.os)
                if (sysProbe.data.host) root.hostText = String(sysProbe.data.host)
                if (sysProbe.data.board) root.boardText = String(sysProbe.data.board)
                if (sysProbe.data.cpu) root.cpuText = String(sysProbe.data.cpu)
                if (sysProbe.data.gpu) root.gpuText = String(sysProbe.data.gpu)
                if (sysProbe.data.memory && root.memoryText.indexOf("/") < 0) root.memoryText = String(sysProbe.data.memory)
                if (sysProbe.data.disk && root.diskText.indexOf("/") < 0) root.diskText = String(sysProbe.data.disk)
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
        if (!root.alreadyProbed || root.diskText.indexOf("/") < 0 || root.memoryText.indexOf("/") < 0)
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
        cornerRadius: root.style.modalRadius
        shadows: root.style.frontShadows
    }

    PondPanelSurface {
        anchors.fill: parent
        style: root.style
        modalMode: true
        borderRadius: root.style.modalRadius
    }

    // Prevent clicks inside modal from closing parent overlay
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    PondModalHeader {
        style: root.style
        title: "Information"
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
                    border.color: root.style.subtleBorder

                    InfoLabel {
                        x: 0
                        width: 24
                        capY: 8
                        text: String(specRow.index + 1)
                        color: Qt.alpha(root.style.text, 0.5)
                        font.family: root.style.monoFontFamily
                        font.weight: Font.DemiBold
                        font.pixelSize: root.style.fontSmall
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

                PondDivider {
                    visible: specRow.modelData.line > 0
                    y: specRow.modelData.line - specRow.modelData.y - 1
                    width: 520
                    style: root.style
                }
            }
        }

        // Open YASB Config Folder card (matching PondOS Manual card slot: x: 30, width: 520)
        PondListRow {
            x: root.style.modalContentPadding
            y: 376
            width: 520
            style: root.style
            rowHeight: 64
            rowRadius: root.style.rowRadius
            bordered: true
            restFill: Qt.alpha(root.style.drawerRowHover, 0)
            hoverFill: root.style.drawerRowHover
            onClicked: {
                Qt.openUrlExternally("file:///" + FileStore.resolve(".").replace(/\\/g, "/"))
                root.closeAllRequested()
            }

            Image {
                x: 20
                y: 20
                width: 24
                height: 24
                source: Qt.resolvedUrl("../Shared/assets/manual/book.svg")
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
                font.pixelSize: root.style.fontCaption
                font.letterSpacing: 0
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
                source: Qt.resolvedUrl("../Shared/assets/information/pond.svg")
                sourceSize: Qt.size(120, 120)
            }

            Rectangle {
                x: 98
                y: 31
                width: Math.max(44, verLabel.implicitWidth + 12)
                height: 18
                radius: 9
                color: "transparent"
                border.width: 1
                border.color: Qt.alpha(root.style.text, 0.5)

                InfoLabel {
                    id: verLabel
                    anchors.horizontalCenter: parent.horizontalCenter
                    capY: 5
                    text: "YASB"
                }
            }

            InfoLabel {
                x: 98
                capY: 62
                text: "Little\nPond"
                color: root.style.text
                font.family: root.style.titleFontFamily
                font.pixelSize: 17
                font.letterSpacing: 0
                lineHeightMode: Text.FixedHeight
                lineHeight: 17
            }

            // Enlarged stylized WIN scanline wordmark matching PondOS ARCH footer aesthetic (x: 414..550)
            Image {
                x: 414
                y: 31
                width: 136
                height: 60
                source: Qt.resolvedUrl("../Shared/assets/information/windows.svg?rev=20261230_08")
                sourceSize: Qt.size(272, 120)
                fillMode: Image.PreserveAspectFit
            }

            Image {
                x: 155
                y: 31
                width: 80.8359375
                height: 61
                source: Qt.resolvedUrl("../Shared/assets/information/icons.svg")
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
                            ink: root.style.sidebarBackground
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

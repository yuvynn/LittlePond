pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS Screenshot Preview widget:
// - Auto-appears above Controls (bottom slot) when a new screenshot is captured (clipboard or Screenshots folder)
// - Shows lavender/accent "Copy'd" pill at top edge for 3 seconds on capture or when clicking Copy
// - Hover reveals top-left Dismiss (x) and top-right Copy circular buttons + OpenHandCursor
// - Supports native Windows Drag & Drop (text/uri-list) to drop the PNG directly into browsers, Discord, Explorer, etc.
Item {
    id: pondShot

    component Settings: QtObject {
        required property Theme theme
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondShot.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondShot.theme
        overrideName: ("activePondTheme" in pondShot.bar) ? pondShot.bar.activePondTheme : ""
    }

    DataFolder {
        id: shotDataFolder
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    property string screenshotPath: ""
    property string screenshotName: ""
    property int revision: 0
    property bool showCopiedBadge: false
    property bool isDraggingFile: false
    property bool pendingAutoDismiss: false

    readonly property bool shown: screenshotPath !== ""
    readonly property string fileUrl: screenshotPath !== ""
        ? encodeURI("file:///" + screenshotPath.replace(/\\/g, "/")).replace(/#/g, "%23")
        : ""
    readonly property string imageUrl: fileUrl !== "" ? `${fileUrl}?v=${revision}` : ""

    readonly property real targetHeight: shown ? style.lerp(104, 48, heightProgress) : 0

    implicitWidth: cardWidth
    implicitHeight: targetHeight
    width: implicitWidth
    height: targetHeight
    visible: targetHeight > 0.5
    clip: false

    function scriptPath(): string {
        let p = Qt.resolvedUrl("monitor_screenshot.py").toString()
        if (p.startsWith("file:///"))
            p = p.slice(8)
        else if (p.startsWith("file://"))
            p = p.slice(7)
        return decodeURIComponent(p).replace(/\//g, "\\")
    }

    function captureDir(): string {
        return shotDataFolder.file("captures")
    }

    function dismissPreview() {
        copiedBadgeTimer.stop()
        autoDismissTimer.stop()
        unhoverDismissTimer.stop()
        pendingAutoDismiss = false
        showCopiedBadge = false
        screenshotPath = ""
        screenshotName = ""
    }

    function copyScreenshotToClipboard() {
        if (screenshotPath === "")
            return
        // Write self-copy marker so monitor_screenshot.py does not treat our own re-copy as a brand-new capture
        const marker = shotDataFolder.file("captures/.self_copy")
        if (marker)
            FileStore.write(marker, String(Date.now()))

        const safePath = screenshotPath.replace(/'/g, "''")
        const ps = `Add-Type -AssemblyName System.Windows.Forms,System.Drawing;$i=[System.Drawing.Image]::FromFile('${safePath}');$b=New-Object System.Drawing.Bitmap($i);$i.Dispose();[System.Windows.Forms.Clipboard]::SetImage($b);$b.Dispose()`
        copyProc.command = ["powershell.exe", "-NoProfile", "-STA", "-WindowStyle", "Hidden", "-Command", ps]
        copyProc.start()

        pendingAutoDismiss = false
        unhoverDismissTimer.stop()
        showCopiedBadge = true
        copiedBadgeTimer.restart()
        autoDismissTimer.restart()
    }

    Timer {
        id: copiedBadgeTimer
        interval: 3000
        repeat: false
        onTriggered: pondShot.showCopiedBadge = false
    }

    Timer {
        id: autoDismissTimer
        interval: 15000
        repeat: false
        onTriggered: {
            if (pondShot.cardHovered || pondShot.isDraggingFile)
                pondShot.pendingAutoDismiss = true
            else
                pondShot.dismissPreview()
        }
    }

    Timer {
        id: unhoverDismissTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (!pondShot.cardHovered && !pondShot.isDraggingFile && pondShot.pendingAutoDismiss)
                pondShot.dismissPreview()
        }
    }

    Timer {
        id: monitorRetryTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (!monitorProc.running)
                monitorProc.run()
        }
    }

    Process {
        id: copyProc
    }

    Process {
        id: monitorProc
        format: "jsonLines"
        encoding: "utf-8"
        command: ["python", pondShot.scriptPath(), "--data-dir", pondShot.captureDir()]
        onReceived: val => {
            if (!val || typeof val !== "object" || !val.path)
                return
            const p = String(val.path)
            const nm = String(val.name || "")
            const isUpgrade = !!val.upgrade
            pondShot.screenshotPath = p
            pondShot.screenshotName = nm
            pondShot.revision += 1
            if (!isUpgrade) {
                pondShot.pendingAutoDismiss = false
                unhoverDismissTimer.stop()
                pondShot.showCopiedBadge = true
                copiedBadgeTimer.restart()
                autoDismissTimer.restart()
            } else if (!autoDismissTimer.running && !pondShot.pendingAutoDismiss) {
                autoDismissTimer.restart()
            }
        }
        onFailed: err => {
            console.warn("Screenshot monitor failed:", err)
            monitorRetryTimer.restart()
        }
        onFinished: monitorRetryTimer.restart()
    }

    Component.onCompleted: monitorProc.run()

    // Native OS Drag-and-Drop proxy (exports CF_HDROP via text/uri-list to browsers, Discord, Explorer, etc.)
    Item {
        id: dragProxy
        x: 0
        y: 0
        width: cardWrap.width
        height: cardWrap.height
        Drag.active: bodyMouse.drag.active && pondShot.fileUrl !== ""
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.mimeData: ({
            "text/uri-list": pondShot.fileUrl !== "" ? (pondShot.fileUrl + "\r\n") : ""
        })
        Drag.imageSource: pondShot.fileUrl
        Drag.hotSpot.x: Math.round(width / 2)
        Drag.hotSpot.y: Math.round(height / 2)

        Drag.onActiveChanged: {
            pondShot.isDraggingFile = Drag.active
            if (!Drag.active) {
                x = 0
                y = 0
            }
        }
    }

    readonly property bool cardHovered: !collapsed
        && (bodyMouse.containsMouse || dismissMouse.containsMouse || copyMouse.containsMouse)

    onCardHoveredChanged: {
        if (cardHovered)
            unhoverDismissTimer.stop()
        else if (pendingAutoDismiss && !isDraggingFile)
            unhoverDismissTimer.restart()
    }

    onIsDraggingFileChanged: {
        if (isDraggingFile)
            unhoverDismissTimer.stop()
        else if (pendingAutoDismiss && !cardHovered)
            unhoverDismissTimer.restart()
    }

    // Main Preview Card
    Item {
        id: cardWrap
        x: 0
        y: 0
        width: pondShot.cardWidth
        height: parent.height
        visible: pondShot.shown
        clip: false

        readonly property real cardRadius: pondShot.style.lerp(
            pondShot.style.cardExpandedRadius + 2,
            pondShot.style.cardRadius,
            pondShot.widthProgress
        )

        // Background fallback surface
        PondCard {
            anchors.fill: parent
            style: pondShot.style
            collapseWidthProgress: pondShot.widthProgress
        }

        // Rounded Screenshot Image Surface
        Item {
            id: imgClipWrap
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: imgMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            Rectangle {
                anchors.fill: parent
                color: pondShot.style.backSurface
            }

            Image {
                id: previewImg
                anchors.fill: parent
                source: pondShot.imageUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
            }

            // Subtle hover scrim so white circular buttons stand out cleanly
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.24)
                opacity: pondShot.cardHovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
            }

            Rectangle {
                id: imgMask
                anchors.fill: parent
                radius: cardWrap.cardRadius
                visible: false
                layer.enabled: true
            }
        }

        // Subtle outer border matching LittlePond card outline
        Rectangle {
            anchors.fill: parent
            radius: cardWrap.cardRadius
            color: "transparent"
            border.width: 1
            border.color: pondShot.cardHovered
                ? Qt.alpha(pondShot.style.sidebarForeground, 0.36)
                : Qt.alpha(pondShot.style.sidebarForeground, 0.22)
            antialiasing: true
            Behavior on border.color { ColorAnimation { duration: 120; easing.type: Easing.OutCubic } }
        }

        // Body drag-and-drop & click handler
        MouseArea {
            id: bodyMouse
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: pondShot.isDraggingFile ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            drag.target: pondShot.fileUrl !== "" ? dragProxy : null
            drag.threshold: 6

            property bool wasDragged: false

            onPressed: mouse => {
                if (mouse.button === Qt.LeftButton)
                    wasDragged = false
            }

            drag.onActiveChanged: {
                if (drag.active)
                    wasDragged = true
            }

            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton && !wasDragged) {
                    if (pondShot.collapsed)
                        pondShot.copyScreenshotToClipboard()
                    else if (pondShot.fileUrl !== "")
                        Qt.openUrlExternally(pondShot.fileUrl)
                } else if (mouse.button === Qt.MiddleButton || (mouse.button === Qt.RightButton && pondShot.collapsed)) {
                    pondShot.dismissPreview()
                }
            }
        }

        // Top-left white circular Dismiss (x) button (shown on hover in expanded mode)
        Rectangle {
            id: dismissBtn
            visible: !pondShot.collapsed && opacity > 0.01
            opacity: pondShot.cardHovered ? 1 : 0
            scale: dismissMouse.containsMouse ? 1.07 : 1.0
            x: 8
            y: 8
            width: 28
            height: 28
            radius: 14
            z: 6
            color: "#FFFFFF"
            antialiasing: true

            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

            PondShadow {
                anchors.fill: parent
                cornerRadius: 14
                shadows: pondShot.style.controlShadows
            }

            PondIcon {
                anchors.centerIn: parent
                style: pondShot.style
                size: 12
                source: Qt.resolvedUrl("../Shared/assets/close.svg")
                tintColor: "#141416"
                forceTint: true
            }

            MouseArea {
                id: dismissMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    mouse.accepted = true
                    pondShot.dismissPreview()
                }
            }

            ToolTip.visible: dismissMouse.containsMouse
            ToolTip.delay: 400
            ToolTip.text: "Dismiss screenshot"
        }

        // Top-right white circular Copy button (shown on hover in expanded mode)
        Rectangle {
            id: copyBtn
            visible: !pondShot.collapsed && opacity > 0.01
            opacity: pondShot.cardHovered ? 1 : 0
            scale: copyMouse.containsMouse ? 1.07 : 1.0
            anchors.right: parent.right
            anchors.rightMargin: 8
            y: 8
            width: 28
            height: 28
            radius: 14
            z: 6
            color: "#FFFFFF"
            antialiasing: true

            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

            PondShadow {
                anchors.fill: parent
                cornerRadius: 14
                shadows: pondShot.style.controlShadows
            }

            PondIcon {
                anchors.centerIn: parent
                style: pondShot.style
                size: 14
                source: Qt.resolvedUrl("../Shared/assets/quicklaunch/copy.svg")
                tintColor: "#141416"
                forceTint: true
            }

            MouseArea {
                id: copyMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    mouse.accepted = true
                    pondShot.copyScreenshotToClipboard()
                }
            }

            ToolTip.visible: copyMouse.containsMouse
            ToolTip.delay: 400
            ToolTip.text: "Copy screenshot"
        }

        // Top-center floating "Copy'd" pill badge (straddles top border for 3 seconds)
        Rectangle {
            id: copiedPill
            visible: !pondShot.collapsed && opacity > 0.01
            opacity: pondShot.showCopiedBadge ? 1 : 0
            scale: pondShot.showCopiedBadge ? 1.0 : 0.86
            anchors.horizontalCenter: parent.horizontalCenter
            y: -11
            z: 10
            width: copiedText.implicitWidth + 22
            height: 24
            radius: 12
            color: pondShot.style.accent
            antialiasing: true

            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

            Text {
                id: copiedText
                anchors.centerIn: parent
                text: "Copy'd"
                color: pondShot.style.accentText
                font.family: pondShot.style.bodyFontFamily
                font.weight: Font.Medium
                font.pixelSize: 12
            }
        }

        // Compact-mode accent dot when Copy'd is active
        Rectangle {
            visible: pondShot.collapsed && pondShot.showCopiedBadge
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 4
            width: 8
            height: 8
            radius: 4
            color: pondShot.style.accent
            z: 8
        }
    }

    ToolTip.visible: pondShot.shown && pondShot.collapsed && bodyMouse.containsMouse
    ToolTip.delay: 400
    ToolTip.text: "Click to copy \u00B7 Drag to share \u00B7 Right-click to dismiss"
}

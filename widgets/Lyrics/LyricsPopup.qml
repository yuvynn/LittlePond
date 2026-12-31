pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Yasb.Common
import "../Shared"

// PondOS Synced Lyrics Flyout matching PondOS Lyrics popup:
// - Floating top-right PondCloseButton
// - Title & artist header
// - Smooth auto-scrolling synced lyrics with click-to-seek and PondScrollBar
// - Bottom Sync delay control bar (- / 0.00 s / +)
BackdropPopup {
    id: popup

    required property PondStyle style
    required property var lyricsWidget
    property int openDuration: style.openDuration
    property int closeDuration: style.closeDuration
    property real reveal: 0

    readonly property int panelWidth: style.panelWidth
    readonly property int panelHeight: 432
    readonly property int topInset: 14
    readonly property int rightInset: 20

    property bool manualScrolling: false

    function scrollToActive(immediate: bool) {
        if (!visible || !lyricsWidget || lyricsWidget.lines.length === 0)
            return
        const idx = Math.max(0, lyricsWidget.activeLineIndex)
        const item = lyricsList.itemAtIndex(idx)
        let targetY = lyricsList.contentY
        if (item) {
            targetY = item.y - (lyricsList.height - item.height) * 0.42
        } else {
            lyricsList.positionViewAtIndex(idx, ListView.Center)
            return
        }
        const maxY = Math.max(0, lyricsList.contentHeight - lyricsList.height)
        const clamped = Math.max(0, Math.min(maxY, targetY))
        if (immediate) {
            scrollAnim.stop()
            lyricsList.contentY = clamped
        } else if (!manualScrolling) {
            scrollAnim.stop()
            scrollAnim.to = clamped
            scrollAnim.start()
        }
    }

    title: "Lyrics"
    width: panelWidth + rightInset
    height: panelHeight + topInset
    backdropItem: surface
    enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: popup.openDuration; easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: popup.closeDuration; easing.type: Easing.InCubic }
    onVisibleChanged: {
        if (!visible) {
            reveal = 0
            manualScrolling = false
            manualCooldown.stop()
            scrollAnim.stop()
        } else {
            manualScrolling = false
            Qt.callLater(() => popup.scrollToActive(true))
        }
    }

    Timer {
        id: manualCooldown
        interval: 2600
        onTriggered: {
            popup.manualScrolling = false
            popup.scrollToActive(false)
        }
    }

    NumberAnimation {
        id: scrollAnim
        target: lyricsList
        property: "contentY"
        duration: 240
        easing.type: Easing.OutCubic
    }

    Connections {
        target: popup.lyricsWidget
        function onActiveLineIndexChanged() {
            if (popup.visible && !popup.manualScrolling)
                Qt.callLater(() => popup.scrollToActive(false))
        }
        function onLinesChanged() {
            if (popup.visible) {
                popup.manualScrolling = false
                Qt.callLater(() => popup.scrollToActive(true))
            }
        }
    }

    PondPanelSurface {
        id: surface

        x: 0
        y: popup.topInset
        width: popup.panelWidth
        height: popup.panelHeight
        style: popup.style
        opacity: popup.reveal
        scale: popup.style.popupClosedScale + popup.reveal * (1 - popup.style.popupClosedScale)
        transformOrigin: Item.TopLeft

        // Header: Track Title + Artist
        Column {
            id: headerCol
            x: popup.style.panelPadding
            y: 18
            width: parent.width - popup.style.panelPadding * 2 - 16
            spacing: 2

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: popup.lyricsWidget.displayTitle
                color: popup.style.text
                font.family: popup.style.bodyFontFamily
                font.weight: Font.DemiBold
                font.pixelSize: popup.style.fontSubhead
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                visible: text !== ""
                text: popup.lyricsWidget.displayArtist
                color: popup.style.text
                opacity: 0.62
                font.family: popup.style.bodyFontFamily
                font.weight: Font.Normal
                font.pixelSize: popup.style.fontCaption
            }
        }

        // Scrollable Synced Lyrics List
        ListView {
            id: lyricsList

            x: popup.style.panelPadding
            y: headerCol.y + headerCol.implicitHeight + 22
            width: parent.width - popup.style.panelPadding * 2
            height: Math.max(80, footerBar.y - y - 8)
            clip: true
            spacing: 12
            boundsBehavior: Flickable.StopAtBounds
            model: popup.lyricsWidget.lines
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AlwaysOff }

            onMovementStarted: {
                popup.manualScrolling = true
                scrollAnim.stop()
                manualCooldown.restart()
            }

            WheelHandler {
                onWheel: {
                    popup.manualScrolling = true
                    scrollAnim.stop()
                    manualCooldown.restart()
                }
            }

            delegate: Item {
                id: lineItem

                required property var modelData
                required property int index

                readonly property bool isCurrent: index === popup.lyricsWidget.activeLineIndex
                readonly property bool isPast: popup.lyricsWidget.activeLineIndex >= 0 && index < popup.lyricsWidget.activeLineIndex
                readonly property var wordTokens: isCurrent
                    ? popup.lyricsWidget.buildWordTokensForLine(index)
                    : []

                readonly property real viewH: Math.max(1, lyricsList.height)
                readonly property real centerRel: (y - lyricsList.contentY + height * 0.5) / viewH
                readonly property real edgeFactor: {
                    if (centerRel < 0.28) {
                        const t = Math.max(0, Math.min(1, (0.28 - centerRel) / 0.28))
                        return t * t * (3 - 2 * t)
                    }
                    if (centerRel > 0.72) {
                        const t = Math.max(0, Math.min(1, (centerRel - 0.72) / 0.28))
                        return t * t * (3 - 2 * t)
                    }
                    return 0
                }
                readonly property real edgeBlur: edgeFactor * 0.34

                width: lyricsList.width - 6
                implicitHeight: (isCurrent ? currentWordWrap.implicitHeight : lineText.implicitHeight) + 2
                height: implicitHeight
                opacity: 1.0 - edgeFactor * 0.86
                layer.enabled: edgeBlur > 0.01
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 8
                    blur: lineItem.edgeBlur
                }

                Text {
                    id: lineText
                    visible: !lineItem.isCurrent
                    width: parent.width
                    text: lineItem.modelData.text
                    wrapMode: Text.WordWrap
                    color: popup.lyricsWidget.popupLyricTextColor
                    opacity: lineHover.hovered && popup.lyricsWidget.canSeek ? 0.85 : (lineItem.isPast ? 0.42 : 0.56)
                    font.family: popup.lyricsWidget.lyricFontFamily(lineItem.modelData.text)
                    font.weight: popup.lyricsWidget.lyricFontWeight(lineItem.modelData.text, Font.Normal, Font.Normal)
                    font.pixelSize: Math.round(popup.style.fontBody * 1.5)

                    Behavior on opacity {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }
                }

                Item {
                    id: currentWordWrap
                    visible: lineItem.isCurrent
                    width: parent.width
                    implicitHeight: pDimWordFlow.implicitHeight
                    height: implicitHeight

                    Flow {
                        id: pDimWordFlow
                        width: parent.width
                        spacing: 0

                        Repeater {
                            model: lineItem.isCurrent ? lineItem.wordTokens : []
                            delegate: Text {
                                required property var modelData
                                text: modelData.text
                                color: popup.lyricsWidget.popupLyricTextColor
                                opacity: 0.34
                                font.family: popup.lyricsWidget.lyricFontFamily(modelData.text)
                                font.weight: popup.lyricsWidget.lyricFontWeight(modelData.text, Font.Bold, Font.DemiBold)
                                font.pixelSize: Math.round(popup.style.fontBody * 1.5)
                            }
                        }
                    }

                    MultiEffect {
                        anchors.fill: pBrightWordFlow
                        source: pBrightWordFlow
                        blurEnabled: true
                        blurMax: 6
                        blur: 0.42
                        colorization: 1.0
                        colorizationColor: popup.lyricsWidget.popupLyricTextColor
                        opacity: 0.42
                    }

                    Flow {
                        id: pBrightWordFlow
                        width: parent.width
                        spacing: 0

                        Repeater {
                            model: lineItem.isCurrent ? lineItem.wordTokens : []
                            delegate: Text {
                                required property var modelData
                                text: modelData.text
                                color: popup.lyricsWidget.popupLyricTextColor
                                opacity: popup.lyricsWidget.wordFadeOpacity(modelData) * 0.98
                                font.family: popup.lyricsWidget.lyricFontFamily(modelData.text)
                                font.weight: popup.lyricsWidget.lyricFontWeight(modelData.text, Font.Bold, Font.DemiBold)
                                font.pixelSize: Math.round(popup.style.fontBody * 1.5)
                            }
                        }
                    }
                }

                HoverHandler {
                    id: lineHover
                    enabled: popup.lyricsWidget.canSeek
                    cursorShape: popup.lyricsWidget.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                }

                TapHandler {
                    enabled: popup.lyricsWidget.canSeek
                    onTapped: {
                        popup.manualScrolling = false
                        popup.lyricsWidget.seekToLine(lineItem.modelData.time)
                    }
                }
            }
        }

        PondScrollBar {
            style: popup.style
            flickable: lyricsList
            verticalInset: lyricsList.y
            edgeMargin: 6
        }

        // Bottom Sync Delay Control Bar ("Sync  -  0.00 s  +")
        Item {
            id: footerBar

            x: popup.style.panelPadding
            y: parent.height - 42
            width: parent.width - popup.style.panelPadding * 2
            height: 30

            PondDivider {
                x: 0
                y: 0
                width: parent.width
                style: popup.style
            }

            Row {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                height: 24
                spacing: 8

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Sync"
                    color: popup.style.text
                    opacity: 0.55
                    font.family: popup.style.bodyFontFamily
                    font.pixelSize: popup.style.fontCaption
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: popup.style.radiusXs
                    color: minusHover.hovered ? popup.style.drawerRowHover : "transparent"

                    Behavior on color { ColorAnimation { duration: popup.style.controlDuration; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: "\u2212"
                        color: popup.style.text
                        opacity: minusHover.hovered ? 0.95 : 0.65
                        font.family: popup.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: popup.style.fontBody
                    }

                    HoverHandler { id: minusHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: popup.lyricsWidget.adjustOffset(-0.25) }
                }

                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(46, offsetTxt.implicitWidth + 6)
                    height: 22

                    Text {
                        id: offsetTxt
                        anchors.centerIn: parent
                        text: popup.lyricsWidget.formattedOffset
                        color: Math.abs(popup.lyricsWidget.syncOffsetSec) > 0.001 ? popup.style.accent : popup.style.text
                        opacity: Math.abs(popup.lyricsWidget.syncOffsetSec) > 0.001 ? 0.98 : 0.78
                        font.family: popup.style.monoFontFamily
                        font.pixelSize: popup.style.fontCaption
                    }

                    HoverHandler { id: resetHover; cursorShape: Qt.PointingHandCursor }
                    ToolTip.visible: resetHover.hovered && Math.abs(popup.lyricsWidget.syncOffsetSec) > 0.001
                    ToolTip.delay: 350
                    ToolTip.text: "Reset sync delay to 0.00 s"
                    TapHandler { onTapped: popup.lyricsWidget.resetOffset() }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: popup.style.radiusXs
                    color: plusHover.hovered ? popup.style.drawerRowHover : "transparent"

                    Behavior on color { ColorAnimation { duration: popup.style.controlDuration; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: popup.style.text
                        opacity: plusHover.hovered ? 0.95 : 0.65
                        font.family: popup.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: popup.style.fontBody
                    }

                    HoverHandler { id: plusHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: popup.lyricsWidget.adjustOffset(0.25) }
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 3
                visible: text !== ""
                text: popup.lyricsWidget.lyricSource
                color: popup.style.text
                opacity: 0.35
                font.family: popup.style.bodyFontFamily
                font.pixelSize: popup.style.fontMicro
            }
        }
    }

    PondCloseButton {
        style: popup.style
        x: popup.panelWidth - 20
        y: 1
        z: 10
        opacity: popup.reveal
        accessibleLabel: "Close lyrics"
        onClicked: popup.close()
    }
}

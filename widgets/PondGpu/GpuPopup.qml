pragma ComponentBehavior: Bound

import QtQuick
import Yasb.Common
import "../PondShared"

// PondOS GPU Telemetry Flyout using PondPanelSurface & shared PondDetailLine / PondProgressBar.
BackdropPopup {
    id: popup

    required property PondStyle style
    required property var gpuWidget
    property int openDuration: style.openDuration
    property int closeDuration: style.closeDuration
    property real reveal: 0

    title: "GPU"
    width: style.panelWidth
    height: surfaceCol.implicitHeight + style.panelPadding * 2
    backdropItem: surface
    enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: popup.openDuration; easing.type: Easing.OutCubic }
    exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: popup.closeDuration; easing.type: Easing.InCubic }
    onVisibleChanged: {
        if (!visible)
            reveal = 0
    }

    PondPanelSurface {
        id: surface

        anchors.fill: parent
        style: popup.style
        opacity: popup.reveal
        scale: popup.style.popupClosedScale + popup.reveal * (1 - popup.style.popupClosedScale)
        transformOrigin: Item.BottomLeft

        Column {
            id: surfaceCol
            x: popup.style.panelPadding
            y: popup.style.panelPadding
            width: parent.width - popup.style.panelPadding * 2
            spacing: popup.style.spaceMd

            // Header
            Row {
                width: parent.width
                spacing: popup.style.spaceSm

                PondIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    style: popup.style
                    size: 20
                    forceTint: true
                    source: Qt.resolvedUrl("../PondShared/assets/gpu.svg")
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 28
                    elide: Text.ElideRight
                    text: popup.gpuWidget.gpuName
                    color: popup.style.text
                    font.family: popup.style.titleFontFamily
                    font.pixelSize: popup.style.fontSectionTitle
                }
            }

            PondDivider {
                width: parent.width
                style: popup.style
            }

            // Utilization bar
            Column {
                width: parent.width
                spacing: 6

                Item {
                    width: parent.width
                    height: 18

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Core Utilization"
                        color: popup.style.text
                        opacity: 0.7
                        font.family: popup.style.bodyFontFamily
                        font.weight: Font.Medium
                        font.pixelSize: popup.style.fontBody
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: `${popup.gpuWidget.gpuPercent}%`
                        color: popup.style.accent
                        font.family: popup.style.monoFontFamily
                        font.weight: Font.DemiBold
                        font.pixelSize: popup.style.fontBody
                    }
                }

                PondProgressBar {
                    width: parent.width
                    style: popup.style
                    value: popup.gpuWidget.gpuPercent / 100.0
                    barHeight: 8
                    barRadius: 4
                    trackColor: popup.style.drawerSliderTrack
                    fillColor: popup.style.accent
                }
            }

            // Telemetry rows
            Column {
                width: parent.width
                spacing: popup.style.spaceMd

                PondDetailLine {
                    width: parent.width
                    style: popup.style
                    label: "Dedicated VRAM"
                    value: popup.gpuWidget.vramTotalGb > 0
                        ? `${popup.gpuWidget.vramUsedGb.toFixed(2)} GB / ${popup.gpuWidget.vramTotalGb.toFixed(1)} GB (${popup.gpuWidget.vramFreeGb.toFixed(1)} GB free)`
                        : "Unavailable"
                }

                PondDetailLine {
                    width: parent.width
                    style: popup.style
                    label: "Shared Memory"
                    value: popup.gpuWidget.sharedTotalGb > 0
                        ? `${popup.gpuWidget.sharedUsedGb.toFixed(2)} GB / ${popup.gpuWidget.sharedTotalGb.toFixed(1)} GB`
                        : "Unavailable"
                }

                PondDetailLine {
                    width: parent.width
                    style: popup.style
                    label: "Temperature & Fan"
                    value: (popup.gpuWidget.gpuTemp > 0 ? `${popup.gpuWidget.gpuTemp}\u00b0C` : "--\u00b0C")
                        + "  \u00b7  "
                        + (popup.gpuWidget.fanSpeed > 0 ? `Fan ${popup.gpuWidget.fanSpeed}%` : "Fan --")
                }

                PondDetailLine {
                    width: parent.width
                    style: popup.style
                    label: "Power Draw"
                    value: popup.gpuWidget.powerDraw > 0
                        ? `${popup.gpuWidget.powerDraw.toFixed(1)} W`
                        : "Unavailable"
                }
            }
        }
    }
}

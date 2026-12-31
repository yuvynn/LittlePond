pragma ComponentBehavior: Bound

import QtQuick

// Shared segmented pill control with concentric outer/inner corner radii.
// Variants:
//   - "subtle" (default): PondOS Lock & Sleep style (drawerFill active, transparent rest)
//   - "accent"          : Accent-highlighted active segment
Rectangle {
    id: root

    required property PondStyle style
    property string variant: "subtle"
    property var model: []
    property int currentIndex: 0
    property int segmentWidth: 44
    property int controlHeight: style.segmentedHeight

    signal selected(int index, var item)

    implicitWidth: Math.max(1, model.length) * segmentWidth + 2
    implicitHeight: controlHeight
    width: implicitWidth
    height: controlHeight
    radius: style.radiusMd
    color: "transparent"
    border.width: 1
    border.color: style.outline
    antialiasing: true

    // Absorb background clicks inside segmented frame
    MouseArea { anchors.fill: parent; onClicked: {} }

    Row {
        anchors.fill: parent
        anchors.margins: 1
        spacing: 0

        Repeater {
            model: root.model

            delegate: Rectangle {
                id: segBtn
                required property var modelData
                required property int index

                readonly property bool active: index === root.currentIndex
                readonly property bool isFirst: index === 0
                readonly property bool isLast: index === root.model.length - 1
                readonly property string labelText: typeof modelData === "object" && modelData !== null && "label" in modelData
                    ? String(modelData.label) : String(modelData)

                width: root.segmentWidth
                height: parent.height
                topLeftRadius: isFirst ? root.style.radiusSm : 2
                bottomLeftRadius: isFirst ? root.style.radiusSm : 2
                topRightRadius: isLast ? root.style.radiusSm : 2
                bottomRightRadius: isLast ? root.style.radiusSm : 2
                color: {
                    if (root.variant === "accent") {
                        return active ? root.style.accent
                            : (segHover.hovered ? root.style.drawerHover : "transparent")
                    }
                    return active
                        ? (segHover.hovered ? root.style.controlHover : root.style.drawerFill)
                        : (segHover.hovered ? root.style.drawerRowHover : "transparent")
                }
                antialiasing: true

                Behavior on color {
                    ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
                }

                Text {
                    anchors.centerIn: parent
                    text: segBtn.labelText
                    color: root.variant === "accent" && segBtn.active ? root.style.accentText : root.style.text
                    opacity: segBtn.active ? 1.0 : (segHover.hovered ? 0.85 : 0.55)
                    font.family: root.style.bodyFontFamily
                    font.weight: segBtn.active ? Font.Medium : Font.Normal
                    font.pixelSize: root.style.fontCaption
                }

                HoverHandler {
                    id: segHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: root.selected(segBtn.index, segBtn.modelData)
                }
            }
        }
    }
}

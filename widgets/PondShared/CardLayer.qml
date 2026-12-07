import QtQuick
import QtQuick.Effects

// Keeps each stacked page alive while scaling, clipping, and blurring it behind the front card.
Item {
    id: root

    required property PondStyle style
    property Component cardComponent: null
    property var selection: ({})
    property var stackController: null
    property bool interactive: false
    property real backingAmount: 0
    property rect frontCardRect: Qt.rect(0, 0, 0, 0)
    property real frontCardRadius: style.panelRadius

    readonly property bool blurCovered: style.translucent && backingAmount > 0 && frontCardRect.width > 0 && frontCardRect.height > 0
    readonly property int blurMax: 48
    readonly property real naturalHeight: cardLoader.item ? cardLoader.item.implicitHeight : 0
    readonly property bool ready: cardLoader.status === Loader.Ready
    readonly property real cardScale: width / style.panelWidth
    readonly property real dividerY: (cardLoader.item && "headerDividerY" in cardLoader.item) ? cardLoader.item.headerDividerY : 59.5
    readonly property bool hasHeaderDivider: (cardLoader.item && "headerDividerVisible" in cardLoader.item) ? cardLoader.item.headerDividerVisible : true

    clip: false

    Item {
        id: cardBody

        anchors.fill: parent
        anchors.margins: -root.blurMax
        opacity: root.blurCovered ? 0 : 1
        layer.enabled: root.blurCovered

        Item {
            anchors.fill: parent
            anchors.margins: root.blurMax
            clip: true

            PondPanelSurface {
                anchors.fill: parent
                style: root.style
                backingAmount: root.backingAmount
                borderRadius: root.style.lerp(root.style.panelRadius, 14.38, root.backingAmount)
            }

            Loader {
                id: cardLoader

                width: root.style.panelWidth
                height: item ? item.implicitHeight : 0
                sourceComponent: root.cardComponent
                enabled: root.interactive
                scale: root.width / root.style.panelWidth
                transformOrigin: Item.TopLeft

                onLoaded: root.configureCard()
            }

            Rectangle {
                x: 19.5 * root.cardScale
                y: root.dividerY * root.cardScale
                width: 276 * root.cardScale
                height: 1
                z: 2
                visible: root.hasHeaderDivider
                color: root.style.outline
                antialiasing: false
            }

            // Soft overlap shadow cast by the front card onto the exposed back card strip.
            RectangularShadow {
                x: root.frontCardRect.x
                y: root.frontCardRect.y
                width: root.frontCardRect.width
                height: root.frontCardRect.height
                radius: root.frontCardRadius
                offset: Qt.vector2d(0, -4)
                blur: 18
                spread: 0
                color: Qt.rgba(0, 0, 0, 0.34)
                z: 3
                visible: root.backingAmount > 0 && root.frontCardRect.width > 0 && root.frontCardRect.height > 0
                opacity: root.backingAmount
                antialiasing: true
                cached: false
            }
        }
    }

    Loader {
        anchors.fill: cardBody
        active: root.blurCovered
        sourceComponent: Item {
            Item {
                id: coverageMask
                anchors.fill: parent
                visible: false
                layer.enabled: true

                Rectangle {
                    x: root.frontCardRect.x + root.blurMax
                    y: root.frontCardRect.y + root.blurMax
                    width: root.frontCardRect.width
                    height: root.frontCardRect.height
                    radius: root.frontCardRadius
                    color: "white"
                }
            }

            MultiEffect {
                anchors.fill: parent
                source: cardBody
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: coverageMask
                maskInverted: true
            }

            MultiEffect {
                anchors.fill: parent
                source: cardBody
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: coverageMask
                blurEnabled: true
                blurMax: root.blurMax
                blur: root.backingAmount
            }
        }
    }

    onSelectionChanged: configureCard()
    onInteractiveChanged: configureCard()

    function configureCard() {
        const loaded = cardLoader.item
        if (!loaded)
            return
        if ("stackController" in loaded)
            loaded.stackController = root.stackController
        if ("interactive" in loaded)
            loaded.interactive = root.interactive
        if ("style" in loaded)
            loaded.style = root.style
        if ("selection" in loaded)
            loaded.selection = root.selection || ({})
    }
}

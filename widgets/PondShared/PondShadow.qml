pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects

// Shared multi-layer soft elevation shadow matching PondOS panel/modal/control tokens.
Item {
    id: root

    property var shadows: []
    property real cornerRadius: 0

    Repeater {
        model: root.shadows

        delegate: RectangularShadow {
            required property var modelData
            anchors.fill: parent
            offset: Qt.vector2d(modelData.x, modelData.y)
            radius: root.cornerRadius
            blur: modelData.blur
            spread: 0
            color: Qt.rgba(0, 0, 0, modelData.alpha)
            antialiasing: true
            cached: false
        }
    }
}

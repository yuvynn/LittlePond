import QtQuick
import QtQuick.Effects

// Shared crisp SVG icon with optional GPU MultiEffect colorization.
// Replaces duplicated Image + MultiEffect boilerplate across widgets and popups.
Item {
    id: root

    property PondStyle style: null
    property url source: ""
    property real size: 16
    property real iconWidth: size
    property real iconHeight: size
    property color tintColor: style ? style.text : "#FFFFFF"
    property bool tinted: true
    property bool forceTint: false
    property real iconRotation: 0
    property int fillMode: Image.PreserveAspectFit

    readonly property bool shouldColorize: tinted
        && (forceTint || !Qt.colorEqual(tintColor, "#FFFFFF"))

    implicitWidth: iconWidth
    implicitHeight: iconHeight
    width: iconWidth
    height: iconHeight

    Image {
        id: img
        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(Math.max(1, Math.round(root.iconWidth * 2)), Math.max(1, Math.round(root.iconHeight * 2)))
        fillMode: root.fillMode
        smooth: true
        mipmap: true
        rotation: root.iconRotation
        visible: !root.shouldColorize
    }

    MultiEffect {
        anchors.fill: img
        source: img
        visible: root.shouldColorize && root.source.toString().length > 0
        rotation: root.iconRotation
        colorization: 1.0
        colorizationColor: root.tintColor
    }
}

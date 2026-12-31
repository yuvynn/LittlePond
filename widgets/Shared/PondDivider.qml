import QtQuick

// Shared 1px horizontal or vertical hairline divider.
Rectangle {
    id: root

    required property PondStyle style
    property int orientation: Qt.Horizontal
    property color dividerColor: style.outline

    implicitWidth: orientation === Qt.Horizontal ? 100 : 1
    implicitHeight: orientation === Qt.Horizontal ? 1 : 16
    color: dividerColor
    antialiasing: false
}

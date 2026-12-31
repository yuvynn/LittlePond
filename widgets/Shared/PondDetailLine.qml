import QtQuick

// Shared key/value metadata block used in Bluetooth & Wi-Fi details pages.
Item {
    id: root

    required property PondStyle style
    property string label: ""
    property string value: ""

    implicitWidth: style.fieldWidth
    implicitHeight: 30
    width: style.fieldWidth
    height: 30

    Text {
        width: parent.width
        text: root.label
        color: root.style.text
        font.family: root.style.bodyFontFamily
        font.weight: Font.Medium
        font.pixelSize: root.style.fontButton
        elide: Text.ElideRight
    }

    Text {
        y: 21
        width: parent.width
        text: root.value
        color: root.style.text
        opacity: 0.7
        font.family: root.style.bodyFontFamily
        font.pixelSize: root.style.fontBody
        elide: Text.ElideRight
    }
}

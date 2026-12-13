import QtQuick

// Shared modal header enforcing standardized 32px serif title, -0.64 letterSpacing,
// 30px content margin, and an optional right-side action container.
Item {
    id: root

    required property PondStyle style
    property string title: ""
    property int horizontalPadding: style.modalContentPadding
    default property alias actions: actionSlot.data

    x: 0
    y: 20
    width: parent ? parent.width : style.modalWidth
    height: 44

    Text {
        x: root.horizontalPadding
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        color: root.style.text
        font.family: root.style.titleFontFamily
        font.pixelSize: root.style.fontModalTitle
        font.letterSpacing: root.style.modalTitleLetterSpacing
    }

    Row {
        id: actionSlot
        anchors.right: parent.right
        anchors.rightMargin: root.horizontalPadding
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.style.spaceSm
    }
}

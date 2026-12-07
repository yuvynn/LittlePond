import QtQuick

Rectangle {
    id: root

    required property PondStyle style
    property alias text: editor.text
    property string placeholderText: ""
    property bool password: false
    property bool revealed: false
    property real rightPadding: password ? 52 : 14
    property bool readOnly: false
    property bool highlighted: false

    readonly property bool hovered: fieldHover.hovered
    readonly property bool focused: editor.activeFocus

    signal accepted

    function focusEditor() {
        editor.forceActiveFocus(Qt.OtherFocusReason)
    }

    implicitWidth: style.fieldWidth
    implicitHeight: style.fieldHeight
    radius: style.rowRadius
    color: hovered || highlighted ? style.drawerHover
        : focused ? style.fieldFocus : style.drawerFill
    border.width: 0
    antialiasing: true

    Behavior on color {
        ColorAnimation { duration: root.style.controlDuration }
    }

    Text {
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - root.rightPadding
        text: root.placeholderText
        visible: editor.text.length === 0
        color: root.style.text
        opacity: root.focused ? 0.3 : 0.5
        font.family: root.style.bodyFontFamily
        font.weight: Font.Medium
        font.pixelSize: 13
    }

    TextInput {
        id: editor

        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - root.rightPadding
        color: root.password && !root.revealed ? root.style.accent : root.style.text
        selectionColor: root.style.accentText
        selectedTextColor: root.style.text
        font.family: root.style.bodyFontFamily
        font.weight: Font.Medium
        font.pixelSize: root.password && !root.revealed ? 12 : 13
        font.letterSpacing: root.password && !root.revealed ? 2 : 0
        echoMode: root.password && !root.revealed ? TextInput.Password : TextInput.Normal
        passwordCharacter: "\u25a0"
        readOnly: root.readOnly
        activeFocusOnTab: true
        clip: true
        onAccepted: root.accepted()
    }

    HoverHandler {
        id: fieldHover
        cursorShape: Qt.IBeamCursor
    }

    TapHandler {
        onTapped: editor.forceActiveFocus(Qt.MouseFocusReason)
    }

    Item {
        id: eyeButton

        visible: root.password
        x: root.width - 36
        y: 8
        width: 28
        height: 28
        z: 2

        Rectangle {
            anchors.fill: parent
            radius: Math.max(0, root.style.rowRadius - 8)
            color: eyeHover.hovered ? root.style.controlHover : Qt.alpha(root.style.controlHover, 0)
            Behavior on color { ColorAnimation { duration: root.style.controlDuration } }
        }

        Image {
            anchors.centerIn: parent
            width: 20
            height: 20
            source: Qt.resolvedUrl(root.revealed ? "assets/eye-open.svg" : "assets/eye-closed.svg")
            sourceSize: Qt.size(20, 20)
            opacity: eyeHover.hovered ? 1 : 0.7
        }

        HoverHandler {
            id: eyeHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: root.revealed = !root.revealed
        }
    }
}

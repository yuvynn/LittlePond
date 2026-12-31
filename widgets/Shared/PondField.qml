import QtQuick

// Shared text, password, and search input field.
// Modifiers: `password`, `showSearchIcon`, `clearable`, `bordered`, `readOnly`.
Rectangle {
    id: root

    required property PondStyle style
    property alias text: editor.text
    property string placeholderText: ""
    property bool password: false
    property bool revealed: false
    property bool showSearchIcon: false
    property bool clearable: false
    property bool bordered: false
    property real leftInset: showSearchIcon ? 42 : 14
    property real rightPadding: password ? 52 : (clearable ? 44 : 14)
    property bool readOnly: false
    property bool highlighted: false
    property int textPixelSize: style.fontBody

    readonly property bool hovered: fieldHover.hovered
    readonly property bool focused: editor.activeFocus

    signal accepted
    signal cleared

    function focusEditor() {
        editor.forceActiveFocus(Qt.OtherFocusReason)
    }

    implicitWidth: style.fieldWidth
    implicitHeight: style.fieldHeight
    radius: style.rowRadius
    color: hovered || highlighted ? style.drawerHover
        : focused ? style.fieldFocus : style.drawerFill
    border.width: bordered ? 1 : 0
    border.color: focused ? style.accent : style.outline
    antialiasing: true

    Behavior on color {
        ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
    }

    PondIcon {
        visible: root.showSearchIcon
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        style: root.style
        size: 16
        source: Qt.resolvedUrl("assets/search.svg")
        tintColor: root.style.text
        opacity: root.focused ? 0.85 : 0.45

        Behavior on opacity {
            NumberAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic }
        }
    }

    Text {
        x: root.leftInset
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - root.rightPadding
        text: root.placeholderText
        visible: editor.text.length === 0
        color: root.style.text
        opacity: root.focused ? 0.3 : 0.5
        font.family: root.style.bodyFontFamily
        font.weight: Font.Medium
        font.pixelSize: root.textPixelSize
    }

    TextInput {
        id: editor

        x: root.leftInset
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - root.rightPadding
        color: root.password && !root.revealed ? root.style.accent : root.style.text
        selectionColor: root.style.accentText
        selectedTextColor: root.style.text
        font.family: root.style.bodyFontFamily
        font.weight: Font.Medium
        font.pixelSize: root.password && !root.revealed ? root.style.fontCaption : root.textPixelSize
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

    // Password reveal button
    Item {
        id: eyeButton

        visible: root.password
        x: root.width - 36
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        height: 28
        z: 2

        Rectangle {
            anchors.fill: parent
            radius: root.style.radiusXs
            color: eyeHover.hovered ? root.style.controlHover : Qt.alpha(root.style.controlHover, 0)
            Behavior on color { ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic } }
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

    // Clear button (search modifier)
    Item {
        id: clearBtn

        visible: root.clearable && !root.password && editor.text.length > 0
        x: root.width - 36
        anchors.verticalCenter: parent.verticalCenter
        width: 28
        height: 28
        z: 2

        Rectangle {
            anchors.fill: parent
            radius: root.style.radiusXs
            color: clearHover.hovered ? root.style.controlHover : Qt.alpha(root.style.controlHover, 0)
            Behavior on color { ColorAnimation { duration: root.style.controlDuration; easing.type: Easing.OutCubic } }
        }

        PondIcon {
            anchors.centerIn: parent
            style: root.style
            size: 16
            source: Qt.resolvedUrl("assets/wifi/close.svg")
            tintColor: root.style.text
            opacity: clearHover.hovered ? 1.0 : 0.65
        }

        HoverHandler {
            id: clearHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: {
                editor.text = ""
                root.cleared()
            }
        }
    }
}

import QtQuick

// Monospace command / snippet box with an optional Copy button.
Rectangle {
    id: root

    property string text
    property bool copyable: true
    property bool copied: false

    implicitHeight: Math.max(edit.implicitHeight + 16, copyButton.visible ? copyButton.height + 10 : 0)
    radius: 6
    color: theme.sunken
    border.width: 1
    border.color: theme.border

    TextEdit {
        id: edit
        anchors.left: parent.left
        anchors.right: copyButton.visible ? copyButton.left : parent.right
        anchors.leftMargin: 10
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        readOnly: true
        selectByMouse: true
        wrapMode: TextEdit.Wrap
        textFormat: TextEdit.PlainText
        color: theme.text
        selectionColor: theme.accent
        selectedTextColor: theme.accentText
        font.family: theme.monoFamily
        font.pixelSize: theme.fontCode
        activeFocusOnPress: false
    }

    Button {
        id: copyButton
        visible: root.copyable
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 5
        small: true
        kind: "ghost"
        text: root.copied ? qsTr("Copied") : qsTr("Copy")
        onClicked: {
            platform.copyText(root.text.replace(/^\$ /gm, ""))
            root.copied = true
            resetTimer.restart()
        }
    }

    Timer {
        id: resetTimer
        interval: 1400
        onTriggered: root.copied = false
    }
}

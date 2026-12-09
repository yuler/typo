import QtQuick
import QtQuick.Controls.Basic as C

// Multi-line, scrolling input with the same chrome as TextField.
Rectangle {
    id: root

    property alias text: area.text
    property alias placeholderText: area.placeholderText
    property alias readOnly: area.readOnly
    property alias area: area
    property bool mono: false
    signal edited()

    function focusEnd() {
        area.forceActiveFocus()
        area.cursorPosition = area.length
    }

    radius: 6
    color: theme.dark ? theme.sunken : theme.surface
    border.width: area.activeFocus ? 2 : 1
    border.color: area.activeFocus ? theme.focus : theme.borderStrong
    Behavior on border.color { ColorAnimation { duration: theme.motion } }

    C.ScrollView {
        id: scroll
        anchors.fill: parent
        anchors.margins: 2
        clip: true

        C.TextArea {
            id: area
            wrapMode: TextEdit.Wrap
            selectByMouse: true
            color: theme.text
            placeholderTextColor: theme.faint
            selectionColor: theme.accent
            selectedTextColor: theme.accentText
            font.family: root.mono ? theme.monoFamily : theme.uiFamily
            font.pixelSize: root.mono ? theme.fontCode : theme.fontSm
            leftPadding: 10
            rightPadding: 10
            topPadding: 8
            bottomPadding: 8
            background: null
            onTextChanged: if (activeFocus) root.edited()
            Keys.onEscapePressed: function(event) {
                event.accepted = true
                for (var p = root.parent; p; p = p.parent) {
                    if (p.objectName === "page") {
                        p.forceActiveFocus()
                        return
                    }
                }
                area.focus = false
            }
        }
    }
}

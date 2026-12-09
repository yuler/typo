import QtQuick
import QtQuick.Controls.Basic as C

// Single-line input. Esc leaves the field (focus returns to the page) instead
// of closing the window.
C.TextField {
    id: control

    property bool mono: false
    property string prefix

    implicitHeight: Math.round(theme.fontMd * 2.3)
    leftPadding: prefixLabel.visible ? prefixLabel.width + 16 : 10
    rightPadding: 10
    topPadding: 0
    bottomPadding: 0
    verticalAlignment: TextInput.AlignVCenter
    color: theme.text
    placeholderTextColor: theme.faint
    selectionColor: theme.accent
    selectedTextColor: theme.accentText
    selectByMouse: true
    font.family: mono ? theme.monoFamily : theme.uiFamily
    font.pixelSize: mono ? theme.fontCode : theme.fontSm

    Keys.onEscapePressed: function(event) {
        event.accepted = true
        for (var p = control.parent; p; p = p.parent) {
            if (p.objectName === "page") {
                p.forceActiveFocus()
                return
            }
        }
        control.focus = false
    }

    background: Rectangle {
        radius: 6
        color: theme.dark ? theme.sunken : theme.surface
        border.width: control.activeFocus ? 2 : 1
        border.color: control.activeFocus ? theme.focus : theme.borderStrong
        Behavior on border.color { ColorAnimation { duration: theme.motion } }

        Label {
            id: prefixLabel
            visible: control.prefix !== ""
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            text: control.prefix
            mono: true
            tone: "faint"
        }
    }
}

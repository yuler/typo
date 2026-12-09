import QtQuick
import QtQuick.Controls.Basic as C

// Square glyph button (window close, small actions).
C.AbstractButton {
    id: control

    property string glyph
    property string tooltip
    property bool destructive: false

    implicitWidth: Math.round(theme.fontMd * 2)
    implicitHeight: implicitWidth
    hoverEnabled: true
    focusPolicy: Qt.TabFocus

    contentItem: Label {
        text: control.glyph
        horizontalAlignment: Text.AlignHCenter
        tone: control.hovered ? "text" : "muted"
        font.pixelSize: theme.fontMd
    }

    background: Rectangle {
        radius: 6
        color: control.down ? theme.border
             : control.hovered ? (control.destructive ? Qt.rgba(theme.danger.r, theme.danger.g, theme.danger.b, 0.18) : theme.hover)
             : "transparent"
        Behavior on color { ColorAnimation { duration: theme.motion } }

        FocusRing {
            shown: control.visualFocus
            baseRadius: 6
        }
    }

    C.ToolTip.visible: hovered && tooltip !== ""
    C.ToolTip.text: tooltip
    C.ToolTip.delay: 600
}

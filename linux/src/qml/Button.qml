import QtQuick
import QtQuick.Controls.Basic as C

// Text button. kind: outline | primary | ghost | danger | success. Primary is the
// inverted neutral, keeping the accent for focus and selection only.
C.AbstractButton {
    id: control

    property string kind: "outline"
    property bool small: false

    implicitHeight: Math.round((small ? theme.fontSm : theme.fontMd) * (small ? 2.0 : 2.25))
    implicitWidth: Math.max(implicitHeight, contentItem.implicitWidth + leftPadding + rightPadding)
    leftPadding: small ? 9 : 13
    rightPadding: small ? 9 : 13
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1 : 0.45

    contentItem: Label {
        text: control.text
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: control.small ? theme.fontXs + 1 : theme.fontSm
        font.weight: Font.Medium
        color: control.kind === "primary" ? theme.bg
             : control.kind === "danger" ? theme.danger
             : control.kind === "success" ? theme.ok
             : theme.text
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: 6
        color: control.kind === "primary"
               ? (control.down ? Qt.darker(theme.text, 1.25) : control.hovered ? Qt.lighter(theme.text, theme.dark ? 0.9 : 1.6) : theme.text)
               : control.down ? theme.border
               : control.hovered ? theme.hover
               : control.kind === "outline" ? (theme.dark ? theme.surface : theme.surface) : "transparent"
        border.width: control.kind === "outline" || control.kind === "danger" || control.kind === "success" ? 1 : 0
        border.color: control.kind === "danger" ? Qt.rgba(theme.danger.r, theme.danger.g, theme.danger.b, 0.5)
                    : control.kind === "success" ? Qt.rgba(theme.ok.r, theme.ok.g, theme.ok.b, 0.5)
                    : theme.borderStrong
        Behavior on color { ColorAnimation { duration: theme.motion } }

        FocusRing {
            shown: control.visualFocus
            baseRadius: 6
        }
    }

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}

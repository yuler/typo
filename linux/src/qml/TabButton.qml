import QtQuick
import QtQuick.Controls.Basic as C

// Header tab: dim number prefix, label, accent underline when current.
C.AbstractButton {
    id: control

    property int number
    property bool current: false

    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    leftPadding: 10
    rightPadding: 11
    topPadding: 5
    bottomPadding: 5

    contentItem: Row {
        spacing: 6
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: control.number
            mono: true
            tone: "faint"
            font.pixelSize: theme.fontXs
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: control.text
            tone: control.current || control.hovered ? "text" : "muted"
            font.pixelSize: theme.fontSm + 1
            font.weight: control.current ? Font.DemiBold : Font.Normal
        }
    }

    background: Rectangle {
        radius: 6
        color: control.current ? theme.accentSoft : control.hovered ? theme.hover : "transparent"
        Behavior on color { ColorAnimation { duration: theme.motion } }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            height: 2
            radius: 1
            color: theme.accent
            visible: control.current
        }
    }
}

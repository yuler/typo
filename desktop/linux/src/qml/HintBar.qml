import QtQuick
import QtQuick.Layouts

// Footer key hints; transient messages show on the right.
Rectangle {
    id: root

    property string text
    property string message

    Layout.fillWidth: true
    implicitHeight: Math.round(theme.fontXs * 2.6)
    color: theme.sunken

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 1
        color: theme.border
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 12

        Label {
            Layout.fillWidth: true
            text: root.text
            mono: true
            tone: "muted"
            font.pixelSize: theme.fontXs
            elide: Text.ElideRight
        }
        Label {
            text: root.message
            visible: root.message !== ""
            mono: true
            tone: "accent"
            font.pixelSize: theme.fontXs
        }
    }
}

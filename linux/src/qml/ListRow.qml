import QtQuick
import QtQuick.Layouts

// List row: optional time column, optional key tag, one-line text.
Rectangle {
    id: root

    property bool selected: false
    property string time
    property int timeWidth: Math.round(theme.fontCode * 3)
    property string tag
    property bool tagPlain: false
    property string text
    property string textTone: "text"
    signal clicked()
    signal doubleClicked()

    implicitHeight: Math.round(theme.fontMd * 2.35)
    radius: 6
    color: selected ? theme.accentSoft : mouse.containsMouse ? theme.hover : "transparent"
    Behavior on color { ColorAnimation { duration: theme.motion } }

    Rectangle {
        width: 2
        radius: 1
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 5
        anchors.bottomMargin: 5
        color: theme.accent
        visible: root.selected
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 8
        spacing: 8

        Label {
            visible: root.time !== ""
            Layout.preferredWidth: root.timeWidth
            text: root.time
            mono: true
            tone: "faint"
            font.pixelSize: theme.fontXs
        }
        Tag {
            visible: root.tag !== ""
            text: root.tag
            plain: root.tagPlain
            Layout.maximumWidth: 110
        }
        Label {
            Layout.fillWidth: true
            text: root.text
            tone: root.textTone
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: theme.fontSm
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
        onDoubleClicked: root.doubleClicked()
    }
}

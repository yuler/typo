import QtQuick
import QtQuick.Layouts

// Title + description on the left, control on the right. `current` marks the
// keyboard cursor (j/k in Settings); `activated` is Space/Enter on that row.
Item {
    id: root

    property string title
    property string description
    property bool descriptionMono: false
    property bool divider: true
    property bool current: false
    default property alias control: slot.data
    signal activated()

    Layout.fillWidth: true
    implicitHeight: Math.max(Math.round(theme.fontMd * 3.1), layout.implicitHeight + 18)

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: -8
        anchors.rightMargin: -8
        anchors.topMargin: 3
        anchors.bottomMargin: 3
        radius: 6
        color: theme.accentSoft
        opacity: root.current ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: theme.motion } }

        Rectangle {
            width: 2
            radius: 1
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            color: theme.accent
        }
    }

    RowLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 16

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 2

            Label {
                Layout.fillWidth: true
                text: root.title
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            Label {
                Layout.fillWidth: true
                visible: root.description !== ""
                text: root.description
                tone: "muted"
                mono: root.descriptionMono
                font.pixelSize: root.descriptionMono ? theme.fontXs + 1 : theme.fontSm
                wrapMode: Text.Wrap
            }
        }

        Row {
            id: slot
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: 8
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: theme.border
        visible: root.divider
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: root.activated()
    }
}

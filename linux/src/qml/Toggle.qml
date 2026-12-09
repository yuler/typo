import QtQuick

// On/off switch. Emits `toggled(next)`; the owner writes the setting and the
// `checked` binding follows the model.
Item {
    id: root

    property bool checked: false
    signal toggled(bool checked)

    function toggle() {
        root.toggled(!root.checked)
    }

    implicitWidth: 34
    implicitHeight: 20
    activeFocusOnTab: true
    Keys.onSpacePressed: toggle()

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? theme.accent : theme.borderStrong
        Behavior on color { ColorAnimation { duration: theme.motion } }

        Rectangle {
            width: parent.height - 4
            height: width
            radius: width / 2
            y: 2
            x: root.checked ? parent.width - width - 2 : 2
            color: "#ffffff"
            Behavior on x { NumberAnimation { duration: theme.motion; easing.type: Easing.OutCubic } }
        }
    }

    FocusRing {
        shown: root.activeFocus
        baseRadius: track.radius
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }
}

import QtQuick

// Segmented control (filter chips, small enums). options: [{value, label}].
Rectangle {
    id: root

    property var options: []
    property string value
    property bool small: false
    signal activated(string value)

    function indexOfValue(v) {
        for (var i = 0; i < options.length; ++i)
            if (options[i].value === v)
                return i
        return -1
    }
    function next() {
        if (options.length === 0)
            return
        var i = indexOfValue(value)
        activated(options[(i + 1) % options.length].value)
    }

    implicitHeight: Math.round((small ? theme.fontSm : theme.fontMd) * 2.1)
    implicitWidth: row.implicitWidth + 4
    radius: 7
    color: theme.sunken
    border.width: 1
    border.color: theme.border
    activeFocusOnTab: true
    Keys.onSpacePressed: next()
    Keys.onRightPressed: next()

    Row {
        id: row
        anchors.fill: parent
        anchors.margins: 2
        spacing: 2

        Repeater {
            model: root.options
            Rectangle {
                readonly property bool on: modelData.value === root.value
                height: row.height
                width: chipLabel.implicitWidth + (root.small ? 16 : 22)
                radius: 5
                color: on ? (theme.dark ? theme.raised : theme.surface) : chipMouse.containsMouse ? theme.hover : "transparent"
                border.width: on ? 1 : 0
                border.color: theme.borderStrong
                Behavior on color { ColorAnimation { duration: theme.motion } }

                Label {
                    id: chipLabel
                    anchors.centerIn: parent
                    text: modelData.label
                    tone: parent.on ? "text" : "muted"
                    font.pixelSize: root.small ? theme.fontXs : theme.fontSm
                    font.weight: parent.on ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activated(modelData.value)
                }
            }
        }
    }

    FocusRing {
        shown: root.activeFocus
        baseRadius: root.radius
    }
}

import QtQuick

// 2px accent ring drawn just outside its parent while `shown`.
Rectangle {
    property bool shown: false
    property real baseRadius: 6

    anchors.fill: parent
    anchors.margins: -3
    radius: baseRadius + 3
    color: "transparent"
    border.width: 2
    border.color: theme.focus
    visible: shown
}

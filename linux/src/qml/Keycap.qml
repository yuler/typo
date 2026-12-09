import QtQuick

// One key ("Ctrl", "X") drawn as a physical keycap.
Rectangle {
    id: root

    property string text
    property bool small: false

    implicitHeight: Math.round((small ? theme.fontSm : theme.fontMd) * 1.8)
    implicitWidth: Math.max(implicitHeight, label.implicitWidth + (small ? 10 : 14))
    radius: small ? 4 : 6
    color: theme.bg
    border.width: 1
    border.color: theme.borderStrong

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 1
        height: 2
        radius: 1
        color: theme.borderStrong
        opacity: 0.7
    }

    Label {
        id: label
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -1
        text: root.text
        mono: true
        font.pixelSize: root.small ? theme.fontXs : theme.fontSm
        font.weight: Font.DemiBold
    }
}

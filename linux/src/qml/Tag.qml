import QtQuick

// Pill tag: accent-tinted for slash keys, neutral when `plain`.
Rectangle {
    id: root

    property string text
    property bool plain: false
    property bool mono: !plain

    implicitHeight: Math.round(theme.fontSm * 1.75)
    implicitWidth: label.implicitWidth + Math.round(implicitHeight * 0.8)
    radius: height / 2
    color: plain ? theme.sunken : theme.accentSoft
    border.width: plain ? 1 : 0
    border.color: theme.border

    Label {
        id: label
        anchors.centerIn: parent
        text: root.text
        mono: root.mono
        tone: root.plain ? "muted" : "accent"
        font.pixelSize: theme.fontXs
        font.weight: root.plain ? Font.Medium : Font.DemiBold
    }
}

import QtQuick
import QtQuick.Layouts

// Inline notice with an optional action. tone: info | warn | danger
Rectangle {
    id: root

    property string tone: "info"
    property string title
    property string text
    property string actionText
    signal action()

    readonly property color toneColor: tone === "danger" ? theme.danger : tone === "warn" ? theme.warn : theme.accent

    Layout.fillWidth: true
    implicitHeight: layout.implicitHeight + 24
    radius: 8
    color: Qt.rgba(toneColor.r, toneColor.g, toneColor.b, theme.dark ? 0.10 : 0.07)
    border.width: 1
    border.color: Qt.rgba(toneColor.r, toneColor.g, toneColor.b, 0.35)

    RowLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        spacing: 12

        Rectangle {
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: Math.round(theme.fontMd * 0.4)
            width: 8
            height: 8
            radius: 4
            color: root.toneColor
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label {
                Layout.fillWidth: true
                text: root.title
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            Label {
                Layout.fillWidth: true
                visible: root.text !== ""
                text: root.text
                tone: "muted"
                font.pixelSize: theme.fontSm
                wrapMode: Text.Wrap
            }
        }
        Button {
            visible: root.actionText !== ""
            text: root.actionText
            kind: "primary"
            small: true
            onClicked: root.action()
        }
    }
}

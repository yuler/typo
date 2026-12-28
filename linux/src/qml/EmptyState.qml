import QtQuick
import QtQuick.Layouts

// Centered empty / error state with an optional action and extra content.
Item {
    id: root

    property string title
    property string text
    property string actionText
    property string secondaryText
    property bool busy: false
    default property alias extra: extraColumn.data
    signal action()
    signal secondary()

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(root.width - 48, 460)
        spacing: 10

        Spinner {
            visible: root.busy
            Layout.alignment: Qt.AlignHCenter
        }
        Label {
            Layout.fillWidth: true
            visible: root.title !== ""
            text: root.title
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: theme.fontLg
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
        }
        Label {
            Layout.fillWidth: true
            visible: root.text !== ""
            text: root.text
            horizontalAlignment: Text.AlignHCenter
            tone: "muted"
            font.pixelSize: theme.fontSm
            wrapMode: Text.Wrap
            lineHeight: 1.2
        }
        ColumnLayout {
            id: extraColumn
            Layout.fillWidth: true
            Layout.topMargin: children.length > 0 ? 6 : 0
            spacing: 6
        }
        Row {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 6
            spacing: 8
            visible: root.actionText !== "" || root.secondaryText !== ""
            Button {
                visible: root.secondaryText !== ""
                text: root.secondaryText
                onClicked: root.secondary()
            }
            Button {
                visible: root.actionText !== ""
                text: root.actionText
                kind: "primary"
                onClicked: root.action()
            }
        }
    }
}

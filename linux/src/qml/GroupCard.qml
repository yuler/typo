import QtQuick
import QtQuick.Layouts

// Grouped settings card; FormRows inside draw their own hairline dividers.
Rectangle {
    id: root

    default property alias content: column.data
    property int padding: 14
    property int verticalPadding: 0

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight + verticalPadding * 2
    radius: 8
    color: theme.surface
    border.width: 1
    border.color: theme.border

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        anchors.topMargin: root.verticalPadding
        spacing: 0
    }
}

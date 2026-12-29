import QtQuick
import QtQuick.Layouts

// "?" overlay listing every key binding.
Rectangle {
    id: root

    signal closed()

    readonly property var groups: [
        { title: qsTr("Everywhere"), keys: [
            ["1 2 3 4 5", qsTr("Switch tab")],
            ["?", qsTr("Show or hide this help")],
            ["q  Esc", qsTr("Close the window")],
            ["Esc", qsTr("Leave a text field")] ] },
        { title: qsTr("Lists"), keys: [
            ["j  k", qsTr("Move down / up")],
            ["g  G", qsTr("First / last item")],
            ["↵", qsTr("Open the selected item")] ] },
        { title: qsTr("History"), keys: [
            ["/", qsTr("Search loaded items")],
            ["Tab", qsTr("Cycle all / today / week / month")],
            ["y", qsTr("Copy the result")],
            ["d d", qsTr("Delete the record")] ] },
        { title: qsTr("Flashcards"), keys: [
            ["Space", qsTr("Flip the card")],
            ["a  m  d", qsTr("Again / mastered / dismiss")],
            ["Tab", qsTr("Cycle languages")],
            ["r", qsTr("Reload today's cards")] ] },
        { title: qsTr("Prompts"), keys: [
            ["n", qsTr("New prompt")],
            ["e", qsTr("Edit the instruction")],
            ["o", qsTr("Open settings.json in $EDITOR")],
            ["Ctrl S", qsTr("Save")],
            ["d d", qsTr("Delete the prompt")] ] },
        { title: qsTr("Settings"), keys: [
            ["j  k", qsTr("Move between rows")],
            ["Space", qsTr("Toggle or cycle the row")] ] }
    ]

    color: Qt.rgba(0, 0, 0, theme.dark ? 0.55 : 0.28)
    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: theme.motion } }

    MouseArea {
        anchors.fill: parent
        onClicked: root.closed()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 64, 760)
        height: Math.min(parent.height - 64, content.implicitHeight + 40)
        radius: 10
        color: theme.surface
        border.width: 1
        border.color: theme.borderStrong
        clip: true

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: qsTr("Keyboard")
                    font.pixelSize: theme.fontLg
                    font.weight: Font.DemiBold
                }
                Item { Layout.fillWidth: true }
                Label {
                    text: qsTr("? or Esc to close")
                    mono: true
                    tone: "faint"
                    font.pixelSize: theme.fontXs
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 28
                rowSpacing: 14

                Repeater {
                    model: root.groups
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignTop
                        Layout.preferredWidth: 1
                        spacing: 6
                        Caption { text: modelData.title }
                        Repeater {
                            model: modelData.keys
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                KeyCombo {
                                    Layout.preferredWidth: Math.max(implicitWidth, Math.round(theme.fontMd * 5.5))
                                    keys: modelData[0].split(/\s+/)
                                    small: true
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: modelData[1]
                                    tone: "muted"
                                    font.pixelSize: theme.fontSm
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

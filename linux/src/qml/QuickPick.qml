import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Window {
    id: win
    width: 380
    height: 440
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
    color: "transparent"
    visible: app.quickPickState !== "hidden"
    title: "Typo Quick Pick"

    Material.theme: theme.darkMode ? Material.Dark : Material.Light
    Material.accent: Material.Blue

    onVisibleChanged: {
        if (visible) {
            raise()
            requestActivate()
            searchField.forceActiveFocus()
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: theme.darkMode ? Qt.rgba(0.11, 0.11, 0.13, 0.97) : Qt.rgba(0.99, 0.99, 1, 0.98)
        border.color: theme.darkMode ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            Label {
                text: app.quickPickSelection.trim().length ? app.quickPickSelection : qsTr("No selection")
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
                opacity: 0.75
                Layout.fillWidth: true
                font.pixelSize: 12 * theme.textScale
            }

            TextField {
                id: searchField
                Layout.fillWidth: true
                placeholderText: qsTr("Search slash prompts")
                text: app.quickPickQuery
                onTextChanged: app.quickPickQuery = text
                Keys.onDownPressed: app.quickPickIndex = Math.min(app.quickPickIndex + 1, Math.max(0, list.count - 1))
                Keys.onUpPressed: app.quickPickIndex = Math.max(app.quickPickIndex - 1, 0)
                Keys.onReturnPressed: app.confirmQuickPick()
                Keys.onEscapePressed: app.hideQuickPick()
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: app.quickPickPrompts
                currentIndex: app.quickPickIndex
                delegate: ItemDelegate {
                    width: ListView.view.width
                    highlighted: index === list.currentIndex
                    text: modelData.key + " — " + modelData.value
                    onClicked: {
                        app.quickPickIndex = index
                        app.confirmQuickPick()
                    }
                }
                visible: app.quickPickState === "search"
            }

            Label {
                visible: app.quickPickState === "processing"
                text: qsTr("Processing…")
                Layout.fillWidth: true
            }

            ScrollView {
                visible: app.quickPickState === "result"
                Layout.fillWidth: true
                Layout.fillHeight: true
                TextArea {
                    width: parent.width
                    wrapMode: TextEdit.Wrap
                    readOnly: true
                    text: app.quickPickResult
                    color: theme.darkMode ? "#f2f2f2" : "#1c1c1c"
                }
            }

            Label {
                visible: app.quickPickState === "error"
                text: app.quickPickError || qsTr("Something went wrong")
                color: "#e35d6a"
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                visible: app.quickPickState === "result"
                Button {
                    text: qsTr("Insert")
                    highlighted: true
                    onClicked: app.insertQuickPickResult()
                }
                Button {
                    text: qsTr("Copy")
                    onClicked: app.copyQuickPickResult()
                }
                Item { Layout.fillWidth: true }
                Button {
                    text: qsTr("Close")
                    onClicked: app.hideQuickPick()
                }
            }
        }
    }
}

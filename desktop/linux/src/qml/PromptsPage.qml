import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

FocusScope {
    id: page

    objectName: "page"
    readonly property string pathLabel: settings.displayPath
    readonly property string hints: qsTr("j/k move · n new · e edit · o open in $EDITOR · dd delete · ctrl+s save · esc cancel · file edits reload live")
    property Component headerActions: Component {
        Row {
            spacing: 8
            Button {
                small: true
                text: qsTr("Open in $EDITOR")
                onClicked: page.openEditor()
            }
            Button {
                small: true
                kind: "primary"
                text: qsTr("＋ New")
                onClicked: page.startNew()
            }
        }
    }

    // -1 is the default prompt, 0…n-1 the slash prompts.
    property int current: -1
    property bool creating: false
    property bool pendingDelete: false
    readonly property bool isDefault: current < 0 && !creating
    readonly property var source: creating ? ({ key: "", aliasText: "", value: "" })
                                  : isDefault ? ({ key: "", aliasText: "", value: settings.defaultPrompt })
                                  : settings.slashPrompts && prompts.count >= 0 ? prompts.get(current) : ({})
    readonly property string target: creating || isDefault ? "" : (source.key || "")
    readonly property bool dirty: keyField.text !== (source.key || "")
                                  || aliasField.text !== (source.aliasText || "")
                                  || instruction.text !== (source.value || "")

    function load() {
        keyField.text = source.key || ""
        aliasField.text = source.aliasText || ""
        instruction.text = source.value || ""
    }
    function select(index) {
        creating = false
        current = Math.max(-1, Math.min(prompts.count - 1, index))
        load()
        page.forceActiveFocus()
    }
    function startNew() {
        creating = true
        load()
        keyField.text = "/"
        keyField.forceActiveFocus()
        keyField.cursorPosition = 1
    }
    function cancel() {
        if (creating) {
            creating = false
            load()
        } else {
            load()
        }
        page.forceActiveFocus()
    }
    function save() {
        if (!dirty && !creating)
            return
        if (isDefault)
            prompts.saveDefault(instruction.text)
        else
            prompts.save(target, keyField.text, aliasField.text, instruction.text)
    }
    function openEditor() {
        if (!platform.openInEditor(settings.settingsPath))
            window.toast(qsTr("Couldn't open an editor"))
    }

    onSourceChanged: if (!dirty || !activeFocusInEditor()) load()
    function activeFocusInEditor() {
        return keyField.activeFocus || aliasField.activeFocus || instruction.area.activeFocus
    }

    Keys.onPressed: function(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return
        var handled = true
        if (event.text === "j" || event.key === Qt.Key_Down)
            select(current + 1)
        else if (event.text === "k" || event.key === Qt.Key_Up)
            select(current - 1)
        else if (event.text === "g")
            select(-1)
        else if (event.text === "G")
            select(prompts.count - 1)
        else if (event.text === "n")
            startNew()
        else if (event.text === "e" || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            instruction.focusEnd()
        else if (event.text === "o")
            openEditor()
        else if (event.text === "d" && !isDefault && !creating) {
            if (pendingDelete) {
                pendingDelete = false
                prompts.remove(target)
            } else {
                pendingDelete = true
                deleteTimer.restart()
                window.toast(qsTr("Press d again to delete %1").arg(target))
            }
        } else if (event.key === Qt.Key_Escape && (dirty || creating))
            cancel()
        else
            handled = false
        event.accepted = handled
    }

    Shortcut {
        sequence: "Ctrl+S"
        enabled: window.currentTab === 2
        onActivated: page.save()
    }

    Timer {
        id: deleteTimer
        interval: 900
        onTriggered: page.pendingDelete = false
    }

    Connections {
        target: prompts
        function onSaved(key) {
            page.creating = false
            window.toast(qsTr("Saved"))
            if (key !== "")
                selectAfterReload.key = key
            page.forceActiveFocus()
        }
        function onRemoved(key) {
            window.toast(qsTr("Deleted %1").arg(key))
            page.select(Math.min(page.current, prompts.count - 2))
        }
        function onCountChanged() { selectAfterReload.apply() }
    }
    QtObject {
        id: selectAfterReload
        property string key
        function apply() {
            if (key === "")
                return
            var i = prompts.indexOfKey(key)
            if (i >= 0) {
                key = ""
                page.select(i)
            }
        }
    }
    Connections {
        target: settings
        function onChanged() {
            selectAfterReload.apply()
            if (page.current >= prompts.count)
                page.select(prompts.count - 1)
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // Left: default + slash prompt list.
        Rectangle {
            Layout.preferredWidth: Math.round(theme.fontMd * 19)
            Layout.fillHeight: true
            color: "transparent"

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: theme.border
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 11
                anchors.topMargin: 6
                spacing: 1

                Caption {
                    text: qsTr("Default")
                    leftPadding: 10
                    topPadding: 8
                    bottomPadding: 4
                }
                ListRow {
                    Layout.fillWidth: true
                    selected: page.isDefault
                    time: "—"
                    timeWidth: Math.round(theme.fontCode * 1.2)
                    text: qsTr("Default prompt")
                    onClicked: page.select(-1)
                }
                Caption {
                    text: qsTr("Slash · %1").arg(prompts.count)
                    leftPadding: 10
                    topPadding: 14
                    bottomPadding: 4
                }
                ListRow {
                    Layout.fillWidth: true
                    visible: page.creating
                    selected: true
                    tag: keyField.text.length > 1 ? keyField.text : "/new"
                    text: qsTr("New prompt")
                    textTone: "muted"
                }
                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: prompts
                    spacing: 1
                    boundsBehavior: Flickable.StopAtBounds
                    currentIndex: page.creating ? -1 : page.current
                    C.ScrollBar.vertical: C.ScrollBar { policy: C.ScrollBar.AsNeeded }
                    delegate: ListRow {
                        width: ListView.view.width
                        selected: !page.creating && index === page.current
                        tag: model.key
                        text: model.summary
                        textTone: "muted"
                        onClicked: page.select(index)
                    }
                    footer: Label {
                        width: ListView.view ? ListView.view.width : 0
                        visible: prompts.count === 0 && !page.creating
                        height: visible ? implicitHeight + 20 : 0
                        leftPadding: 10
                        topPadding: 8
                        text: qsTr("No slash prompts yet — press n to add one.")
                        wrapMode: Text.Wrap
                        tone: "faint"
                        font.pixelSize: theme.fontSm
                    }
                }
            }
        }

        // Right: editor.
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
            Layout.topMargin: 16
            Layout.bottomMargin: 16
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                visible: !page.isDefault
                spacing: 12

                ColumnLayout {
                    spacing: 6
                    Caption { text: qsTr("Key") }
                    TextField {
                        id: keyField
                        Layout.preferredWidth: Math.round(theme.fontMd * 9)
                        mono: true
                        placeholderText: "/fix"
                        KeyNavigation.tab: aliasField
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Caption { text: qsTr("Aliases") }
                    TextField {
                        id: aliasField
                        Layout.fillWidth: true
                        mono: true
                        placeholderText: qsTr("/f, /fx — comma separated")
                        KeyNavigation.tab: instruction.area
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: page.isDefault ? 0 : 8
                Caption { text: page.isDefault ? qsTr("Default prompt") : qsTr("Instruction") }
                Item { Layout.fillWidth: true }
                Label {
                    visible: page.isDefault
                    text: qsTr("used when the text has no slash command")
                    tone: "faint"
                    font.pixelSize: theme.fontXs
                }
            }
            TextArea {
                id: instruction
                Layout.fillWidth: true
                Layout.fillHeight: true
                placeholderText: page.isDefault ? qsTr("You are a writing assistant…") : qsTr("What should this prompt do with the selected text?")
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 8
                spacing: 8
                Caption { text: "CLI" }
                Item { Layout.fillWidth: true }
                Spinner { visible: prompts.busy }
                Button {
                    small: true
                    kind: "ghost"
                    visible: page.dirty || page.creating
                    text: qsTr("Cancel")
                    onClicked: page.cancel()
                }
                Button {
                    small: true
                    kind: "primary"
                    enabled: (page.dirty || page.creating) && !prompts.busy
                    text: qsTr("Save  Ctrl S")
                    onClicked: page.save()
                }
            }
            CodeLine {
                Layout.fillWidth: true
                text: prompts.cliPreview(page.target, keyField.text, aliasField.text, instruction.text, page.isDefault)
            }
        }
    }
}

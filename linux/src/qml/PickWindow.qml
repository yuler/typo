import QtQuick
import QtQuick.Layouts
import QtQuick.Window

// `typo-gui --pick`: dmenu-protocol prompt picker. The only window with a shadow.
Window {
    id: window

    readonly property int panelWidth: 420
    readonly property int shadowMargin: 28
    readonly property int rowHeight: Math.round(theme.fontMd * 2.35)
    readonly property int maxRows: 7
    readonly property bool hasTyped: pick.query.trim() !== ""
    readonly property int total: pick.results.length + (hasTyped ? 1 : 0)
    property int selected: 0
    property bool wasActive: false

    function move(delta) {
        if (total === 0)
            return
        selected = (selected + delta + total) % total
        if (selected < pick.results.length)
            results.positionViewAtIndex(selected, ListView.Contain)
    }

    readonly property int windowWidth: panelWidth + shadowMargin * 2
    readonly property int windowHeight: panel.height + shadowMargin * 2

    width: windowWidth
    height: windowHeight
    minimumWidth: windowWidth
    maximumWidth: windowWidth
    minimumHeight: windowHeight
    maximumHeight: windowHeight
    x: Screen.width > 0 ? Math.round((Screen.width - width) / 2) : 0
    y: Screen.height > 0 ? Math.round(Screen.height * 0.26) : 0
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    title: qsTr("Typo Quick Pick")

    onActiveChanged: {
        if (active)
            wasActive = true
        else if (wasActive)
            pick.cancel()
    }

    Connections {
        target: pick
        function onQueryChanged() { window.selected = 0 }
    }

    // Soft shadow built from stacked translucent outlines (no effects module needed).
    Repeater {
        model: 10
        Rectangle {
            readonly property int spread: index + 1
            x: panel.x - spread
            y: panel.y - spread + 6
            width: panel.width + spread * 2
            height: panel.height + spread * 2
            radius: panel.radius + spread
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(0, 0, 0, (theme.dark ? 0.09 : 0.035) * (1 - index / 10))
        }
    }

    Rectangle {
        id: panel
        x: window.shadowMargin
        y: window.shadowMargin
        width: window.panelWidth
        height: column.implicitHeight
        radius: 10
        color: theme.bg
        border.width: 1
        border.color: theme.borderStrong
        clip: true

        ColumnLayout {
            id: column
            width: parent.width
            spacing: 0

            // Input
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(theme.fontMd * 3.4)
                Layout.leftMargin: 16
                Layout.rightMargin: 12
                spacing: 10

                Label {
                    text: "›"
                    mono: true
                    tone: "faint"
                    font.pixelSize: theme.fontLg + 2
                }
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    TextInput {
                        id: input
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        focus: true
                        text: pick.query
                        onTextChanged: pick.query = text
                        color: theme.text
                        selectionColor: theme.accent
                        selectedTextColor: theme.accentText
                        selectByMouse: true
                        clip: true
                        font.family: theme.monoFamily
                        font.pixelSize: theme.fontLg
                        cursorDelegate: Rectangle {
                            width: 2
                            color: theme.accent
                        }

                        Keys.onPressed: function(event) {
                            var ctrl = event.modifiers & Qt.ControlModifier
                            if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && event.key === Qt.Key_J)) {
                                window.move(1)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && event.key === Qt.Key_K)) {
                                window.move(-1)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                pick.accept(window.selected)
                                event.accepted = true
                            } else if (event.key === Qt.Key_Escape) {
                                pick.cancel()
                                event.accepted = true
                            }
                        }
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text === ""
                        text: qsTr("type a prompt or /key…")
                        mono: true
                        tone: "faint"
                        font.pixelSize: theme.fontLg
                    }
                }
                Tag {
                    visible: pick.label !== ""
                    text: pick.label
                    plain: true
                    mono: false
                    Layout.maximumWidth: 180
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: theme.border }

            // Rows
            ListView {
                id: results
                Layout.fillWidth: true
                Layout.topMargin: count > 0 ? 6 : 0
                Layout.preferredHeight: Math.min(count, window.maxRows) * (window.rowHeight + 2)
                interactive: count > window.maxRows
                clip: true
                spacing: 2
                model: pick.results
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    readonly property bool on: index === window.selected
                    x: 6
                    width: ListView.view.width - 12
                    height: window.rowHeight
                    radius: 6
                    color: on ? theme.accentSoft : rowMouse.containsMouse ? theme.hover : "transparent"

                    Rectangle {
                        width: 2
                        radius: 1
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6
                        color: theme.accent
                        visible: parent.on
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10
                        Tag { text: modelData.key }
                        Label {
                            Layout.fillWidth: true
                            text: modelData.instruction
                            tone: "muted"
                            font.pixelSize: theme.fontSm
                            elide: Text.ElideRight
                        }
                    }
                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: window.selected = index
                        onClicked: pick.accept(index)
                    }
                }
            }

            // "Run as typed" row
            Rectangle {
                readonly property bool on: window.selected === pick.results.length
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.topMargin: pick.results.length > 0 ? 2 : 6
                Layout.preferredHeight: window.rowHeight
                visible: window.hasTyped
                radius: 6
                color: on ? theme.accentSoft : typedMouse.containsMouse ? theme.hover : "transparent"

                Rectangle {
                    width: 2
                    radius: 1
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    color: theme.accent
                    visible: parent.on
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10
                    Tag { text: "↵"; plain: true }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Run “%1” as typed prompt").arg(pick.query.trim())
                        font.pixelSize: theme.fontSm
                        elide: Text.ElideMiddle
                    }
                }
                MouseArea {
                    id: typedMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: window.selected = pick.results.length
                    onClicked: pick.accept(pick.results.length)
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.margins: 16
                visible: pick.lineCount === 0 && !window.hasTyped
                text: qsTr("No slash prompts. Type an instruction and press ↵.")
                tone: "muted"
                font.pixelSize: theme.fontSm
                wrapMode: Text.Wrap
            }

            // Footer
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 6
                height: 1
                color: theme.border
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(theme.fontXs * 2.8)
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Label {
                    Layout.fillWidth: true
                    text: qsTr("↵ replace · esc cancel")
                    mono: true
                    tone: "faint"
                    font.pixelSize: theme.fontXs
                }
                Label {
                    text: qsTr("↑↓ move")
                    mono: true
                    tone: "faint"
                    font.pixelSize: theme.fontXs
                }
            }
        }
    }
}

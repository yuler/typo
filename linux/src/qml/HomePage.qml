import QtQuick
import QtQuick.Layouts

FocusScope {
    id: page

    objectName: "page"
    property string pathLabel: ""
    property Component headerActions: null
    readonly property string hints: qsTr("1–4 switch tab · j/k move · ↵ open in History · ? keys · q close")
    readonly property var recent: history.recent
    property int current: 0

    readonly property string providerLabel: settings.aiProvider === "typo" ? "typo-cloud"
                                          : settings.aiProvider === "ollama" ? "ollama" + (settings.ollamaModel ? " · " + settings.ollamaModel : "")
                                          : settings.aiProvider

    function move(delta) {
        if (recent.length === 0)
            return
        current = Math.max(0, Math.min(recent.length - 1, current + delta))
    }

    Keys.onPressed: function(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return
        if (event.text === "j" || event.key === Qt.Key_Down) {
            move(1)
            event.accepted = true
        } else if (event.text === "k" || event.key === Qt.Key_Up) {
            move(-1)
            event.accepted = true
        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && recent.length > 0) {
            window.openHistoryItem(recent[current].recordId)
            event.accepted = true
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.topMargin: 18
        anchors.bottomMargin: 14
        spacing: 22

        // Left: shortcuts, counts, system readiness.
        ColumnLayout {
            Layout.preferredWidth: Math.round(theme.fontMd * 24)
            Layout.maximumWidth: Math.round(theme.fontMd * 24)
            Layout.fillHeight: true
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: keysColumn.implicitHeight + 32
                radius: 8
                color: theme.surface
                border.width: 1
                border.color: theme.borderStrong

                ColumnLayout {
                    id: keysColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        KeyCombo { keys: ["Ctrl", "Shift", "X"] }
                        Item { Layout.fillWidth: true }
                        Label { text: qsTr("Refine"); font.weight: Font.DemiBold }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        KeyCombo { keys: ["Ctrl", "Shift", "/"] }
                        Item { Layout.fillWidth: true }
                        Label { text: qsTr("Quick pick"); font.weight: Font.DemiBold }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("select text in any app, then press")
                        tone: "muted"
                        font.pixelSize: theme.fontSm
                        wrapMode: Text.Wrap
                    }
                }
            }

            // Stats row: prompt count and provider.
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: statsRow.implicitHeight + 24
                radius: 8
                color: "transparent"
                border.width: 1
                border.color: theme.border

                RowLayout {
                    id: statsRow
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 0

                    ColumnLayout {
                        Layout.preferredWidth: (statsRow.width - 1) / 2
                        spacing: 2
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: prompts.count
                            font.pixelSize: theme.fontLg + 2
                            font.weight: Font.DemiBold
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: prompts.count === 1 ? qsTr("prompt") : qsTr("prompts")
                            tone: "muted"
                            font.pixelSize: theme.fontXs + 1
                        }
                    }
                    Rectangle {
                        Layout.fillHeight: true
                        width: 1
                        color: theme.border
                    }
                    ColumnLayout {
                        Layout.preferredWidth: (statsRow.width - 1) / 2
                        spacing: 4
                        Tag {
                            Layout.alignment: Qt.AlignHCenter
                            text: page.providerLabel
                            plain: true
                            mono: true
                        }
                        Label {
                            Layout.alignment: Qt.AlignHCenter
                            text: qsTr("provider")
                            tone: "muted"
                            font.pixelSize: theme.fontXs + 1
                        }
                    }
                }
            }

            // System readiness from `typo doctor`.
            Rectangle {
                Layout.fillWidth: true
                visible: doctor.loaded
                implicitHeight: systemRow.implicitHeight + 22
                radius: 8
                color: systemMouse.containsMouse ? theme.hover : "transparent"
                border.width: 1
                border.color: theme.border

                RowLayout {
                    id: systemRow
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 10

                    Label {
                        text: doctor.failingRequired > 0 ? "✗" : doctor.failingOptional > 0 ? "!" : "✓"
                        tone: doctor.failingRequired > 0 ? "danger" : doctor.failingOptional > 0 ? "warn" : "ok"
                        mono: true
                        font.weight: Font.Bold
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label {
                            Layout.fillWidth: true
                            text: doctor.failingRequired > 0
                                  ? (doctor.failingRequired === 1 ? qsTr("1 required check failing")
                                     : qsTr("%1 required checks failing").arg(doctor.failingRequired))
                                  : qsTr("Ready to refine")
                            font.pixelSize: theme.fontSm
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        Label {
                            Layout.fillWidth: true
                            text: [doctor.desktop, doctor.session, doctor.distroName].filter(function(s) { return s }).join(" · ")
                            tone: "faint"
                            mono: true
                            font.pixelSize: theme.fontXs
                            elide: Text.ElideRight
                        }
                    }
                    Label {
                        text: qsTr("System ›")
                        tone: "muted"
                        font.pixelSize: theme.fontXs + 1
                    }
                }
                MouseArea {
                    id: systemMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        window.currentTab = 3
                        window.scrollSettings(1)
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }

        // Right: recent history.
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 2

            Banner {
                visible: auth.known && !auth.loggedIn && settings.aiProvider === "typo"
                Layout.bottomMargin: 10
                title: qsTr("You're signed out")
                text: qsTr("Sign in to Typo Cloud to refine text and see your history.")
                actionText: qsTr("Sign in")
                onAction: {
                    window.currentTab = 3
                    auth.login()
                }
            }

            Caption {
                text: qsTr("Recent")
                Layout.leftMargin: 10
                Layout.bottomMargin: 4
            }

            Repeater {
                model: window.historyAvailable ? page.recent : []
                ListRow {
                    Layout.fillWidth: true
                    selected: index === page.current
                    time: modelData.time
                    tag: modelData.promptKey
                    text: modelData.preview
                    onClicked: page.current = index
                    onDoubleClicked: window.openHistoryItem(modelData.recordId)
                }
            }

            Label {
                Layout.leftMargin: 10
                Layout.topMargin: 8
                visible: window.historyAvailable && page.recent.length > 0
                text: qsTr("2  History — view all")
                mono: true
                tone: "faint"
                font.pixelSize: theme.fontXs
            }

            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.topMargin: 6
                visible: text !== ""
                wrapMode: Text.Wrap
                tone: "muted"
                font.pixelSize: theme.fontSm
                text: settings.aiProvider !== "typo" ? qsTr("History is only available with Typo Cloud.")
                    : !auth.loggedIn ? ""
                    : history.loading && page.recent.length === 0 ? qsTr("Loading…")
                    : history.errorCode === "network_error" ? qsTr("Can't reach Typo Cloud. Check your connection.")
                    : history.error !== "" ? history.error
                    : history.loaded && page.recent.length === 0 ? qsTr("Nothing yet. Select some text anywhere and press Ctrl Shift X.")
                    : ""
            }

            Item { Layout.fillHeight: true }
        }
    }
}

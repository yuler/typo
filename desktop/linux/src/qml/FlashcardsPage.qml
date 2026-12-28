import QtQuick
import QtQuick.Layouts

// Daily review: one card at a time from `typo flashcards daily`.
FocusScope {
    id: page

    objectName: "page"
    property string pathLabel: ""
    readonly property string hints: qsTr("space flip · a again · m mastered · d dismiss · tab language · r reload · q close")
    property Component headerActions: Component {
        Button {
            small: true
            visible: window.historyAvailable
            enabled: !flashcards.loading && !flashcards.reviewing
            text: qsTr("Reload")
            onClicked: flashcards.refresh()
        }
    }
    readonly property var card: flashcards.current
    readonly property bool signedOut: (auth.known && !auth.loggedIn) || flashcards.errorCode === "unauthorized"
    readonly property bool ready: window.historyAvailable && !signedOut
    readonly property var languageOptions: {
        var options = [{ value: "", label: qsTr("All") }]
        for (var i = 0; i < flashcards.languages.length; ++i)
            options.push({ value: flashcards.languages[i], label: flashcards.languages[i] })
        return options
    }

    function decide(decision) {
        if (flashcards.flipped && !flashcards.reviewing)
            flashcards.review(decision)
    }

    onVisibleChanged: if (visible && ready) flashcards.refreshIfStale()

    Keys.onPressed: function(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier) || !page.ready)
            return
        var handled = true
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            flashcards.flip()
        else if (event.text === "a")
            decide("again")
        else if (event.text === "m")
            decide("master")
        else if (event.text === "d")
            decide("dismiss")
        else if (event.text === "r")
            flashcards.refresh()
        else if (event.key === Qt.Key_Tab && languageFilter.visible)
            languageFilter.next()
        else
            handled = false
        event.accepted = handled
    }

    Connections {
        target: flashcards
        function onReviewFailed(message) { window.toast(message) }
    }

    EmptyState {
        anchors.fill: parent
        visible: page.signedOut
        title: qsTr("Sign in to review flashcards")
        text: qsTr("Flashcards are made from the refinements in your Typo Cloud account.")
        actionText: qsTr("Sign in")
        onAction: {
            window.currentTab = 4
            auth.login()
        }
    }
    EmptyState {
        anchors.fill: parent
        visible: page.ready && !flashcards.loaded && flashcards.errorCode !== ""
        title: flashcards.errorCode === "network_error" ? qsTr("Can't reach Typo Cloud") : qsTr("Couldn't load flashcards")
        text: flashcards.error
        actionText: qsTr("Retry")
        onAction: flashcards.refresh()
    }
    EmptyState {
        anchors.fill: parent
        visible: page.ready && !flashcards.loaded && flashcards.errorCode === ""
        busy: true
        text: qsTr("Loading flashcards…")
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12
        visible: page.ready && flashcards.loaded

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Segmented {
                id: languageFilter
                visible: flashcards.languages.length >= 2
                small: true
                options: page.languageOptions
                value: flashcards.language
                activeFocusOnTab: false
                enabled: !flashcards.reviewing
                onActivated: function(v) { flashcards.language = v }
            }
            Item { Layout.fillWidth: true; implicitHeight: languageFilter.implicitHeight }
            Spinner { visible: flashcards.loading || flashcards.reviewing }
            Label {
                visible: flashcards.total > 0
                text: "%1 / %2".arg(Math.min(flashcards.index + 1, flashcards.total)).arg(flashcards.total)
                mono: true
                tone: "muted"
                font.pixelSize: theme.fontXs + 1
            }
        }

        Banner {
            visible: flashcards.errorCode !== ""
            tone: "danger"
            title: flashcards.errorCode === "network_error" ? qsTr("Can't reach Typo Cloud") : qsTr("Couldn't load flashcards")
            text: flashcards.error
            actionText: qsTr("Retry")
            onAction: flashcards.refresh()
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            EmptyState {
                anchors.fill: parent
                visible: flashcards.finished
                title: qsTr("Today's cards are done")
                text: flashcards.masteredCount === 1 ? qsTr("1 card mastered so far.")
                    : qsTr("%1 cards mastered so far.").arg(flashcards.masteredCount)
            }
            EmptyState {
                anchors.fill: parent
                visible: flashcards.total === 0 && flashcards.pendingCount > 0
                title: qsTr("No cards yet")
                text: flashcards.pendingCount === 1 ? qsTr("1 record will be turned into cards tonight.")
                    : qsTr("%1 records will be turned into cards tonight.").arg(flashcards.pendingCount)
            }
            EmptyState {
                anchors.fill: parent
                visible: flashcards.total === 0 && flashcards.pendingCount === 0
                title: qsTr("No cards yet")
                text: qsTr("Each night Typo distills your refinements into cards for the grammar, spelling and wording you keep fixing.")
            }

            Rectangle {
                id: cardFace
                visible: flashcards.hasCard
                anchors.centerIn: parent
                width: Math.min(parent.width - 32, 600)
                height: Math.min(parent.height, Math.max(cardColumn.implicitHeight + 48 + Math.round(theme.fontMd * 2.25) + 16,
                                                         Math.round(theme.fontMd * 16)))
                radius: 14
                color: theme.surface
                border.width: 1
                border.color: cardMouse.containsMouse && !flashcards.flipped ? theme.borderStrong : theme.border
                Behavior on border.color { ColorAnimation { duration: theme.motion } }

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: flashcards.flipped ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: {
                        if (!flashcards.flipped)
                            flashcards.flip()
                        page.forceActiveFocus()
                    }
                }

                ColumnLayout {
                    id: cardColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 24
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Tag { plain: true; mono: false; text: page.card.categoryLabel || "" }
                        Tag { plain: true; mono: true; text: page.card.language || "" }
                        Item { Layout.fillWidth: true }
                        Label {
                            visible: !flashcards.flipped
                            text: qsTr("space to flip")
                            mono: true
                            tone: "faint"
                            font.pixelSize: theme.fontXs
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        text: page.card.front || ""
                        font.pixelSize: Math.round(theme.fontLg * 1.3)
                        font.weight: Font.DemiBold
                        wrapMode: Text.Wrap
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        visible: flashcards.flipped
                        implicitHeight: 1
                        color: theme.border
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: flashcards.flipped
                        text: page.card.back || ""
                        font.pixelSize: theme.fontLg
                        wrapMode: Text.Wrap
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: flashcards.flipped && (page.card.explanation || "") !== ""
                        text: page.card.explanation || ""
                        tone: "muted"
                        font.pixelSize: theme.fontSm
                        wrapMode: Text.Wrap
                        lineHeight: 1.2
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 16
                    spacing: 8
                    visible: flashcards.flipped
                    Button {
                        kind: "ghost"
                        text: qsTr("Dismiss")
                        enabled: !flashcards.reviewing && !flashcards.loading
                        onClicked: page.decide("dismiss")
                    }
                    Button {
                        text: qsTr("Again")
                        enabled: !flashcards.reviewing && !flashcards.loading
                        onClicked: page.decide("again")
                    }
                    Button {
                        kind: "success"
                        text: qsTr("Mastered")
                        enabled: !flashcards.reviewing && !flashcards.loading
                        onClicked: page.decide("master")
                    }
                }
            }
        }
    }
}

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

FocusScope {
    id: page

    objectName: "page"
    property string pathLabel: ""
    readonly property string hints: qsTr("j/k move · g/G first/last · / search · tab filter · y copy · dd delete · q close")
    property Component headerActions: Component {
        TextField {
            id: searchField
            width: Math.round(theme.fontMd * 13)
            prefix: "/"
            placeholderText: qsTr("search")
            text: history.search
            onTextChanged: history.search = text
            Keys.onReturnPressed: page.forceActiveFocus()
            Keys.onDownPressed: page.forceActiveFocus()
            Component.onCompleted: page.searchField = searchField
            Component.onDestruction: if (page.searchField === searchField) page.searchField = null
        }
    }
    property Item searchField: null
    property bool pendingDelete: false
    readonly property var filters: [
        { value: "all", label: qsTr("all") },
        { value: "today", label: qsTr("today") },
        { value: "week", label: qsTr("week") },
        { value: "month", label: qsTr("month") }
    ]
    readonly property var item: list.currentIndex >= 0 && history.count >= 0 ? history.get(list.currentIndex) : ({})
    readonly property bool hasItem: item.recordId !== undefined
    readonly property var diff: hasItem ? history.diff(item.input, item.output) : ({ removed: [], added: [] })

    function select(recordId) {
        var row = history.indexOfId(recordId)
        if (row < 0) {
            history.filter = "all"
            history.search = ""
            row = history.indexOfId(recordId)
        }
        if (row >= 0) {
            list.currentIndex = row
            list.positionViewAtIndex(row, ListView.Contain)
        }
    }
    function move(delta) {
        if (history.count === 0)
            return
        list.currentIndex = Math.max(0, Math.min(history.count - 1, list.currentIndex + delta))
        list.positionViewAtIndex(list.currentIndex, ListView.Contain)
    }

    Keys.onPressed: function(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return
        var handled = true
        if (event.text === "j" || event.key === Qt.Key_Down)
            move(1)
        else if (event.text === "k" || event.key === Qt.Key_Up)
            move(-1)
        else if (event.text === "g" || event.key === Qt.Key_Home)
            move(-history.count)
        else if (event.text === "G" || event.key === Qt.Key_End)
            move(history.count)
        else if (event.text === "/") {
            if (page.searchField)
                page.searchField.forceActiveFocus()
        } else if (event.key === Qt.Key_Tab) {
            filterChips.next()
        } else if (event.text === "y" && page.hasItem) {
            platform.copyText(page.item.output)
            window.toast(qsTr("Copied result"))
        } else if (event.text === "d" && page.hasItem) {
            if (page.pendingDelete) {
                page.pendingDelete = false
                history.remove(page.item.recordId)
            } else {
                page.pendingDelete = true
                deleteTimer.restart()
                window.toast(qsTr("Press d again to delete"))
            }
        } else
            handled = false
        event.accepted = handled
    }

    Timer {
        id: deleteTimer
        interval: 900
        onTriggered: page.pendingDelete = false
    }

    Connections {
        target: history
        function onCountChanged() {
            if (list.currentIndex >= history.count)
                list.currentIndex = history.count - 1
            if (list.currentIndex < 0 && history.count > 0)
                list.currentIndex = 0
        }
    }

    // Unavailable / signed out / error states replace the whole page.
    EmptyState {
        anchors.fill: parent
        visible: settings.aiProvider !== "typo"
        title: qsTr("History is only available with Typo Cloud")
        text: qsTr("Refinements made with Ollama or DeepSeek stay on this machine and are not recorded.")
        actionText: qsTr("Provider settings")
        onAction: window.currentTab = 3
    }
    EmptyState {
        anchors.fill: parent
        visible: settings.aiProvider === "typo" && auth.known && !auth.loggedIn
        title: qsTr("Sign in to see your history")
        text: qsTr("History lives in your Typo Cloud account.")
        actionText: qsTr("Sign in")
        onAction: {
            window.currentTab = 3
            auth.login()
        }
    }
    EmptyState {
        anchors.fill: parent
        visible: window.historyAvailable && !history.loaded && history.errorCode !== ""
        title: history.errorCode === "network_error" ? qsTr("Can't reach Typo Cloud") : qsTr("Couldn't load history")
        text: history.error
        actionText: qsTr("Retry")
        onAction: history.refresh()
    }
    EmptyState {
        anchors.fill: parent
        visible: window.historyAvailable && !history.loaded && history.errorCode === ""
        busy: true
        text: qsTr("Loading history…")
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0
        visible: window.historyAvailable && history.loaded

        // Left: filters, day groups, rows.
        Rectangle {
            Layout.preferredWidth: Math.round(theme.fontMd * 24)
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
                anchors.topMargin: 10
                spacing: 6

                Segmented {
                    id: filterChips
                    small: true
                    options: page.filters
                    value: history.filter
                    activeFocusOnTab: false
                    onActivated: function(v) { history.filter = v }
                }

                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: history
                    currentIndex: 0
                    spacing: 1
                    boundsBehavior: Flickable.StopAtBounds
                    highlightMoveDuration: 0
                    section.property: "day"
                    section.criteria: ViewSection.FullString
                    section.delegate: Caption {
                        width: ListView.view ? ListView.view.width : 0
                        height: implicitHeight + 16
                        leftPadding: 10
                        topPadding: 8
                        text: section
                    }
                    delegate: ListRow {
                        width: ListView.view.width
                        selected: ListView.isCurrentItem
                        time: model.time
                        tag: model.promptKey
                        text: model.preview
                        onClicked: {
                            list.currentIndex = index
                            page.forceActiveFocus()
                        }
                    }
                    onAtYEndChanged: if (atYEnd && history.hasMore && !history.loading) history.loadMore()
                    C.ScrollBar.vertical: C.ScrollBar { policy: C.ScrollBar.AsNeeded }

                    footer: Item {
                        width: ListView.view ? ListView.view.width : 0
                        height: history.hasMore || history.count === 0 ? Math.round(theme.fontMd * 3) : 8
                        Spinner {
                            anchors.centerIn: parent
                            visible: history.loading
                        }
                        Label {
                            anchors.centerIn: parent
                            visible: !history.loading && history.count === 0
                            text: history.loadedCount === 0 ? qsTr("No history yet") : qsTr("Nothing matches")
                            tone: "faint"
                            font.pixelSize: theme.fontSm
                        }
                    }
                }
            }
        }

        // Right: meta row and unified word diff.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            EmptyState {
                anchors.fill: parent
                visible: !page.hasItem
                title: history.loadedCount === 0 ? qsTr("No history yet") : ""
                text: history.loadedCount === 0 ? qsTr("Select text in any app and press Ctrl Shift X. Each refinement shows up here as a diff.") : qsTr("Nothing matches this filter.")
            }

            Flickable {
                id: detail
                anchors.fill: parent
                visible: page.hasItem
                clip: true
                contentHeight: detailColumn.implicitHeight + 32
                boundsBehavior: Flickable.StopAtBounds
                C.ScrollBar.vertical: C.ScrollBar { policy: C.ScrollBar.AsNeeded }

                ColumnLayout {
                    id: detailColumn
                    x: 18
                    y: 14
                    width: detail.width - 36
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 10
                        spacing: 10
                        Tag { text: page.item.promptKey || "" }
                        Label {
                            text: [page.item.day, page.item.time, history.durationLabel(page.item.durationMs === undefined ? -1 : page.item.durationMs)]
                                  .filter(function(s) { return s }).join(" · ")
                            mono: true
                            tone: "muted"
                            font.pixelSize: theme.fontXs + 1
                        }
                        Item { Layout.fillWidth: true }
                        Label {
                            text: qsTr("y copy · dd delete")
                            mono: true
                            tone: "faint"
                            font.pixelSize: theme.fontXs
                        }
                    }

                    Repeater {
                        model: page.diff.removed
                        DiffLine {
                            Layout.fillWidth: true
                            kind: "del"
                            segments: modelData
                        }
                    }
                    Item { Layout.preferredHeight: 6 }
                    Repeater {
                        model: page.diff.added
                        DiffLine {
                            Layout.fillWidth: true
                            kind: "add"
                            segments: modelData
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: 16
                        visible: (page.item.prompt || "") !== "" && page.item.prompt !== page.item.promptKey
                        text: qsTr("Prompt")
                        tone: "faint"
                        font.pixelSize: theme.fontXs
                        font.capitalization: Font.AllUppercase
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.6
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: (page.item.prompt || "") !== "" && page.item.prompt !== page.item.promptKey
                        text: page.item.prompt || ""
                        tone: "muted"
                        font.pixelSize: theme.fontSm
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}

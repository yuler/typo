import QtQuick
import QtQuick.Layouts
import QtQuick.Window

Window {
    id: window

    property int currentTab: 0
    property bool helpOpen: false
    property string toastText
    readonly property var pages: [homePage, historyPage, flashcardsPage, promptsPage, settingsPage]
    readonly property var currentPage: pages[currentTab]
    readonly property bool historyAvailable: auth.loggedIn

    function toast(message) {
        toastText = message
        toastTimer.restart()
    }
    function toggleHelp() {
        helpOpen = !helpOpen
        if (!helpOpen)
            currentPage.forceActiveFocus()
    }
    function scrollSettings(fraction) {
        settingsPage.scrollTo(fraction)
    }
    function openHistoryItem(recordId) {
        currentTab = 1
        historyPage.select(recordId)
    }
    function maybeLoadHistory() {
        if (historyAvailable && !history.loaded && !history.loading)
            history.refresh()
        else if (!historyAvailable && history.loaded)
            history.clear()
        if (!historyAvailable && (flashcards.loaded || flashcards.loading))
            flashcards.clear()
        else if (historyAvailable && currentPage === flashcardsPage)
            flashcards.refreshIfStale()
    }
    function reloadAll() {
        cli.recheck()
        if (!cli.available)
            return
        settings.reload()
        auth.refresh()
        doctor.run()
    }
    function recheckOnActivate() {
        var wasAvailable = cli.available
        var prevProgram = cli.program
        cli.recheck()
        if (cli.available && (!wasAvailable || prevProgram !== cli.program)) {
            settings.reload()
            auth.refresh()
            doctor.run()
        }
    }
    function toggleMaximized() {
        if (window.visibility === Window.Maximized)
            window.showNormal()
        else
            window.showMaximized()
    }

    width: 1000
    height: 660
    minimumWidth: 760
    minimumHeight: 480
    visible: true
    title: "Typo"
    color: theme.bg
    flags: platform.frameless ? (Qt.Window | Qt.FramelessWindowHint) : Qt.Window

    onActiveChanged: if (active) window.recheckOnActivate()
    onCurrentPageChanged: currentPage.forceActiveFocus()
    Component.onCompleted: currentPage.forceActiveFocus()

    Connections {
        target: cliInstaller
        function onInstalled(path) {
            window.reloadAll()
            window.toast(qsTr("typo CLI installed"))
        }
    }

    Connections {
        target: auth
        function onChanged() { window.maybeLoadHistory() }
    }
    Connections {
        target: settings
        function onChanged() { window.maybeLoadHistory() }
        function onSaveFailed(key, message) { window.toast(message) }
    }
    Connections {
        target: prompts
        function onFailed(message) { window.toast(message) }
    }
    Connections {
        target: history
        function onRemoveFailed(message) { window.toast(message) }
        function onRemoved(recordId) { window.toast(qsTr("Deleted")) }
    }

    Timer {
        id: toastTimer
        interval: 2600
        onTriggered: window.toastText = ""
    }

    Item {
        id: shell
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
            if (window.helpOpen) {
                if (event.key === Qt.Key_Escape || event.text === "?" || event.text === "q")
                    window.toggleHelp()
                event.accepted = true
                return
            }
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
                return
            if (event.text >= "1" && event.text <= "5" && event.text.length === 1) {
                window.currentTab = parseInt(event.text) - 1
                event.accepted = true
            } else if (event.text === "?") {
                window.toggleHelp()
                event.accepted = true
            } else if (event.text === "q" || event.key === Qt.Key_Escape) {
                window.close()
                event.accepted = true
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Header: tabs, path, page actions. Doubles as the titlebar on GNOME.
            Rectangle {
                id: header
                Layout.fillWidth: true
                implicitHeight: Math.round(theme.fontMd * 3.3)
                color: theme.bg

                TapHandler {
                    enabled: platform.frameless
                    onDoubleTapped: window.toggleMaximized()
                }
                DragHandler {
                    enabled: platform.frameless
                    target: null
                    onActiveChanged: if (active) window.startSystemMove()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: platform.frameless ? 8 : 14
                    spacing: 12

                    TabBar {
                        names: [qsTr("Home"), qsTr("History"), qsTr("Flashcards"), qsTr("Prompts"), qsTr("Settings")]
                        currentIndex: window.currentTab
                        onSelected: function(index) { window.currentTab = index }
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        text: window.currentPage.pathLabel || ""
                        mono: true
                        tone: "faint"
                        font.pixelSize: theme.fontXs
                        elide: Text.ElideMiddle
                    }
                    Loader {
                        active: cli.available
                        sourceComponent: window.currentPage.headerActions
                    }
                    IconButton {
                        visible: platform.frameless
                        glyph: "✕"
                        tooltip: qsTr("Close")
                        destructive: true
                        onClicked: window.close()
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: theme.border
                }
            }

            Loader {
                active: cli.available && cli.needsUpdate
                visible: active
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.topMargin: 10
                sourceComponent: Component {
                    Banner {
                        tone: "warn"
                        title: qsTr("CLI update available (v%1 → v%2)").arg(cli.cliVersion).arg(cli.appVersion)
                        text: cliInstaller.installing
                            ? (cliInstaller.progress >= 0
                                ? "%1 %2%".arg(cliInstaller.statusText).arg(Math.round(cliInstaller.progress * 100))
                                : cliInstaller.statusText)
                            : (cliInstaller.errorText !== ""
                                ? cliInstaller.errorText
                                : qsTr("Update the typo CLI to match this window."))
                        actionText: cliInstaller.installing ? "" : qsTr("Update CLI")
                        onAction: cliInstaller.install(cli.appVersion)
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                StackLayout {
                    anchors.fill: parent
                    currentIndex: window.currentTab
                    visible: cli.available

                    HomePage { id: homePage }
                    HistoryPage { id: historyPage }
                    FlashcardsPage { id: flashcardsPage }
                    PromptsPage { id: promptsPage }
                    SettingsPage { id: settingsPage }
                }

                EmptyState {
                    anchors.fill: parent
                    visible: !cli.available
                    title: qsTr("The typo CLI is not installed")
                    text: cliInstaller.installing
                        ? (cliInstaller.progress >= 0
                            ? "%1 %2%".arg(cliInstaller.statusText).arg(Math.round(cliInstaller.progress * 100))
                            : cliInstaller.statusText)
                        : (cliInstaller.errorText !== ""
                            ? cliInstaller.errorText
                            : qsTr("This window is a front end for the typo command-line tool, which does the selection capture, AI calls and pasting. Click Install CLI to download it to ~/.local/bin/typo, or install a system package below."))
                    actionText: cliInstaller.installing ? "" : qsTr("Install CLI")
                    secondaryText: cliInstaller.installing ? "" : qsTr("Retry")
                    onAction: cliInstaller.install(cli.appVersion)
                    onSecondary: window.reloadAll()

                    Caption { text: qsTr("Debian / Ubuntu") }
                    CodeLine { Layout.fillWidth: true; text: "$ sudo apt install ./typo-cli_*.deb" }
                    Caption { text: qsTr("Fedora") }
                    CodeLine { Layout.fillWidth: true; text: "$ sudo dnf install ./typo-cli-*.rpm" }
                    Caption { text: qsTr("Arch Linux") }
                    CodeLine { Layout.fillWidth: true; text: "$ cd cli/pkgbuild && makepkg -si" }
                }
            }

            HintBar {
                text: cli.available ? (window.currentPage.hints || "") : qsTr("q close")
                message: window.toastText
            }
        }

        KeyHelp {
            anchors.fill: parent
            visible: window.helpOpen
            onClosed: window.toggleHelp()
        }
    }
}

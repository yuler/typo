import QtCore
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Ui as Ui

Item {
  id: root

  required property var backend
  property bool opened: false
  property int currentTab: 0 // 0 = History, 1 = Flashcards, 2 = Prompts, 3 = Settings

  Settings {
    id: uiPrefs
    location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/typo/omarchy-ui.conf"
    category: "ui"
    property bool showShortcutHints: true
  }

  signal quickPickRequested()

  readonly property color bg: Color.menu.background
  readonly property color fg: Color.menu.text
  readonly property color borderColor: Color.menu.border
  readonly property var borderSpec: Border.surfaceSpec("menu", "border", borderColor, Math.max(1, Style.space(2)))
  readonly property color scrim: Color.menu.scrim
  readonly property color accent: Color.accent
  readonly property string fontFamily: Style.font.menuFamily || Style.font.family

  function open(tabName) {
    if (tabName) root.currentTab = tabIndexFor(tabName)

    root.opened = true
    refreshCurrentTab()
  }

  function close() {
    root.opened = false
  }

  function toggle(tabName) {
    if (root.opened && (!tabName || tabIndexFor(tabName) === root.currentTab)) {
      close()
    } else {
      open(tabName)
    }
  }

  function tabIndexFor(name) {
    if (name === "flashcards") return 1
    if (name === "prompts") return 2
    if (name === "settings") return 3
    return 0
  }

  function refreshCurrentTab() {
    if (!root.backend || !root.backend.cliAvailable) return
    root.backend.loadConfig()
    root.backend.loadAuthStatus(false, function() {
      if (root.currentTab === 0 && root.backend.authStatus.logged_in) {
        root.backend.loadHistory(1, false)
      }
      if (root.currentTab === 1 && root.backend.authStatus.logged_in) {
        flashcardsView.refreshIfStale()
      }
    })
    if (root.currentTab === 3 && root.backend.config && root.backend.config.ai_provider === "ollama") {
      root.backend.loadOllama()
    }
  }

  readonly property bool activeTextInputFocused: {
    if (root.currentTab === 0) return historyView.isTextInputFocused
    if (root.currentTab === 1) return flashcardsView.isTextInputFocused
    if (root.currentTab === 2) return promptsView.isTextInputFocused
    if (root.currentTab === 3) return settingsView.isTextInputFocused
    return false
  }

  onCurrentTabChanged: {
    if (root.opened) {
      refreshCurrentTab()
      Qt.callLater(function() { keyScope.forceActiveFocus() })
    }
  }

  function handleOverlayEscape() {
    var consumed = false
    if (root.currentTab === 0) consumed = historyView.handleEscape()
    else if (root.currentTab === 1) consumed = flashcardsView.handleEscape()
    else if (root.currentTab === 2) consumed = promptsView.handleEscape()
    else if (root.currentTab === 3) consumed = settingsView.handleEscape()

    if (consumed) {
      if (!root.activeTextInputFocused) {
        Qt.callLater(function() { keyScope.forceActiveFocus() })
      }
      return
    }
    root.close()
  }

  function handleOverlayKey(event) {
    var ctrl = !!(event.modifiers & Qt.ControlModifier)
    var shift = !!(event.modifiers & Qt.ShiftModifier)
    var alt = !!(event.modifiers & Qt.AltModifier)
    var inInput = root.activeTextInputFocused

    if (event.key === Qt.Key_Escape) {
      handleOverlayEscape()
      event.accepted = true
      return
    }

    // Tab switching: Ctrl+1-4 always; 1-4 when not typing in an input
    if ((ctrl && !alt) || (!inInput && !ctrl && !shift && !alt)) {
      if (event.key === Qt.Key_1) {
        root.currentTab = 0
        event.accepted = true
        return
      }
      if (event.key === Qt.Key_2) {
        root.currentTab = 1
        event.accepted = true
        return
      }
      if (event.key === Qt.Key_3) {
        root.currentTab = 2
        event.accepted = true
        return
      }
      if (event.key === Qt.Key_4) {
        root.currentTab = 3
        event.accepted = true
        return
      }
    }

    // QuickPick shortcut when not typing
    if (!inInput && !ctrl && !shift && !alt && event.key === Qt.Key_Q) {
      root.close()
      root.quickPickRequested()
      event.accepted = true
      return
    }

    // Delegate to active tab
    var handled = false
    if (root.currentTab === 0) handled = historyView.handleKey(event, inInput)
    else if (root.currentTab === 1) handled = flashcardsView.handleKey(event, inInput)
    else if (root.currentTab === 2) handled = promptsView.handleKey(event, inInput)
    else if (root.currentTab === 3) handled = settingsView.handleKey(event, inInput)

    if (handled) event.accepted = true
  }

  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-typo"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    onVisibleChanged: {
      if (visible) {
        Qt.callLater(function() { keyScope.forceActiveFocus() })
      }
    }

    Rectangle {
      anchors.fill: parent
      color: root.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }

    Ui.BorderSurface {
      id: card
      width: Math.min(Style.space(960), Math.max(Style.space(480), panel.width - Style.gapsOut * 2))
      height: Math.min(Style.space(640), Math.max(Style.space(380), panel.height - Style.gapsOut * 2))
      radius: Style.cornerRadius
      anchors.centerIn: parent
      color: root.bg
      borderSpec: root.borderSpec
      padding: Style.space(16)
      clip: true

      MouseArea { anchors.fill: parent; onClicked: {} }

      FocusScope {
        id: keyScope
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset
        Keys.onPressed: function(event) { root.handleOverlayKey(event) }

        ColumnLayout {
          anchors.fill: parent
          spacing: Style.space(12)

          // Header + Tabs
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(8)

            Text {
              text: "Typo"
              color: root.fg
              font.family: root.fontFamily
              font.pixelSize: Style.font.body + 2
              font.bold: true
            }

            RowLayout {
              spacing: Style.space(6)

              KeyHint {
                keys: "1"
                label: "History"
                interactive: true
                primary: root.currentTab === 0
                showKeycap: uiPrefs.showShortcutHints
                fg: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                onClicked: root.currentTab = 0
              }

              KeyHint {
                keys: "2"
                label: "Flashcards"
                interactive: true
                primary: root.currentTab === 1
                showKeycap: uiPrefs.showShortcutHints
                fg: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                onClicked: root.currentTab = 1
              }

              KeyHint {
                keys: "3"
                label: "Prompts"
                interactive: true
                primary: root.currentTab === 2
                showKeycap: uiPrefs.showShortcutHints
                fg: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                onClicked: root.currentTab = 2
              }

              KeyHint {
                keys: "4"
                label: "Settings"
                interactive: true
                primary: root.currentTab === 3
                showKeycap: uiPrefs.showShortcutHints
                fg: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                onClicked: root.currentTab = 3
              }
            }

            Item { Layout.fillWidth: true }

            KeyHint {
              keys: "q"
              label: "QuickPick"
              interactive: true
              showKeycap: uiPrefs.showShortcutHints
              fg: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              onClicked: {
                root.close()
                root.quickPickRequested()
              }
            }

            Ui.Button {
              text: "✕"
              bordered: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: root.close()
            }
          }

          // Last error banner (if any)
          Rectangle {
            visible: root.backend && root.backend.lastError.length > 0
            Layout.fillWidth: true
            implicitHeight: errRow.implicitHeight + Style.space(10)
            radius: Math.max(2, Style.cornerRadius)
            color: Qt.rgba(0.94, 0.27, 0.27, 0.14)
            border.width: 1
            border.color: Qt.rgba(0.94, 0.27, 0.27, 0.45)

            RowLayout {
              id: errRow
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(6)
              spacing: Style.space(8)

              Text {
                Layout.fillWidth: true
                text: "Last error: " + root.backend.lastError
                color: "#fca5a5"
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.Wrap
              }

              Ui.Button {
                text: "Dismiss"
                bordered: true
                foreground: "#fecaca"
                accent: "#ef4444"
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.backend.lastError = ""
              }
            }
          }

          Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
          }

          // Tab content
          StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: root.currentTab
            clip: true

            HistoryView {
              id: historyView
              backend: root.backend
              fg: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              showShortcutHints: uiPrefs.showShortcutHints
              onOpenSettingsRequested: root.currentTab = 3
            }

            FlashcardsView {
              id: flashcardsView
              backend: root.backend
              fg: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              showShortcutHints: uiPrefs.showShortcutHints
              onOpenSettingsRequested: root.currentTab = 3
            }

            PromptsView {
              id: promptsView
              backend: root.backend
              fg: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
            }

            SettingsView {
              id: settingsView
              backend: root.backend
              fg: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              showShortcutHints: uiPrefs.showShortcutHints
              onToggleShortcutHintsRequested: uiPrefs.showShortcutHints = !uiPrefs.showShortcutHints
            }
          }

          // Subtle footer shortcut bar
          Rectangle {
            visible: uiPrefs.showShortcutHints
            Layout.fillWidth: true
            height: 1
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12)
          }

          RowLayout {
            visible: uiPrefs.showShortcutHints
            Layout.fillWidth: true
            spacing: Style.space(10)

            // History hints (left list focused)
            RowLayout {
              visible: root.currentTab === 0 && !historyView.detailFocused
              spacing: Style.space(10)

              KeyHint { keys: "↑↓/jk"; label: "Navigate"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "→/l"; label: "Detail"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "/"; label: "Search"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "↵/c"; label: "Copy Result"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "⇧C"; label: "Copy Input"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "d"; label: historyView.isConfirmingDelete ? "Confirm Delete" : "Delete"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "r"; label: "Refresh"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
            }

            // History hints (right detail pane focused)
            RowLayout {
              visible: root.currentTab === 0 && historyView.detailFocused
              spacing: Style.space(10)

              KeyHint { keys: "↑↓/jk"; label: "Select"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { visible: historyView.focusedBlockCollapsible; keys: "↵/Space"; label: historyView.focusedBlockExpanded ? "Collapse" : "Expand"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "c"; label: "Copy"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "d"; label: historyView.isConfirmingDelete ? "Confirm Delete" : "Delete"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "←/h"; label: "Back"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
            }

            // Flashcards hints
            RowLayout {
              visible: root.currentTab === 1 && root.backend && root.backend.authStatus.logged_in
              spacing: Style.space(10)

              KeyHint { keys: "Space"; label: flashcardsView.flipped ? "Hide Answer" : "Flip"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { visible: flashcardsView.flipped; keys: "a"; label: "Again"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { visible: flashcardsView.flipped; keys: "m"; label: "Mastered"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { visible: flashcardsView.flipped; keys: "d"; label: "Dismiss"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { visible: flashcardsView.languages.length >= 2; keys: "Tab"; label: "Language"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "r"; label: "Refresh"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
            }

            // Prompts hints
            RowLayout {
              visible: root.currentTab === 2 && !promptsView.editorOpen
              spacing: Style.space(10)

              KeyHint { keys: "n"; label: "New Prompt"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { visible: root.backend && root.backend.authStatus.logged_in; keys: "s"; label: "Sync"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
            }

            RowLayout {
              visible: root.currentTab === 2 && promptsView.editorOpen
              spacing: Style.space(10)

              KeyHint { keys: "Ctrl+S"; label: "Save"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
              KeyHint { keys: "Esc"; label: "Cancel"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
            }

            // Settings hints
            RowLayout {
              visible: root.currentTab === 3
              spacing: Style.space(10)

              KeyHint { keys: "r"; label: "Recheck CLI"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
            }

            Item { Layout.fillWidth: true }

            KeyHint { keys: "q"; label: "QuickPick"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
            KeyHint { keys: "Esc"; label: "Close"; fg: root.fg; accent: root.accent; fontFamily: root.fontFamily }
          }
        }
      }
    }
  }
}

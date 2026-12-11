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
  property int currentTab: 0 // 0 = History, 1 = Prompts, 2 = Settings

  signal quickPickRequested()

  readonly property color bg: Color.menu.background
  readonly property color fg: Color.menu.text
  readonly property color borderColor: Color.menu.border
  readonly property var borderSpec: Border.surfaceSpec("menu", "border", borderColor, Math.max(1, Style.space(2)))
  readonly property color scrim: Color.menu.scrim
  readonly property color accent: Color.accent
  readonly property string fontFamily: Style.font.menuFamily || Style.font.family

  function open(tabName) {
    if (tabName === "history") root.currentTab = 0
    else if (tabName === "prompts") root.currentTab = 1
    else if (tabName === "settings") root.currentTab = 2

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
    if (name === "prompts") return 1
    if (name === "settings") return 2
    return 0
  }

  function refreshCurrentTab() {
    if (!root.backend || !root.backend.cliAvailable) return
    root.backend.loadConfig()
    root.backend.loadAuthStatus(false, function() {
      if (root.currentTab === 0 && root.backend.authStatus.logged_in) {
        root.backend.loadHistory(1, false)
      }
    })
    if (root.currentTab === 2 && root.backend.config && root.backend.config.ai_provider === "ollama") {
      root.backend.loadOllama()
    }
  }

  onCurrentTabChanged: {
    if (root.opened) refreshCurrentTab()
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
      width: Math.min(Style.space(900), Math.max(Style.space(420), panel.width - Style.gapsOut * 2))
      height: Math.min(Style.space(620), Math.max(Style.space(360), panel.height - Style.gapsOut * 2))
      radius: Style.cornerRadius
      anchors.centerIn: parent
      color: root.bg
      borderSpec: root.borderSpec
      padding: Style.space(16)

      MouseArea { anchors.fill: parent; onClicked: {} }

      FocusScope {
        id: keyScope
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset
        Keys.onEscapePressed: root.close()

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
              spacing: Style.space(4)

              Ui.Button {
                text: "History"
                bordered: true
                selected: root.currentTab === 0
                foreground: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.currentTab = 0
              }

              Ui.Button {
                text: "Prompts"
                bordered: true
                selected: root.currentTab === 1
                foreground: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.currentTab = 1
              }

              Ui.Button {
                text: "Settings"
                bordered: true
                selected: root.currentTab === 2
                foreground: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.currentTab = 2
              }
            }

            Item { Layout.fillWidth: true }

            Ui.Button {
              text: "QuickPick"
              bordered: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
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

            HistoryView {
              backend: root.backend
              fg: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              onOpenSettingsRequested: root.currentTab = 2
            }

            PromptsView {
              backend: root.backend
              fg: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
            }

            SettingsView {
              backend: root.backend
              fg: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
            }
          }
        }
      }
    }
  }
}

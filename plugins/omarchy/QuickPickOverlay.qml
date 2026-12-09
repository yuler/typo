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

  property string query: ""
  property int selectedIndex: 0
  property string pendingPrompt: ""

  readonly property color bg: Color.menu.background
  readonly property color fg: Color.menu.text
  readonly property color borderColor: Color.menu.border
  readonly property var borderSpec: Border.surfaceSpec("menu", "border", borderColor, Math.max(1, Style.space(2)))
  readonly property color scrim: Color.menu.scrim
  readonly property color accent: Color.accent
  readonly property string fontFamily: Style.font.menuFamily || Style.font.family

  readonly property var items: {
    var q = String(root.query || "").trim().toLowerCase()
    var list = []

    var defaultDesc = root.backend && root.backend.defaultPrompt
      ? root.backend.defaultPrompt
      : "Use configured default prompt"
    if (!q || "default".indexOf(q) !== -1 || "/default".indexOf(q) !== -1 || defaultDesc.toLowerCase().indexOf(q) !== -1) {
      list.push({
        kind: "default",
        key: "/default",
        aliasesText: "",
        description: defaultDesc,
        promptArg: ""
      })
    }

    var prompts = (root.backend && root.backend.slashPrompts) ? root.backend.slashPrompts : []
    for (var i = 0; i < prompts.length; i++) {
      var p = prompts[i]
      if (!p) continue
      var key = String(p.key || "")
      var val = String(p.value || "")
      var aliases = Array.isArray(p.aliases) ? p.aliases : []
      var aliasesStr = aliases.join(" ")
      var haystack = (key + " " + aliasesStr + " " + val).toLowerCase()
      if (!q || haystack.indexOf(q) !== -1) {
        list.push({
          kind: "slash",
          key: key,
          aliasesText: aliases.join(", "),
          description: val,
          promptArg: key
        })
      }
    }

    if (list.length === 0 && q.length > 0) {
      var raw = String(root.query || "").trim()
      list.push({
        kind: "custom",
        key: "Custom prompt",
        aliasesText: "one-off",
        description: raw,
        promptArg: raw
      })
    }

    return list
  }

  onItemsChanged: {
    if (selectedIndex >= items.length) selectedIndex = Math.max(0, items.length - 1)
  }

  function open() {
    root.query = ""
    root.selectedIndex = 0
    if (root.backend && root.backend.cliAvailable) {
      root.backend.loadConfig()
    }
    root.opened = true
  }

  function close() {
    root.opened = false
  }

  function toggle() {
    if (root.opened) close()
    else open()
  }

  function activateIndex(idx) {
    if (idx < 0 || idx >= root.items.length) return
    var entry = root.items[idx]
    root.pendingPrompt = entry.promptArg
    root.close()
    dispatchTimer.restart()
  }

  Timer {
    id: dispatchTimer
    interval: 90
    repeat: false
    onTriggered: {
      if (root.backend) {
        root.backend.runRefine(root.pendingPrompt)
      }
    }
  }

  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-typo-quickpick"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    onVisibleChanged: {
      if (visible) {
        Qt.callLater(function() {
          searchField.text = ""
          searchField.forceActiveFocus()
        })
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
      width: Math.min(Style.space(560), Math.max(Style.space(320), panel.width - Style.gapsOut * 2))
      height: Math.min(Style.space(460), Math.max(Style.space(220), panel.height - Style.gapsOut * 2))
      radius: Style.cornerRadius
      anchors.centerIn: parent
      color: root.bg
      borderSpec: root.borderSpec
      padding: Style.space(14)

      MouseArea { anchors.fill: parent; onClicked: {} }

      ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset
        spacing: Style.space(10)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Text {
            text: "Typo QuickPick"
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            font.bold: true
            Layout.fillWidth: true
          }

          Text {
            text: root.backend && root.backend.config ? String(root.backend.config.ai_provider || "typo") : "typo"
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.65)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        Ui.TextField {
          id: searchField
          Layout.fillWidth: true
          foreground: root.fg
          accent: root.accent
          font.family: root.fontFamily
          placeholderText: "Filter slash prompts, or type a one-off instruction..."
          onTextChanged: {
            root.query = text
            root.selectedIndex = 0
          }
          Keys.onEscapePressed: root.close()
          Keys.onUpPressed: {
            if (root.items.length > 0) {
              root.selectedIndex = (root.selectedIndex - 1 + root.items.length) % root.items.length
              listView.positionViewAtIndex(root.selectedIndex, ListView.Contain)
            }
          }
          Keys.onDownPressed: {
            if (root.items.length > 0) {
              root.selectedIndex = (root.selectedIndex + 1) % root.items.length
              listView.positionViewAtIndex(root.selectedIndex, ListView.Contain)
            }
          }
          Keys.onReturnPressed: root.activateIndex(root.selectedIndex)
          Keys.onEnterPressed: root.activateIndex(root.selectedIndex)
          Keys.onPressed: function(event) {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
              if (root.items.length > 0) {
                root.selectedIndex = (root.selectedIndex + 1) % root.items.length
                listView.positionViewAtIndex(root.selectedIndex, ListView.Contain)
              }
              event.accepted = true
            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
              if (root.items.length > 0) {
                root.selectedIndex = (root.selectedIndex - 1 + root.items.length) % root.items.length
                listView.positionViewAtIndex(root.selectedIndex, ListView.Contain)
              }
              event.accepted = true
            }
          }
        }

        ListView {
          id: listView
          Layout.fillWidth: true
          Layout.fillHeight: true
          clip: true
          spacing: Style.space(4)
          model: root.items
          boundsBehavior: Flickable.StopAtBounds

          delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool selected: index === root.selectedIndex

            width: listView.width
            height: rowCol.implicitHeight + Style.space(14)
            radius: Math.max(2, Style.cornerRadius)
            color: selected
              ? Style.selectionFillFor(root.fg, root.accent)
              : (rowMouse.containsMouse ? Style.hoverFillFor(root.fg, root.accent) : "transparent")
            border.width: selected ? 1 : 0
            border.color: selected ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.55) : "transparent"

            ColumnLayout {
              id: rowCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              spacing: Style.space(2)

              RowLayout {
                Layout.fillWidth: true
                spacing: Style.space(8)

                Text {
                  text: row.modelData.key
                  color: row.modelData.kind === "custom" ? root.accent : root.fg
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.body
                  font.bold: true
                }

                Text {
                  visible: row.modelData.aliasesText.length > 0
                  text: row.modelData.aliasesText
                  color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55)
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                Item {
                  visible: row.modelData.aliasesText.length === 0
                  Layout.fillWidth: true
                }

                Text {
                  visible: row.selected
                  text: "↵"
                  color: root.accent
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                }
              }

              Text {
                Layout.fillWidth: true
                text: row.modelData.description
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.72)
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
              }
            }

            MouseArea {
              id: rowMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onEntered: root.selectedIndex = row.index
              onClicked: root.activateIndex(row.index)
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(12)

          Text {
            text: "↑↓ Navigate   ↵ Run   Esc Close"
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            Layout.fillWidth: true
          }

          Text {
            visible: root.backend && !root.backend.cliAvailable
            text: "CLI not found"
            color: "#ef4444"
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }
      }
    }
  }
}

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui

Item {
  id: root

  required property var backend
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  property bool defaultSaving: false
  property string defaultFeedback: ""

  property bool editorOpen: false
  property bool editorIsNew: true
  property string editorTarget: ""
  property bool editorSaving: false
  property string promptError: ""
  property string confirmingDeleteKey: ""
  property bool syncing: false

  readonly property bool isTextInputFocused: defaultArea.activeFocus
    || keyField.activeFocus
    || aliasesField.activeFocus
    || valueArea.activeFocus

  function saveDefaultPrompt() {
    if (root.defaultSaving || !root.backend || !root.backend.cliAvailable) return
    root.defaultSaving = true
    root.backend.saveDefaultPrompt(defaultArea.text, function(err) {
      root.defaultSaving = false
      root.defaultFeedback = err ? (err.message || "Save failed") : "Saved"
      feedbackTimer.restart()
    })
  }

  function triggerSync() {
    if (root.syncing || !root.backend || !root.backend.authStatus.logged_in) return
    root.syncing = true
    root.promptError = ""
    root.backend.syncPrompts(function(err) {
      root.syncing = false
      if (err) root.promptError = err.message || "Sync failed"
    })
  }

  function handleEscape() {
    if (root.confirmingDeleteKey.length > 0) {
      root.confirmingDeleteKey = ""
      return true
    }
    if (root.editorOpen) {
      root.editorOpen = false
      return true
    }
    if (root.isTextInputFocused) {
      defaultArea.focus = false
      keyField.focus = false
      aliasesField.focus = false
      valueArea.focus = false
      return true
    }
    return false
  }

  function handleKey(event, inTextInput) {
    var ctrl = !!(event.modifiers & Qt.ControlModifier)
    var shift = !!(event.modifiers & Qt.ShiftModifier)
    var alt = !!(event.modifiers & Qt.AltModifier)

    if (ctrl && !alt && event.key === Qt.Key_S) {
      if (root.editorOpen) {
        if (!root.editorSaving) root.saveEditor()
        return true
      }
      if (defaultArea.activeFocus) {
        root.saveDefaultPrompt()
        return true
      }
    }

    if (inTextInput) return false

    if (!ctrl && !shift && !alt && event.key === Qt.Key_N) {
      if (root.backend && root.backend.cliAvailable) {
        root.openNewEditor()
        return true
      }
    }
    if (!ctrl && !shift && !alt && event.key === Qt.Key_S) {
      if (root.backend && root.backend.authStatus.logged_in) {
        root.triggerSync()
        return true
      }
    }
    return false
  }

  function syncDefaultFromBackend() {
    if (!defaultArea.activeFocus) {
      defaultArea.text = root.backend ? root.backend.defaultPrompt : ""
    }
  }

  Connections {
    target: root.backend
    function onConfigUpdated() {
      root.syncDefaultFromBackend()
    }
  }

  Component.onCompleted: syncDefaultFromBackend()

  Timer {
    id: feedbackTimer
    interval: 2000
    repeat: false
    onTriggered: root.defaultFeedback = ""
  }

  function openNewEditor() {
    root.editorIsNew = true
    root.editorTarget = ""
    keyField.text = "/"
    aliasesField.text = ""
    valueArea.text = ""
    root.promptError = ""
    root.editorOpen = true
    Qt.callLater(function() { keyField.forceActiveFocus() })
  }

  function openEditEditor(item) {
    root.editorIsNew = false
    root.editorTarget = String(item.id || item.key || "")
    keyField.text = String(item.key || "")
    aliasesField.text = Array.isArray(item.aliases) ? item.aliases.join(", ") : ""
    valueArea.text = String(item.value || "")
    root.promptError = ""
    root.editorOpen = true
    Qt.callLater(function() { valueArea.forceActiveFocus() })
  }

  function parseAliases(raw) {
    var parts = String(raw || "").split(",")
    var out = []
    for (var i = 0; i < parts.length; i++) {
      var s = parts[i].trim()
      if (s.length > 0) out.push(s)
    }
    return out
  }

  function saveEditor() {
    var k = String(keyField.text || "").trim()
    var v = String(valueArea.text || "").trim()
    if (!k || k === "/") {
      root.promptError = "Key is required (e.g. /fix)"
      return
    }
    if (!v) {
      root.promptError = "Prompt instruction cannot be empty"
      return
    }
    var aliases = parseAliases(aliasesField.text)
    root.editorSaving = true
    root.promptError = ""

    var done = function(err) {
      root.editorSaving = false
      if (err) {
        root.promptError = err.message || "Failed to save prompt"
      } else {
        root.editorOpen = false
      }
    }

    if (root.editorIsNew) {
      root.backend.addPrompt(k, v, aliases, done)
    } else {
      root.backend.updatePrompt(root.editorTarget, k, v, aliases, done)
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space(12)

    // --- Default Prompt section ---
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(6)

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(8)

        Text {
          text: "Default Prompt"
          color: root.fg
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
          Layout.fillWidth: true
        }

        Text {
          visible: root.defaultFeedback.length > 0
          text: root.defaultFeedback
          color: root.accent
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
        }

        Ui.Button {
          text: root.defaultSaving ? "Saving..." : "Save Default"
          bordered: true
          foreground: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          enabled: !root.defaultSaving && root.backend.cliAvailable
          onClicked: root.saveDefaultPrompt()
        }
      }

      Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Style.space(76)
        radius: Math.max(2, Style.cornerRadius)
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
        border.width: 1
        border.color: defaultArea.activeFocus ? root.accent : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.22)

        Flickable {
          anchors.fill: parent
          anchors.margins: Style.space(6)
          clip: true
          contentWidth: width
          contentHeight: defaultArea.implicitHeight
          boundsBehavior: Flickable.StopAtBounds

          TextArea {
            id: defaultArea
            width: parent.width
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: TextArea.Wrap
            placeholderText: "System prompt used when refining without a slash command..."
            placeholderTextColor: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.45)
            background: null
            padding: 0
          }
        }
      }
    }

    Rectangle {
      Layout.fillWidth: true
      height: 1
      color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
    }

    // --- Slash Prompts header ---
    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      Text {
        text: "Slash Prompts (" + root.backend.slashPrompts.length + ")"
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        Layout.fillWidth: true
      }

      Ui.Button {
        visible: root.backend.authStatus.logged_in
        text: root.syncing ? "Syncing..." : "Sync"
        bordered: true
        foreground: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        enabled: !root.syncing
        onClicked: root.triggerSync()
      }

      Ui.Button {
        text: "+ Add Prompt"
        bordered: true
        selected: !root.editorOpen
        foreground: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        enabled: root.backend.cliAvailable
        onClicked: root.openNewEditor()
      }
    }

    // Error banner
    Rectangle {
      visible: root.promptError.length > 0
      Layout.fillWidth: true
      implicitHeight: pErrText.implicitHeight + Style.space(10)
      radius: Math.max(2, Style.cornerRadius)
      color: Qt.rgba(0.94, 0.27, 0.27, 0.14)
      border.width: 1
      border.color: Qt.rgba(0.94, 0.27, 0.27, 0.45)

      Text {
        id: pErrText
        anchors.fill: parent
        anchors.margins: Style.space(5)
        text: root.promptError
        color: "#fca5a5"
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.Wrap
      }
    }

    // Inline Add/Edit editor
    Rectangle {
      visible: root.editorOpen
      Layout.fillWidth: true
      implicitHeight: editorCol.implicitHeight + Style.space(16)
      radius: Math.max(2, Style.cornerRadius)
      color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.08)
      border.width: 1
      border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.4)

      ColumnLayout {
        id: editorCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        spacing: Style.space(8)

        Text {
          text: root.editorIsNew ? "New Slash Prompt" : ("Edit " + root.editorTarget)
          color: root.fg
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: keyField
            Layout.preferredWidth: Style.space(150)
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            placeholderText: "/fix"
          }

          Ui.TextField {
            id: aliasesField
            Layout.fillWidth: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            placeholderText: "Aliases (comma-separated, e.g. /f, /grammar)"
          }
        }

        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: Style.space(76)
          radius: Math.max(2, Style.cornerRadius)
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.06)
          border.width: 1
          border.color: valueArea.activeFocus ? root.accent : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.22)

          Flickable {
            anchors.fill: parent
            anchors.margins: Style.space(6)
            clip: true
            contentWidth: width
            contentHeight: valueArea.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            TextArea {
              id: valueArea
              width: parent.width
              color: root.fg
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: TextArea.Wrap
              placeholderText: "System prompt instruction for this command..."
              placeholderTextColor: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.45)
              background: null
              padding: 0
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(6)

          Item { Layout.fillWidth: true }

          Ui.Button {
            text: "Cancel"
            bordered: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: root.editorOpen = false
          }

          Ui.Button {
            text: root.editorSaving ? "Saving..." : "Save"
            bordered: true
            selected: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            enabled: !root.editorSaving
            onClicked: root.saveEditor()
          }
        }
      }
    }

    // Empty slash prompts state
    Item {
      visible: root.backend.slashPrompts.length === 0 && !root.editorOpen
      Layout.fillWidth: true
      Layout.fillHeight: true

      Text {
        anchors.centerIn: parent
        text: "No slash prompts yet. Click '+ Add Prompt' to create one."
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.6)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }
    }

    // Slash Prompts list
    ListView {
      id: promptList
      visible: root.backend.slashPrompts.length > 0
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      spacing: Style.space(6)
      boundsBehavior: Flickable.StopAtBounds
      model: root.backend.slashPrompts

      delegate: Rectangle {
        id: pCard
        required property var modelData
        readonly property string pKey: String(modelData.key || "")
        readonly property string pTarget: String(modelData.id || modelData.key || "")
        readonly property bool confirming: root.confirmingDeleteKey === pTarget

        width: promptList.width
        height: pCol.implicitHeight + Style.space(14)
        radius: Math.max(2, Style.cornerRadius)
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
        border.width: 1
        border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)

        ColumnLayout {
          id: pCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(7)
          spacing: Style.space(4)

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(8)

            Text {
              text: pCard.pKey
              color: root.accent
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              font.bold: true
            }

            Text {
              visible: Array.isArray(pCard.modelData.aliases) && pCard.modelData.aliases.length > 0
              text: Array.isArray(pCard.modelData.aliases) ? pCard.modelData.aliases.join(", ") : ""
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55)
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              elide: Text.ElideRight
              Layout.fillWidth: true
            }

            Item {
              visible: !(Array.isArray(pCard.modelData.aliases) && pCard.modelData.aliases.length > 0)
              Layout.fillWidth: true
            }

            Ui.Button {
              visible: !pCard.confirming
              text: "Edit"
              bordered: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: root.openEditEditor(pCard.modelData)
            }

            Ui.Button {
              visible: !pCard.confirming
              text: "Delete"
              bordered: true
              foreground: "#fca5a5"
              accent: "#ef4444"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: root.confirmingDeleteKey = pCard.pTarget
            }

            Ui.Button {
              visible: pCard.confirming
              text: "Confirm"
              bordered: true
              selected: true
              foreground: "#fecaca"
              accent: "#ef4444"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: {
                root.confirmingDeleteKey = ""
                root.backend.deletePrompt(pCard.pTarget, function(err) {
                  if (err) root.promptError = err.message || "Delete failed"
                })
              }
            }

            Ui.Button {
              visible: pCard.confirming
              text: "Cancel"
              bordered: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: root.confirmingDeleteKey = ""
            }
          }

          Text {
            Layout.fillWidth: true
            text: String(pCard.modelData.value || "")
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.78)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
          }
        }
      }
    }
  }
}

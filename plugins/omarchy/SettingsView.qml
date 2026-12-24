import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui

Flickable {
  id: root

  required property var backend
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family
  property bool showShortcutHints: true

  signal toggleShortcutHintsRequested()

  clip: true
  contentWidth: width
  contentHeight: contentCol.implicitHeight + Style.space(12)
  boundsBehavior: Flickable.StopAtBounds

  property string feedbackMsg: ""
  property bool copiedBindings: false
  property bool copiedCode: false

  readonly property bool isTextInputFocused: deepseekField.activeFocus || deepseekModelField.activeFocus
    || bailianField.activeFocus || bailianModelField.activeFocus
    || ollamaModelField.activeFocus
    || customUrlField.activeFocus || customModelField.activeFocus || customKeyField.activeFocus

  readonly property string hyprlandSnippet:
    "o.bind(\"CTRL + SHIFT + X\", \"Typo: refine selection\", \"omarchy-shell -q typo refine\", { release = true })\n"
    + "o.bind(\"CTRL + SHIFT + SLASH\", \"Typo: quick pick\", \"omarchy-shell -q typo quickpick\", { release = true })\n"
    + "o.bind(\"SUPER + CTRL + SHIFT + T\", \"Typo: history\", \"omarchy-shell -q typo history\")"

  readonly property string currentProvider: String((backend && backend.config && backend.config.ai_provider) || "typo")

  function handleEscape() {
    if (root.isTextInputFocused) {
      deepseekField.focus = false
      deepseekModelField.focus = false
      bailianField.focus = false
      bailianModelField.focus = false
      ollamaModelField.focus = false
      customUrlField.focus = false
      customModelField.focus = false
      customKeyField.focus = false
      return true
    }
    return false
  }

  function handleKey(event, inTextInput) {
    var ctrl = !!(event.modifiers & Qt.ControlModifier)
    var shift = !!(event.modifiers & Qt.ShiftModifier)
    var alt = !!(event.modifiers & Qt.AltModifier)

    if ((ctrl && !alt && event.key === Qt.Key_R) || (!inTextInput && !ctrl && !shift && !alt && event.key === Qt.Key_R)) {
      if (root.backend) {
        root.backend.checkCli()
        if (root.currentProvider === "ollama") root.backend.loadOllama()
      }
      return true
    }
    return false
  }

  Timer {
    id: feedbackTimer
    interval: 2200
    repeat: false
    onTriggered: root.feedbackMsg = ""
  }

  Timer {
    id: copySnippetTimer
    interval: 1500
    repeat: false
    onTriggered: root.copiedBindings = false
  }

  Timer {
    id: copyCodeTimer
    interval: 1500
    repeat: false
    onTriggered: root.copiedCode = false
  }

  function flash(msg) {
    root.feedbackMsg = msg
    feedbackTimer.restart()
  }

  ColumnLayout {
    id: contentCol
    width: root.width
    spacing: Style.space(14)

    // --- CLI Engine status ---
    Rectangle {
      Layout.fillWidth: true
      implicitHeight: cliRow.implicitHeight + Style.space(14)
      radius: Math.max(2, Style.cornerRadius)
      color: root.backend.cliAvailable
        ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
        : Qt.rgba(0.94, 0.27, 0.27, 0.14)
      border.width: 1
      border.color: root.backend.cliAvailable
        ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
        : Qt.rgba(0.94, 0.27, 0.27, 0.45)

      RowLayout {
        id: cliRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.space(8)
        spacing: Style.space(8)

        Rectangle {
          width: Style.space(8)
          height: Style.space(8)
          radius: width / 2
          color: root.backend.cliAvailable ? "#22c55e" : "#ef4444"
        }

        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.space(2)

          Text {
            text: root.backend.cliAvailable ? "Typo CLI Ready" : "Typo CLI Missing"
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }

          Text {
            Layout.fillWidth: true
            text: root.backend.cliAvailable ? root.backend.cliPath : (root.backend.cliError || "Install typo CLI to PATH")
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.65)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideMiddle
          }
        }

        Ui.Button {
          text: "Recheck"
          bordered: true
          foreground: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          onClicked: root.backend.checkCli()
        }
      }
    }

    // Feedback banner
    Text {
      visible: root.feedbackMsg.length > 0
      text: root.feedbackMsg
      color: root.accent
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
    }

    // --- Typo Account ---
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(6)

      Text {
        text: "Typo Account"
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
      }

      Rectangle {
        Layout.fillWidth: true
        implicitHeight: authCol.implicitHeight + Style.space(16)
        radius: Math.max(2, Style.cornerRadius)
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
        border.width: 1
        border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)

        ColumnLayout {
          id: authCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(8)
          spacing: Style.space(8)

          // Logged in view
          RowLayout {
            visible: root.backend.authStatus.logged_in && !root.backend.authLoginActive
            Layout.fillWidth: true
            spacing: Style.space(8)

            ColumnLayout {
              Layout.fillWidth: true
              spacing: Style.space(2)

              Text {
                text: root.backend.authStatus.name || root.backend.authStatus.email || "Signed in"
                color: root.fg
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
              }

              Text {
                visible: root.backend.authStatus.email.length > 0
                text: root.backend.authStatus.email
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.65)
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }
            }

            Ui.Button {
              text: "Verify"
              bordered: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: root.backend.loadAuthStatus(true, function(err) {
                root.flash(err ? (err.message || "Verify failed") : "Session verified")
              })
            }

            Ui.Button {
              text: "Sign Out"
              bordered: true
              foreground: "#fca5a5"
              accent: "#ef4444"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: root.backend.logout(function() { root.flash("Signed out") })
            }
          }

          // Logged out view
          RowLayout {
            visible: !root.backend.authStatus.logged_in && !root.backend.authLoginActive
            Layout.fillWidth: true
            spacing: Style.space(8)

            Text {
              text: "Not signed in. Sign in to use Typo cloud AI, prompt sync, and history."
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.72)
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.Wrap
              Layout.fillWidth: true
            }

            Ui.Button {
              text: "Sign In"
              bordered: true
              selected: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              enabled: root.backend.cliAvailable
              onClicked: root.backend.startLogin()
            }
          }

          // Active Device Flow view
          ColumnLayout {
            visible: root.backend.authLoginActive
            Layout.fillWidth: true
            spacing: Style.space(6)

            Text {
              text: root.backend.authUserCode.length > 0
                ? "Enter this verification code in your browser:"
                : "Requesting device authorization code..."
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.8)
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }

            RowLayout {
              visible: root.backend.authUserCode.length > 0
              Layout.fillWidth: true
              spacing: Style.space(8)

              Text {
                text: root.backend.authUserCode
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.body + 6
                font.bold: true
                Layout.fillWidth: true
              }

              Ui.Button {
                text: root.copiedCode ? "Copied!" : "Copy Code"
                bordered: true
                foreground: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: {
                  root.backend.copyText(root.backend.authUserCode)
                  root.copiedCode = true
                  copyCodeTimer.restart()
                }
              }

              Ui.Button {
                visible: root.backend.authVerificationUri.length > 0
                text: "Open Browser"
                bordered: true
                foreground: root.fg
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.backend.openUrl(root.backend.authVerificationUri)
              }
            }

            RowLayout {
              Layout.fillWidth: true
              spacing: Style.space(8)

              Text {
                text: "Waiting for browser authorization..."
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55)
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                Layout.fillWidth: true
              }

              Ui.Button {
                text: "Cancel"
                bordered: true
                foreground: "#fca5a5"
                accent: "#ef4444"
                fontFamily: root.fontFamily
                fontSize: Style.font.bodySmall
                onClicked: root.backend.cancelLogin()
              }
            }
          }

          Text {
            visible: root.backend.authError.length > 0
            text: root.backend.authError
            color: "#fca5a5"
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.Wrap
            Layout.fillWidth: true
          }
        }
      }
    }

    // --- AI Provider ---
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      Text {
        text: "AI Provider"
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(6)

        Repeater {
          model: [
            { value: "typo", label: "Typo Cloud" },
            { value: "deepseek", label: "DeepSeek" },
            { value: "bailian", label: "Bailian" },
            { value: "ollama", label: "Ollama" },
            { value: "custom", label: "Custom" }
          ]

          delegate: Ui.Button {
            required property var modelData
            Layout.fillWidth: true
            text: modelData.label
            bordered: true
            selected: root.currentProvider === modelData.value
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            enabled: root.backend.cliAvailable
            onClicked: {
              root.backend.setConfig("ai_provider", modelData.value, function(err) {
                if (err) root.flash(err.message || "Failed to update provider")
                else {
                  root.flash("Provider set to " + modelData.label)
                  if (modelData.value === "ollama") root.backend.loadOllama()
                }
              })
            }
          }
        }
      }

      // DeepSeek config
      ColumnLayout {
        visible: root.currentProvider === "deepseek"
        Layout.fillWidth: true
        spacing: Style.space(6)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: deepseekField
            Layout.fillWidth: true
            password: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            placeholderText: (root.backend.config && root.backend.config.deepseek_api_key === "***")
              ? "DeepSeek API Key configured (enter new key to replace)"
              : "Enter DeepSeek API Key (sk-...)"
          }

          Ui.Button {
            text: "Save Key"
            bordered: true
            selected: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: {
              var val = String(deepseekField.text || "").trim()
              if (!val) return
              root.backend.setConfig("deepseek_api_key", val, function(err) {
                if (err) root.flash(err.message || "Failed to save key")
                else {
                  deepseekField.text = ""
                  root.flash("DeepSeek API Key saved")
                }
              })
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: deepseekModelField
            Layout.fillWidth: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            text: String((root.backend.config && root.backend.config.deepseek_model) || "")
            placeholderText: "Model (optional, default: deepseek-chat)"
          }

          Ui.Button {
            text: "Save Model"
            bordered: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: {
              root.backend.setConfig("deepseek_model", deepseekModelField.text.trim(), function(err) {
                root.flash(err ? (err.message || "Failed to save model") : "DeepSeek model saved")
              })
            }
          }
        }
      }

      // Alibaba Bailian config
      ColumnLayout {
        visible: root.currentProvider === "bailian"
        Layout.fillWidth: true
        spacing: Style.space(6)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: bailianField
            Layout.fillWidth: true
            password: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            placeholderText: (root.backend.config && root.backend.config.bailian_api_key === "***")
              ? "Bailian API Key configured (enter new key to replace)"
              : "Enter Alibaba Bailian API Key (sk-...)"
          }

          Ui.Button {
            text: "Save Key"
            bordered: true
            selected: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: {
              var val = String(bailianField.text || "").trim()
              if (!val) return
              root.backend.setConfig("bailian_api_key", val, function(err) {
                if (err) root.flash(err.message || "Failed to save key")
                else {
                  bailianField.text = ""
                  root.flash("Alibaba Bailian API Key saved")
                }
              })
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: bailianModelField
            Layout.fillWidth: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            text: String((root.backend.config && root.backend.config.bailian_model) || "")
            placeholderText: "Model (optional, default: qwen-plus)"
          }

          Ui.Button {
            text: "Save Model"
            bordered: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: {
              root.backend.setConfig("bailian_model", bailianModelField.text.trim(), function(err) {
                root.flash(err ? (err.message || "Failed to save model") : "Alibaba Bailian model saved")
              })
            }
          }
        }
      }

      // Ollama config
      ColumnLayout {
        visible: root.currentProvider === "ollama"
        Layout.fillWidth: true
        spacing: Style.space(6)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Rectangle {
            width: Style.space(8)
            height: Style.space(8)
            radius: width / 2
            color: root.backend.ollamaAvailable ? "#22c55e" : "#ef4444"
          }

          Text {
            text: root.backend.ollamaLoading
              ? "Checking Ollama..."
              : (root.backend.ollamaAvailable
                ? ("Ollama connected (" + root.backend.ollamaHost + ")")
                : ("Ollama unreachable (" + root.backend.ollamaHost + ")"))
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.78)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            Layout.fillWidth: true
          }

          Ui.Button {
            text: "Refresh"
            bordered: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: root.backend.loadOllama()
          }
        }

        Ui.Dropdown {
          visible: root.backend.ollamaModels.length > 0
          Layout.fillWidth: true
          label: "Model"
          foreground: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          value: String((root.backend.config && root.backend.config.ollama_model) || "")
          options: {
            var arr = []
            for (var i = 0; i < root.backend.ollamaModels.length; i++) {
              var m = root.backend.ollamaModels[i]
              if (!m || !m.name) continue
              var size = (m.details && m.details.parameter_size) ? (" (" + m.details.parameter_size + ")") : ""
              arr.push({ value: m.name, label: m.name + size })
            }
            return arr
          }
          onChanged: function(val) {
            root.backend.setConfig("ollama_model", val, function(err) {
              root.flash(err ? (err.message || "Failed to set model") : ("Ollama model: " + val))
            })
          }
        }

        RowLayout {
          visible: root.backend.ollamaModels.length === 0
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: ollamaModelField
            Layout.fillWidth: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            text: String((root.backend.config && root.backend.config.ollama_model) || "")
            placeholderText: "Ollama model name (e.g. qwen2.5:7b)"
          }

          Ui.Button {
            text: "Save Model"
            bordered: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: {
              root.backend.setConfig("ollama_model", ollamaModelField.text.trim(), function(err) {
                root.flash(err ? (err.message || "Failed to save model") : "Ollama model saved")
              })
            }
          }
        }
      }

      // Custom OpenAI-compatible config
      ColumnLayout {
        visible: root.currentProvider === "custom"
        Layout.fillWidth: true
        spacing: Style.space(6)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: customUrlField
            Layout.fillWidth: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            text: String((root.backend.config && root.backend.config.custom_base_url) || "")
            placeholderText: "Base URL (e.g. https://api.openai.com/v1)"
          }

          Ui.Button {
            text: "Save URL"
            bordered: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: {
              root.backend.setConfig("custom_base_url", customUrlField.text.trim(), function(err) {
                root.flash(err ? (err.message || "Failed to save URL") : "Custom Base URL saved")
              })
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: customModelField
            Layout.fillWidth: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            text: String((root.backend.config && root.backend.config.custom_model) || "")
            placeholderText: "Model name (e.g. gpt-4o-mini)"
          }

          Ui.Button {
            text: "Save Model"
            bordered: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: {
              root.backend.setConfig("custom_model", customModelField.text.trim(), function(err) {
                root.flash(err ? (err.message || "Failed to save model") : "Custom model saved")
              })
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Ui.TextField {
            id: customKeyField
            Layout.fillWidth: true
            password: true
            foreground: root.fg
            accent: root.accent
            font.family: root.fontFamily
            placeholderText: (root.backend.config && root.backend.config.custom_api_key === "***")
              ? "API Key configured (optional, enter new key to replace)"
              : "API Key (optional)"
          }

          Ui.Button {
            text: "Save Key"
            bordered: true
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: {
              root.backend.setConfig("custom_api_key", customKeyField.text.trim(), function(err) {
                if (err) root.flash(err.message || "Failed to save key")
                else {
                  customKeyField.text = ""
                  root.flash("Custom API Key saved")
                }
              })
            }
          }
        }
      }

      // Direct provider history sync toggle + notice
      RowLayout {
        visible: root.currentProvider !== "typo"
        Layout.fillWidth: true
        spacing: Style.space(8)

        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.space(2)

          Text {
            text: "Sync direct refinements to account"
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
          Text {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: root.backend.authStatus.logged_in
              ? ((root.backend.config && root.backend.config.sync_history === false)
                ? "Requests go directly to this provider and are not sent to Typo Cloud."
                : "Requests go directly to this provider; completed refinements sync asynchronously to your account.")
              : "Direct connection without Typo Cloud limits. Sign in to sync history across devices."
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.58)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        Ui.ToggleSwitch {
          enabled: root.backend.authStatus.logged_in
          checked: !(root.backend.config && root.backend.config.sync_history === false)
          foreground: root.fg
          accent: root.accent
          onToggled: {
            var next = (root.backend.config && root.backend.config.sync_history === false)
            root.backend.setConfig("sync_history", next ? "true" : "false")
          }
        }
      }
    }

    // --- Behavior toggles ---
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      Text {
        text: "Behavior"
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(8)

        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.space(2)

          Text {
            text: "Auto-select when empty"
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
          Text {
            text: "Trigger Ctrl+A automatically if no text is selected"
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.58)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        Ui.ToggleSwitch {
          checked: !!(root.backend.config && root.backend.config.autoselect)
          foreground: root.fg
          accent: root.accent
          onToggled: {
            var next = !(root.backend.config && root.backend.config.autoselect)
            root.backend.setConfig("autoselect", next ? "true" : "false")
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(8)

        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.space(2)

          Text {
            text: "Copy result to clipboard"
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
          Text {
            text: "Keep the refined text in clipboard after pasting"
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.58)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        Ui.ToggleSwitch {
          checked: !!(root.backend.config && root.backend.config.copy_result)
          foreground: root.fg
          accent: root.accent
          onToggled: {
            var next = !(root.backend.config && root.backend.config.copy_result)
            root.backend.setConfig("copy_result", next ? "true" : "false")
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(8)

        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.space(2)

          Text {
            text: "Show shortcut hints"
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
          Text {
            text: "Display keycap badges on buttons and the bottom shortcut bar"
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.58)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        Ui.ToggleSwitch {
          checked: root.showShortcutHints
          foreground: root.fg
          accent: root.accent
          onToggled: root.toggleShortcutHintsRequested()
        }
      }
    }

    // --- Hyprland Keybindings ---
    ColumnLayout {
      Layout.fillWidth: true
      spacing: Style.space(6)

      RowLayout {
        Layout.fillWidth: true
        spacing: Style.space(8)

        Text {
          text: "Hyprland Keybindings"
          color: root.fg
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: true
          Layout.fillWidth: true
        }

        Ui.Button {
          text: root.copiedBindings ? "Copied!" : "Copy Snippet"
          bordered: true
          foreground: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          onClicked: {
            root.backend.copyText(root.hyprlandSnippet + "\n")
            root.copiedBindings = true
            copySnippetTimer.restart()
          }
        }
      }

      Text {
        Layout.fillWidth: true
        text: "Add to ~/.config/hypr/bindings.lua:"
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.6)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }

      Rectangle {
        Layout.fillWidth: true
        implicitHeight: snippetText.implicitHeight + Style.space(14)
        radius: Math.max(2, Style.cornerRadius)
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.06)
        border.width: 1
        border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.16)

        Text {
          id: snippetText
          anchors.fill: parent
          anchors.margins: Style.space(7)
          text: root.hyprlandSnippet
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.88)
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WrapAnywhere
        }
      }
    }
  }
}

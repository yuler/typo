import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Ui as Ui

// Picking list lives in QuickPickListPane.qml; running/result/failed stages live in QuickPickResultPane.qml.
Item {
  id: root

  required property var backend
  property bool opened: false

  // Stage machine: "picking" | "running" | "result" | "failed"
  property string stage: "picking"
  property string query: ""
  property int selectedIndex: 0

  // Captured selection state
  property string capturedText: ""
  property string sourceApp: ""
  property string sourceWindowId: ""
  property int capturedLines: 0

  // Run / result / error state
  property string runningLabel: ""
  property string resultText: ""
  property string errorMessage: ""

  // Pending paste payload (dispatched after overlay closes)
  property string _pendingPasteText: ""
  property string _pendingPasteWindowId: ""
  property bool _pendingPasteCopy: false
  property bool _capturing: false

  readonly property color bg: Color.menu.background
  readonly property color fg: Color.menu.text
  readonly property color borderColor: Color.menu.border
  readonly property var borderSpec: Border.surfaceSpec("menu", "border", borderColor, Math.max(1, Style.space(2)))
  readonly property color scrim: Color.menu.scrim
  readonly property color accent: Color.accent
  readonly property string fontFamily: Style.font.menuFamily || Style.font.family

  readonly property bool darkSurface: (bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114) < 0.5
  readonly property url typoLogoSource: Qt.resolvedUrl(darkSurface ? "logo-dark.svg" : "logo-light.svg")

  readonly property string contextBadgeText: {
    var linePart = root.capturedLines === 1 ? "1 line" : (root.capturedLines + " lines")
    if (root.sourceApp.length > 0) return root.sourceApp + " · " + linePart
    return linePart
  }

  readonly property string sourceAppIcon: {
    var app = String(root.sourceApp || "").trim()
    if (!app) return ""
    var entry = DesktopEntries.heuristicLookup(app) || DesktopEntries.heuristicLookup(app.toLowerCase())
    if (!entry && DesktopEntries.applications && DesktopEntries.applications.values) {
      var target = app.toLowerCase()
      var list = DesktopEntries.applications.values
      for (var i = 0; i < list.length; i++) {
        var e = list[i]
        if (!e) continue
        var id = String(e.id || "").toLowerCase()
        var name = String(e.name || "").toLowerCase()
        if (id === target || name === target || id.indexOf(target) !== -1) {
          entry = e
          break
        }
      }
    }
    return (entry && entry.icon) ? Quickshell.iconPath(entry.icon, true) : ""
  }

  readonly property string previewSnippet: {
    return String(root.capturedText || "").replace(/\s+/g, " ").trim()
  }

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

    var raw = String(root.query || "").trim()
    if (raw.length > 0) {
      var exactKeyMatch = false
      for (var j = 0; j < list.length; j++) {
        if (list[j].key.toLowerCase() === raw.toLowerCase()) {
          exactKeyMatch = true
          break
        }
      }
      if (!exactKeyMatch) {
        list.push({
          kind: "custom",
          key: "Custom",
          aliasesText: "one-off",
          description: "Run \"" + raw + "\" as prompt",
          promptArg: raw
        })
      }
    }

    return list
  }

  onItemsChanged: {
    if (selectedIndex >= items.length) selectedIndex = Math.max(0, items.length - 1)
  }

  function open(delayMs) {
    if (root._capturing || (root.backend && root.backend.busy)) return
    if (delayMs && delayMs > 0) {
      delayedCaptureTimer.interval = delayMs
      delayedCaptureTimer.restart()
      return
    }
    beginCapture()
  }

  function beginCapture() {
    if (!root.backend || root._capturing) return
    root._capturing = true
    root.backend.captureSelection(function(err, data) {
      root._capturing = false
      if (err || !data) return

      root.capturedText = String(data.text || "")
      root.sourceApp = String(data.app || "")
      root.sourceWindowId = String(data.window_id || "")
      root.capturedLines = typeof data.lines === "number" && data.lines > 0
        ? data.lines
        : Math.max(1, root.capturedText.trim().split(/\r?\n/).length)

      root.query = ""
      root.selectedIndex = 0
      root.runningLabel = ""
      root.resultText = ""
      root.errorMessage = ""
      root.stage = "picking"

      if (root.backend.cliAvailable) {
        root.backend.loadConfig()
      }
      root.opened = true
    })
  }

  function close() {
    delayedCaptureTimer.stop()
    if (root.stage === "running" && root.backend) {
      root.backend.cancelRefineText()
    }
    root.opened = false
  }

  function toggle() {
    if (root.opened) close()
    else open(0)
  }

  function focusForStage() {
    if (!root.opened) return
    Qt.callLater(function() {
      if (!root.opened) return
      if (root.stage === "picking") {
        searchField.forceActiveFocus()
      } else {
        stageKeyScope.forceActiveFocus()
      }
    })
  }

  onStageChanged: focusForStage()

  function activateIndex(idx) {
    if (root.stage !== "picking") return
    if (idx < 0 || idx >= root.items.length) return
    var entry = root.items[idx]
    root.runningLabel = entry.kind === "slash"
      ? entry.key
      : (entry.kind === "custom" ? "custom prompt" : "Polishing")
    root.errorMessage = ""
    root.resultText = ""
    root.stage = "running"

    root.backend.refineText(
      root.capturedText,
      entry.promptArg,
      function(output) {
        if (!root.opened || root.stage !== "running") return
        root.resultText = String(output || "")
        root.stage = "result"
      },
      function(errMsg) {
        if (!root.opened || root.stage !== "running") return
        root.errorMessage = String(errMsg || "Refine failed")
        root.stage = "failed"
      }
    )
  }

  function acceptResult() {
    if (root.stage !== "result") return
    root._pendingPasteText = root.resultText
    root._pendingPasteWindowId = root.sourceWindowId
    root._pendingPasteCopy = !!(root.backend && root.backend.config && root.backend.config.copy_result)
    root.close()
    pasteDispatchTimer.restart()
  }

  function copyResult() {
    if (root.stage !== "result" || !root.backend) return
    root.backend.copyText(root.resultText)
    root.backend.setTransientStatus("success", 1500)
    root.close()
  }

  Timer {
    id: delayedCaptureTimer
    interval: 100
    repeat: false
    onTriggered: root.beginCapture()
  }

  Timer {
    id: pasteDispatchTimer
    interval: 90
    repeat: false
    onTriggered: {
      if (root.backend && root._pendingPasteText.length > 0) {
        root.backend.pasteText(root._pendingPasteText, root._pendingPasteWindowId, root._pendingPasteCopy)
      }
      root._pendingPasteText = ""
      root._pendingPasteWindowId = ""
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
          root.focusForStage()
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
      readonly property real maxCardHeight: Math.max(Style.space(220), panel.height - Style.gapsOut * 2)
      width: Math.min(Style.space(500), Math.max(Style.space(340), panel.width - Style.gapsOut * 2))
      height: Math.min(maxCardHeight, mainCol.implicitHeight + card.contentTopInset + card.contentBottomInset)
      anchors.horizontalCenter: parent.horizontalCenter
      y: Math.min(
        Math.max(Style.gapsOut, Math.round(panel.height * 0.24)),
        Math.max(Style.gapsOut, panel.height - height - Style.gapsOut)
      )
      radius: Style.cornerRadius
      color: root.bg
      borderSpec: root.borderSpec
      padding: Style.space(12)

      MouseArea { anchors.fill: parent; onClicked: {} }

      FocusScope {
        id: stageKeyScope
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset

        Keys.onEscapePressed: {
          if (root.stage === "failed") {
            root.stage = "picking"
          } else {
            root.close()
          }
        }
        Keys.onReturnPressed: {
          if (root.stage === "result") root.acceptResult()
        }
        Keys.onEnterPressed: {
          if (root.stage === "result") root.acceptResult()
        }
        Keys.onTabPressed: {
          if (root.stage === "result") root.acceptResult()
        }
        Keys.onPressed: function(event) {
          if (root.stage === "result" && (event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C) {
            if (resultPane.selectedResultText.length > 0) {
              root.backend.copyText(resultPane.selectedResultText)
            } else {
              root.copyResult()
            }
            event.accepted = true
          }
        }

        ColumnLayout {
          id: mainCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          spacing: Style.space(8)

          // Row 1: Top context bar (picked text preview + source app icon & line badge)
          Rectangle {
            visible: root.previewSnippet.length > 0 || root.capturedLines > 0
            Layout.fillWidth: true
            implicitHeight: Math.max(contextRow.implicitHeight + Style.space(8), Style.space(28))
            radius: Math.max(2, Style.cornerRadius)
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
            border.width: 1
            border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.1)

            RowLayout {
              id: contextRow
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.space(8)
              anchors.rightMargin: Style.space(6)
              spacing: Style.space(8)

              Text {
                Layout.fillWidth: true
                text: root.previewSnippet
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.72)
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideRight
                maximumLineCount: 1
              }

              Rectangle {
                visible: root.capturedLines > 0
                radius: Math.max(2, Style.cornerRadius)
                color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08)
                border.width: 1
                border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
                implicitWidth: badgeRow.implicitWidth + Style.space(10)
                implicitHeight: Math.max(badgeRow.implicitHeight + Style.space(4), Style.space(20))

                RowLayout {
                  id: badgeRow
                  anchors.centerIn: parent
                  spacing: Style.space(5)

                  Image {
                    visible: root.sourceAppIcon.length > 0 && status === Image.Ready
                    source: root.sourceAppIcon
                    Layout.preferredWidth: Style.space(13)
                    Layout.preferredHeight: Style.space(13)
                    sourceSize.width: Style.space(26)
                    sourceSize.height: Style.space(26)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                  }

                  Text {
                    text: root.contextBadgeText
                    color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.78)
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.bodySmall - 1
                  }
                }
              }
            }
          }

          // Row 2: Typo SVG logo + full-width prompt input
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(8)

            Image {
              source: root.typoLogoSource
              Layout.preferredWidth: Style.space(20)
              Layout.preferredHeight: Style.space(20)
              sourceSize.width: Style.space(40)
              sourceSize.height: Style.space(40)
              fillMode: Image.PreserveAspectFit
              smooth: true
            }

            Ui.TextField {
              id: searchField
              Layout.fillWidth: true
              foreground: root.fg
              accent: root.accent
              font.family: root.fontFamily
              enabled: root.stage === "picking"
              opacity: enabled ? 1.0 : 0.65
              placeholderText: "Type a prompt or /key..."
              onTextChanged: {
                root.query = text
                root.selectedIndex = 0
              }
              Keys.onEscapePressed: root.close()
              Keys.onUpPressed: {
                if (root.items.length > 0) {
                  root.selectedIndex = (root.selectedIndex - 1 + root.items.length) % root.items.length
                  listPane.ensureVisible(root.selectedIndex)
                }
              }
              Keys.onDownPressed: {
                if (root.items.length > 0) {
                  root.selectedIndex = (root.selectedIndex + 1) % root.items.length
                  listPane.ensureVisible(root.selectedIndex)
                }
              }
              Keys.onReturnPressed: root.activateIndex(root.selectedIndex)
              Keys.onEnterPressed: root.activateIndex(root.selectedIndex)
              Keys.onPressed: function(event) {
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
                  if (root.items.length > 0) {
                    root.selectedIndex = (root.selectedIndex + 1) % root.items.length
                    listPane.ensureVisible(root.selectedIndex)
                  }
                  event.accepted = true
                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                  if (root.items.length > 0) {
                    root.selectedIndex = (root.selectedIndex - 1 + root.items.length) % root.items.length
                    listPane.ensureVisible(root.selectedIndex)
                  }
                  event.accepted = true
                }
              }
            }
          }

          Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
          }

          // STAGE 1: Fixed-height Picking list (zero jitter while filtering)
          QuickPickListPane {
            id: listPane
            visible: root.stage === "picking"
            Layout.fillWidth: true
            items: root.items
            selectedIndex: root.selectedIndex
            providerLabel: root.backend && root.backend.config ? String(root.backend.config.ai_provider || "typo") : "typo"
            fg: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            onHoveredIndex: function(idx) { root.selectedIndex = idx }
            onActivatedIndex: function(idx) { root.activateIndex(idx) }
          }

          // STAGES 2-4: Running, Result, Failed
          QuickPickResultPane {
            id: resultPane
            visible: root.stage !== "picking"
            Layout.fillWidth: true
            backend: root.backend
            opened: root.opened
            stage: root.stage
            runningLabel: root.runningLabel
            resultText: root.resultText
            errorMessage: root.errorMessage
            bg: root.bg
            fg: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            onAcceptRequested: root.acceptResult()
            onCopyRequested: root.copyResult()
            onDiscardRequested: root.close()
            onBackToPickingRequested: root.stage = "picking"
          }
        }
      }
    }
  }
}

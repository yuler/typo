import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui
import "TextDiff.js" as TextDiff

// Right-hand detail pane for HistoryView.qml (meta bar + peer Original/Polished diff blocks + delete).
Item {
  id: root

  required property var backend
  property var item: null
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  property bool paneFocused: false
  property bool showShortcutHints: true
  property int focusedBlock: 1 // 0 = Original (top), 1 = Polished (bottom)
  property bool originalExpanded: false
  property bool polishedExpanded: false

  property string confirmingDeleteId: ""
  property string copiedId: ""

  signal blockClicked(int blockIndex)

  readonly property string itemId: item ? String(item.id || "") : ""
  readonly property bool confirming: itemId.length > 0 && confirmingDeleteId === itemId
  readonly property bool focusedBlockCollapsible: focusedBlock === 0 ? originalBlock.collapsible : polishedBlock.collapsible
  readonly property bool focusedBlockExpanded: focusedBlock === 0 ? originalExpanded : polishedExpanded

  // Dynamic vertical flex budget so both blocks + ↓ arrow fit simultaneously when collapsed
  readonly property real usableFlexHeight: Math.max(
    Style.space(140),
    detailFlick.height - arrowSlot.implicitHeight - detailCol.spacing * 2
  )
  readonly property real halfFlexHeight: Math.floor(usableFlexHeight / 2)
  readonly property real originalMaxBlockHeight: {
    var origNat = originalBlock.naturalHeight
    var polNat = polishedBlock.naturalHeight
    if (origNat + polNat <= usableFlexHeight) return usableFlexHeight
    if (polNat <= halfFlexHeight) return Math.max(Style.space(76), usableFlexHeight - polNat)
    return halfFlexHeight
  }
  readonly property real polishedMaxBlockHeight: {
    var origNat = originalBlock.naturalHeight
    var polNat = polishedBlock.naturalHeight
    if (origNat + polNat <= usableFlexHeight) return usableFlexHeight
    if (origNat <= halfFlexHeight) return Math.max(Style.space(76), usableFlexHeight - origNat)
    return halfFlexHeight
  }

  clip: true

  function enterFocus() {
    root.focusedBlock = 1
    Qt.callLater(ensureFocusedVisible)
  }

  function moveBlockFocus(delta) {
    // When a block is expanded and content overflows, scroll first before switching blocks at boundaries
    var expanded = root.focusedBlock === 0 ? root.originalExpanded : root.polishedExpanded
    var maxY = Math.max(0, detailFlick.contentHeight - detailFlick.height)
    if (expanded && maxY > 2) {
      var step = Math.max(Style.space(48), Math.round(detailFlick.height * 0.28))
      if (delta > 0) {
        if (detailFlick.contentY < maxY - 2) {
          detailFlick.contentY = Math.min(maxY, detailFlick.contentY + step)
          return
        }
        if (root.focusedBlock === 1) return
      }
      if (delta < 0) {
        if (detailFlick.contentY > 2) {
          detailFlick.contentY = Math.max(0, detailFlick.contentY - step)
          return
        }
        if (root.focusedBlock === 0) return
      }
    }

    var next = Math.max(0, Math.min(1, root.focusedBlock + delta))
    if (next === root.focusedBlock) return
    root.focusedBlock = next
    Qt.callLater(ensureFocusedVisible)
  }

  function toggleFocusedExpand() {
    if (!root.item) return
    if (root.focusedBlock === 0) {
      if (!originalBlock.collapsible) return
      root.originalExpanded = !root.originalExpanded
    } else {
      if (!polishedBlock.collapsible) return
      root.polishedExpanded = !root.polishedExpanded
    }
    Qt.callLater(ensureFocusedVisible)
  }

  function copyFocusedBlock() {
    if (!root.item) return
    if (root.focusedBlock === 0) copyInput()
    else copyResult()
  }

  function ensureFocusedVisible() {
    var target = root.focusedBlock === 0 ? originalBlock : polishedBlock
    if (!target || detailFlick.height <= 0) return
    var maxY = Math.max(0, detailFlick.contentHeight - detailFlick.height)
    if (maxY <= 0) {
      detailFlick.contentY = 0
      return
    }
    if (target.y < detailFlick.contentY) {
      detailFlick.contentY = Math.max(0, Math.min(maxY, target.y))
    } else if (target.y + target.height > detailFlick.contentY + detailFlick.height) {
      var desired = target.height > detailFlick.height
        ? target.y
        : (target.y + target.height - detailFlick.height)
      detailFlick.contentY = Math.max(0, Math.min(maxY, desired))
    }
  }

  function copyResult() {
    if (!root.item) return
    root.backend.copyText(root.item.output || "")
    root.copiedId = root.itemId + ":out"
    copiedResetTimer.restart()
  }

  function copyInput() {
    if (!root.item) return
    root.backend.copyText(root.item.input || "")
    root.copiedId = root.itemId + ":in"
    copiedResetTimer.restart()
  }

  function requestOrConfirmDelete() {
    if (!root.item || root.itemId.length === 0) return
    if (root.confirming) {
      var idToDelete = root.itemId
      root.confirmingDeleteId = ""
      root.backend.deleteHistory(idToDelete)
    } else {
      root.confirmingDeleteId = root.itemId
    }
  }

  function cancelDelete() {
    if (root.confirmingDeleteId.length > 0) {
      root.confirmingDeleteId = ""
      return true
    }
    return false
  }

  readonly property var diffHtml: {
    if (!root.item) return { originalHtml: "", refinedHtml: "" }
    var removedBg = "rgba(239, 68, 68, 0.22)"
    var removedFg = Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55).toString()
    var insertedBg = "rgba(" + Math.round(root.accent.r * 255) + "," + Math.round(root.accent.g * 255) + "," + Math.round(root.accent.b * 255) + ",0.28)"
    return TextDiff.compareHtml(
      String(root.item.input || ""),
      String(root.item.output || ""),
      removedBg,
      removedFg,
      insertedBg
    )
  }

  onItemChanged: {
    confirmingDeleteId = ""
    originalExpanded = false
    polishedExpanded = false
    detailFlick.contentY = 0
  }

  Timer {
    id: copiedResetTimer
    interval: 1500
    repeat: false
    onTriggered: root.copiedId = ""
  }

  function formatTime(iso) {
    if (!iso) return ""
    var d = new Date(iso)
    if (isNaN(d.getTime())) return String(iso)
    function pad(n) { return n < 10 ? "0" + n : String(n) }
    return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate())
      + " " + pad(d.getHours()) + ":" + pad(d.getMinutes())
  }

  function providerLabel(item) {
    if (!item) return ""
    var map = {
      "typo": "Typo Cloud",
      "deepseek": "DeepSeek",
      "bailian": "Alibaba Bailian",
      "ollama": "Ollama",
      "custom": "Custom"
    }
    var provider = item.provider ? (map[item.provider] || String(item.provider)) : ""
    var model = item.model ? String(item.model).trim() : ""
    if (provider && model) return provider + " · " + model
    return provider || model
  }

  component HistoryBlock: Rectangle {
    id: block

    property string title: ""
    property string htmlText: ""
    property string copyKey: ""
    property bool accentTone: false
    property bool focused: false
    property bool expanded: false
    property bool copied: false
    property real maxBlockHeight: Style.space(180)

    readonly property real baseChromeHeight: headerRow.implicitHeight + Style.space(16) + blockCol.spacing
    readonly property real toggleChromeHeight: togglePill.implicitHeight + blockCol.spacing
    readonly property real naturalHeight: baseChromeHeight + textBody.implicitHeight
    readonly property bool collapsible: naturalHeight > maxBlockHeight + 2
    readonly property real collapsedBodyHeight: Math.max(
      Style.space(24),
      maxBlockHeight - baseChromeHeight - toggleChromeHeight
    )

    signal activated()
    signal copyRequested()
    signal toggleExpandRequested()

    Layout.fillWidth: true
    implicitHeight: (collapsible && !expanded)
      ? maxBlockHeight
      : (naturalHeight + (collapsible ? toggleChromeHeight : 0))
    radius: Math.max(2, Style.cornerRadius)
    color: {
      if (focused) {
        return accentTone
          ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.13)
          : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.08)
      }
      return accentTone
        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.06)
        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.04)
    }
    border.width: 1
    border.color: {
      if (focused) return root.accent
      return accentTone
        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.24)
        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
    }

    // Left accent stripe when focused via keyboard/click
    Rectangle {
      visible: block.focused
      anchors.left: parent.left
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.margins: 1
      width: 3
      radius: Math.max(1, block.radius - 1)
      color: root.accent
    }

    MouseArea {
      anchors.fill: parent
      onClicked: block.activated()
    }

    ColumnLayout {
      id: blockCol
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(8)
      spacing: Style.space(6)

      RowLayout {
        id: headerRow
        Layout.fillWidth: true
        spacing: Style.space(6)

        Text {
          text: block.title
          color: block.focused || block.accentTone
            ? root.accent
            : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.65)
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall - 1
          font.bold: true
        }

        Item { Layout.fillWidth: true }

        KeyHint {
          keys: block.copyKey
          label: block.copied ? "Copied!" : "Copy"
          interactive: true
          primary: block.copied
          showKeycap: root.showShortcutHints
          fg: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          onClicked: {
            block.activated()
            block.copyRequested()
          }
        }
      }

      Item {
        Layout.fillWidth: true
        Layout.preferredHeight: (block.collapsible && !block.expanded)
          ? block.collapsedBodyHeight
          : textBody.implicitHeight
        clip: true

        TextEdit {
          id: textBody
          width: parent.width
          textFormat: TextEdit.RichText
          text: block.htmlText
          readOnly: true
          activeFocusOnPress: false
          selectByMouse: true
          wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere
          color: block.accentTone ? root.fg : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.88)
          selectionColor: root.accent
          selectedTextColor: Color.menu.background
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
        }

        // Subtle fade at the bottom when collapsed
        Rectangle {
          visible: block.collapsible && !block.expanded
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          height: Math.min(Style.space(24), parent.height * 0.45)
          gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(Color.menu.background.r, Color.menu.background.g, Color.menu.background.b, 0.88) }
          }
        }
      }

      RowLayout {
        visible: block.collapsible
        Layout.fillWidth: true
        spacing: Style.space(4)

        Item { Layout.fillWidth: true }

        Rectangle {
          id: togglePill
          radius: Math.max(2, Style.cornerRadius)
          color: toggleMouse.containsMouse
            ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
            : "transparent"
          implicitWidth: toggleLabel.implicitWidth + Style.space(10)
          implicitHeight: toggleLabel.implicitHeight + Style.space(4)

          Text {
            id: toggleLabel
            anchors.centerIn: parent
            text: block.expanded ? "Show less ▴" : "More ▾"
            color: root.accent
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall - 1
            font.bold: true
          }

          MouseArea {
            id: toggleMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              block.activated()
              block.toggleExpandRequested()
            }
          }
        }
      }
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space(10)

    Item {
      visible: !root.item
      Layout.fillWidth: true
      Layout.fillHeight: true

      Text {
        anchors.centerIn: parent
        text: "Select a record to inspect"
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.5)
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }
    }

    // Meta bar
    RowLayout {
      visible: !!root.item
      Layout.fillWidth: true
      spacing: Style.space(8)

      Rectangle {
        radius: Math.max(2, Style.cornerRadius)
        color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
        implicitWidth: detailKeyLabel.implicitWidth + Style.space(10)
        implicitHeight: detailKeyLabel.implicitHeight + Style.space(4)

        Text {
          id: detailKeyLabel
          anchors.centerIn: parent
          text: root.item ? String(root.item.prompt_key || "/default") : "/default"
          color: root.accent
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }
      }

      Text {
        text: root.item ? root.formatTime(root.item.created_at) : ""
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.65)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }

      Text {
        readonly property string label: root.providerLabel(root.item)
        visible: label.length > 0
        text: "· " + label
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }

      Text {
        visible: root.item && typeof root.item.duration_ms === "number"
        text: root.item ? ("· " + (root.item.duration_ms || 0) + "ms") : ""
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.5)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }

      Item { Layout.fillWidth: true }
    }

    // Scrollable peer diff blocks (Original ↓ Polished)
    Flickable {
      id: detailFlick
      visible: !!root.item
      Layout.fillWidth: true
      Layout.fillHeight: true
      contentWidth: width
      contentHeight: detailCol.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      ColumnLayout {
        id: detailCol
        width: detailFlick.width
        spacing: Style.space(6)

        HistoryBlock {
          id: originalBlock
          title: "ORIGINAL"
          htmlText: root.diffHtml.originalHtml
          copyKey: root.paneFocused ? (root.focusedBlock === 0 ? "c" : "") : "⇧C"
          accentTone: false
          focused: root.paneFocused && root.focusedBlock === 0
          expanded: root.originalExpanded
          copied: root.copiedId === (root.itemId + ":in")
          maxBlockHeight: root.originalMaxBlockHeight
          onActivated: {
            root.focusedBlock = 0
            root.blockClicked(0)
          }
          onCopyRequested: root.copyInput()
          onToggleExpandRequested: {
            root.originalExpanded = !root.originalExpanded
            Qt.callLater(root.ensureFocusedVisible)
          }
        }

        // Direction indicator: Original -> Polished
        Item {
          id: arrowSlot
          Layout.fillWidth: true
          implicitHeight: directionArrow.implicitHeight + Style.space(2)

          Text {
            id: directionArrow
            anchors.centerIn: parent
            text: "↓"
            color: root.paneFocused
              ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.85)
              : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.45)
            font.family: root.fontFamily
            font.pixelSize: Style.font.body + 1
            font.bold: true
          }
        }

        HistoryBlock {
          id: polishedBlock
          title: "POLISHED"
          htmlText: root.diffHtml.refinedHtml
          copyKey: root.paneFocused ? (root.focusedBlock === 1 ? "c" : "") : "c"
          accentTone: true
          focused: root.paneFocused && root.focusedBlock === 1
          expanded: root.polishedExpanded
          copied: root.copiedId === (root.itemId + ":out")
          maxBlockHeight: root.polishedMaxBlockHeight
          onActivated: {
            root.focusedBlock = 1
            root.blockClicked(1)
          }
          onCopyRequested: root.copyResult()
          onToggleExpandRequested: {
            root.polishedExpanded = !root.polishedExpanded
            Qt.callLater(root.ensureFocusedVisible)
          }
        }
      }
    }

    // Bottom action bar
    RowLayout {
      visible: !!root.item
      Layout.fillWidth: true
      spacing: Style.space(6)

      Item { Layout.fillWidth: true }

      KeyHint {
        visible: !root.confirming
        keys: "d"
        label: "Delete"
        interactive: true
        danger: true
        showKeycap: root.showShortcutHints
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        onClicked: root.requestOrConfirmDelete()
      }

      KeyHint {
        visible: root.confirming
        keys: "d"
        label: "Confirm Delete"
        interactive: true
        primary: true
        danger: true
        showKeycap: root.showShortcutHints
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        onClicked: root.requestOrConfirmDelete()
      }

      KeyHint {
        visible: root.confirming
        keys: "Esc"
        label: "Cancel"
        interactive: true
        showKeycap: root.showShortcutHints
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        onClicked: root.cancelDelete()
      }
    }
  }
}

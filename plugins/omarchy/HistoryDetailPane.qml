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

  clip: true

  function enterFocus() {
    root.focusedBlock = 1
    Qt.callLater(ensureFocusedVisible)
  }

  function moveBlockFocus(delta) {
    var next = Math.max(0, Math.min(1, root.focusedBlock + delta))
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

  component HistoryBlock: Rectangle {
    id: block

    property string title: ""
    property string htmlText: ""
    property bool accentTone: false
    property bool focused: false
    property bool expanded: false
    property bool copied: false
    property real collapsedMaxHeight: Style.space(132)

    readonly property bool collapsible: textBody.implicitHeight > collapsedMaxHeight + 4

    signal activated()
    signal copyRequested()
    signal toggleExpandRequested()

    Layout.fillWidth: true
    implicitHeight: blockCol.implicitHeight + Style.space(16)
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

        Ui.Button {
          text: block.copied ? "Copied!" : "Copy"
          bordered: true
          selected: block.copied
          foreground: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall - 1
          onClicked: {
            block.activated()
            block.copyRequested()
          }
        }
      }

      Item {
        Layout.fillWidth: true
        Layout.preferredHeight: (block.collapsible && !block.expanded)
          ? block.collapsedMaxHeight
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
          height: Style.space(28)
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
          accentTone: false
          focused: root.paneFocused && root.focusedBlock === 0
          expanded: root.originalExpanded
          copied: root.copiedId === (root.itemId + ":in")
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
          accentTone: true
          focused: root.paneFocused && root.focusedBlock === 1
          expanded: root.polishedExpanded
          copied: root.copiedId === (root.itemId + ":out")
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

      Ui.Button {
        visible: !root.confirming
        text: "Delete"
        bordered: true
        foreground: "#fca5a5"
        accent: "#ef4444"
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        onClicked: root.requestOrConfirmDelete()
      }

      Ui.Button {
        visible: root.confirming
        text: "Confirm Delete"
        bordered: true
        selected: true
        foreground: "#fecaca"
        accent: "#ef4444"
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        onClicked: root.requestOrConfirmDelete()
      }

      Ui.Button {
        visible: root.confirming
        text: "Cancel"
        bordered: true
        foreground: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        onClicked: root.cancelDelete()
      }
    }
  }
}

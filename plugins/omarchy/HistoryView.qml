import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui

// List pane lives in HistoryListPane.qml; detail pane in HistoryDetailPane.qml; skeleton in HistorySkeleton.qml.
Item {
  id: root

  required property var backend
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  signal openSettingsRequested()

  property string searchQuery: ""
  property string selectedId: ""
  property bool detailFocused: false
  property bool showShortcutHints: true

  readonly property bool isTextInputFocused: listPane.isTextInputFocused
  readonly property bool isConfirmingDelete: detailPane.confirming
  readonly property bool focusedBlockCollapsible: detailPane.focusedBlockCollapsible
  readonly property bool focusedBlockExpanded: detailPane.focusedBlockExpanded

  clip: true

  readonly property var filteredItems: {
    var all = (root.backend && Array.isArray(root.backend.historyItems)) ? root.backend.historyItems : []
    var q = String(root.searchQuery || "").trim().toLowerCase()
    if (!q) return all
    var out = []
    for (var i = 0; i < all.length; i++) {
      var item = all[i]
      if (!item) continue
      var hay = (
        String(item.prompt_key || "/default") + " "
        + String(item.input || "") + " "
        + String(item.output || "")
      ).toLowerCase()
      if (hay.indexOf(q) !== -1) out.push(item)
    }
    return out
  }

  readonly property int selectedIndex: {
    var list = root.filteredItems
    if (list.length === 0) return -1
    for (var i = 0; i < list.length; i++) {
      if (String(list[i].id || "") === root.selectedId) return i
    }
    return 0
  }

  readonly property var selectedItem: {
    var idx = root.selectedIndex
    return (idx >= 0 && idx < root.filteredItems.length) ? root.filteredItems[idx] : null
  }

  onFilteredItemsChanged: {
    if (filteredItems.length === 0) {
      selectedId = ""
      detailFocused = false
      return
    }
    var found = false
    for (var i = 0; i < filteredItems.length; i++) {
      if (String(filteredItems[i].id || "") === selectedId) {
        found = true
        break
      }
    }
    if (!found) {
      selectedId = String(filteredItems[0].id || "")
    }
  }

  function enterDetailFocus() {
    if (!root.selectedItem) return false
    root.detailFocused = true
    detailPane.enterFocus()
    return true
  }

  function maybeLoadMore() {
    if (!root.backend || !root.backend.authStatus.logged_in) return
    if (root.backend.historyLoading || root.backend.historyNextPage <= 0) return
    root.backend.loadHistory(root.backend.historyNextPage, true)
  }

  function moveSelection(delta) {
    var list = root.filteredItems
    if (list.length === 0) return
    var cur = root.selectedIndex >= 0 ? root.selectedIndex : 0
    var next = Math.max(0, Math.min(list.length - 1, cur + delta))
    root.selectedId = String(list[next].id || "")
    listPane.positionAtIndex(next)
    if (delta > 0 && next >= list.length - 3) {
      maybeLoadMore()
    }
  }

  function focusSearch() {
    if (!root.backend || !root.backend.authStatus.logged_in) return false
    root.detailFocused = false
    listPane.focusSearch()
    return true
  }

  function handleEscape() {
    if (detailPane.cancelDelete()) return true
    if (root.detailFocused) {
      root.detailFocused = false
      return true
    }
    return listPane.handleEscape()
  }

  function handleKey(event, inTextInput) {
    if (!root.backend || !root.backend.authStatus.logged_in) return false
    var ctrl = !!(event.modifiers & Qt.ControlModifier)
    var shift = !!(event.modifiers & Qt.ShiftModifier)
    var alt = !!(event.modifiers & Qt.AltModifier)

    // Ctrl shortcuts work even when filterField has focus
    if (ctrl && !alt) {
      if (event.key === Qt.Key_F) {
        return focusSearch()
      }
      if (event.key === Qt.Key_R) {
        if (!root.backend.historyLoading) root.backend.loadHistory(1, false)
        return true
      }
      if (event.key === Qt.Key_N) {
        if (root.detailFocused) detailPane.moveBlockFocus(1)
        else moveSelection(1)
        return true
      }
      if (event.key === Qt.Key_P) {
        if (root.detailFocused) detailPane.moveBlockFocus(-1)
        else moveSelection(-1)
        return true
      }
    }

    if (inTextInput) return false

    if (root.detailFocused) {
      if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab
          || (!ctrl && !shift && !alt && (event.key === Qt.Key_H || event.key === Qt.Key_Tab))) {
        root.detailFocused = false
        return true
      }
      if (event.key === Qt.Key_Up || (!ctrl && !shift && !alt && event.key === Qt.Key_K)) {
        detailPane.moveBlockFocus(-1)
        return true
      }
      if (event.key === Qt.Key_Down || (!ctrl && !shift && !alt && event.key === Qt.Key_J)) {
        detailPane.moveBlockFocus(1)
        return true
      }
      if (!ctrl && !shift && !alt && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
        if (detailPane.confirming) detailPane.requestOrConfirmDelete()
        else detailPane.toggleFocusedExpand()
        return true
      }
      if (!ctrl && !shift && !alt && event.key === Qt.Key_Space) {
        detailPane.toggleFocusedExpand()
        return true
      }
      if (!ctrl && !shift && !alt && event.key === Qt.Key_C) {
        detailPane.copyFocusedBlock()
        return true
      }
      if ((!ctrl && !shift && !alt && event.key === Qt.Key_D) || event.key === Qt.Key_Delete) {
        detailPane.requestOrConfirmDelete()
        return true
      }
      if (!ctrl && !alt && event.key === Qt.Key_Slash) {
        return focusSearch()
      }
      if (!ctrl && !shift && !alt && event.key === Qt.Key_R) {
        if (!root.backend.historyLoading) root.backend.loadHistory(1, false)
        return true
      }
      return false
    }

    if (event.key === Qt.Key_Right
        || (!ctrl && !shift && !alt && (event.key === Qt.Key_L || event.key === Qt.Key_Tab))) {
      return enterDetailFocus()
    }
    if (event.key === Qt.Key_Up || (!ctrl && !shift && !alt && event.key === Qt.Key_K)) {
      moveSelection(-1)
      return true
    }
    if (event.key === Qt.Key_Down || (!ctrl && !shift && !alt && event.key === Qt.Key_J)) {
      moveSelection(1)
      return true
    }
    if (!ctrl && !alt && event.key === Qt.Key_Slash) {
      return focusSearch()
    }
    if (!ctrl && !shift && !alt && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
      if (detailPane.confirming) detailPane.requestOrConfirmDelete()
      else detailPane.copyResult()
      return true
    }
    if (!ctrl && !shift && !alt && event.key === Qt.Key_C) {
      detailPane.copyResult()
      return true
    }
    if (!ctrl && shift && !alt && event.key === Qt.Key_C) {
      detailPane.copyInput()
      return true
    }
    if ((!ctrl && !shift && !alt && event.key === Qt.Key_D) || event.key === Qt.Key_Delete) {
      detailPane.requestOrConfirmDelete()
      return true
    }
    if (!ctrl && !shift && !alt && event.key === Qt.Key_R) {
      if (!root.backend.historyLoading) root.backend.loadHistory(1, false)
      return true
    }
    return false
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space(10)

    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      Text {
        text: {
          if (!root.backend.authStatus.logged_in) return "Completion History"
          var total = root.backend.historyTotalCount
          return total >= 0 ? ("Completion History (" + total + ")") : "Completion History"
        }
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        Layout.fillWidth: true
      }

      KeyHint {
        visible: root.backend.authStatus.logged_in
        keys: "r"
        label: root.backend.historyLoading ? "Loading..." : "Refresh"
        interactive: true
        showKeycap: root.showShortcutHints
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        enabled: !root.backend.historyLoading
        onClicked: root.backend.loadHistory(1, false)
      }
    }

    // Signed out empty state
    Item {
      visible: !root.backend.authStatus.logged_in
      Layout.fillWidth: true
      Layout.fillHeight: true

      ColumnLayout {
        anchors.centerIn: parent
        spacing: Style.space(10)
        width: Math.min(parent.width - Style.space(32), Style.space(380))

        Text {
          text: "Sign in to view server-side completion history."
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.78)
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
          Layout.fillWidth: true
        }

        Ui.Button {
          Layout.alignment: Qt.AlignHCenter
          text: "Sign In in Settings"
          bordered: true
          selected: true
          foreground: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          onClicked: root.openSettingsRequested()
        }
      }
    }

    // Error banner
    Rectangle {
      visible: root.backend.authStatus.logged_in && root.backend.historyError.length > 0
      Layout.fillWidth: true
      implicitHeight: errText.implicitHeight + Style.space(12)
      radius: Math.max(2, Style.cornerRadius)
      color: Qt.rgba(0.94, 0.27, 0.27, 0.14)
      border.width: 1
      border.color: Qt.rgba(0.94, 0.27, 0.27, 0.45)

      Text {
        id: errText
        anchors.fill: parent
        anchors.margins: Style.space(6)
        text: root.backend.historyError
        color: "#fca5a5"
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.Wrap
      }
    }

    // Initial loading skeleton shimmer
    HistorySkeleton {
      visible: root.backend.authStatus.logged_in && root.backend.historyLoading && root.backend.historyItems.length === 0
      Layout.fillWidth: true
      Layout.fillHeight: true
      fg: root.fg
      accent: root.accent
    }

    // Empty history state
    Item {
      visible: root.backend.authStatus.logged_in && !root.backend.historyLoading && root.backend.historyItems.length === 0 && root.backend.historyError.length === 0
      Layout.fillWidth: true
      Layout.fillHeight: true

      Text {
        anchors.centerIn: parent
        text: "No completion history yet."
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.6)
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
      }
    }

    // Master-Detail two-column layout (~38% list / ~62% detail, strictly clipped)
    RowLayout {
      id: splitRow
      visible: root.backend.authStatus.logged_in && root.backend.historyItems.length > 0
      Layout.fillWidth: true
      Layout.fillHeight: true
      spacing: Style.space(12)
      clip: true

      readonly property real leftPaneWidth: Math.max(
        Style.space(240),
        Math.min(Style.space(380), Math.round(width * 0.38))
      )

      // LEFT PANE
      HistoryListPane {
        id: listPane
        Layout.fillWidth: false
        Layout.preferredWidth: splitRow.leftPaneWidth
        Layout.minimumWidth: splitRow.leftPaneWidth
        Layout.maximumWidth: splitRow.leftPaneWidth
        Layout.fillHeight: true
        backend: root.backend
        items: root.filteredItems
        selectedId: root.selectedId
        selectedIndex: root.selectedIndex
        detailFocused: root.detailFocused
        showShortcutHints: root.showShortcutHints
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        onSearchQueryChanged: function(query) { root.searchQuery = query }
        onItemSelected: function(itemId) {
          root.detailFocused = false
          root.selectedId = itemId
        }
        onMoveRequested: function(delta) { root.moveSelection(delta) }
        onCopyResultRequested: detailPane.copyResult()
        onLoadMoreRequested: root.maybeLoadMore()
      }

      // Vertical divider
      Rectangle {
        Layout.fillWidth: false
        Layout.preferredWidth: 1
        Layout.minimumWidth: 1
        Layout.maximumWidth: 1
        Layout.fillHeight: true
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
      }

      // RIGHT PANE
      HistoryDetailPane {
        id: detailPane
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: Math.max(0, splitRow.width - splitRow.leftPaneWidth - splitRow.spacing * 2 - 1)
        backend: root.backend
        item: root.selectedItem
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        paneFocused: root.detailFocused
        showShortcutHints: root.showShortcutHints
        onBlockClicked: function() {
          root.detailFocused = true
        }
      }
    }
  }
}

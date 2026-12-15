import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui

// Left-hand searchable, incrementally paginated history list for HistoryView.qml.
ColumnLayout {
  id: root

  required property var backend
  property var items: []
  property string selectedId: ""
  property int selectedIndex: -1
  property bool detailFocused: false
  property bool showShortcutHints: true
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  signal searchQueryChanged(string query)
  signal itemSelected(string itemId)
  signal moveRequested(int delta)
  signal copyResultRequested()
  signal loadMoreRequested()

  readonly property bool isTextInputFocused: filterField.activeFocus

  spacing: Style.space(8)
  clip: true

  ListModel {
    id: historyModel
  }

  function singleLineSummary(item) {
    var raw = String((item && (item.output || item.input)) || "")
    return raw.replace(/\s+/g, " ").trim()
  }

  function formatShortTime(iso) {
    if (!iso) return ""
    var d = new Date(iso)
    if (isNaN(d.getTime())) return String(iso)
    function pad(n) { return n < 10 ? "0" + n : String(n) }
    var now = new Date()
    var sameDay = d.getFullYear() === now.getFullYear()
      && d.getMonth() === now.getMonth()
      && d.getDate() === now.getDate()
    if (sameDay) return pad(d.getHours()) + ":" + pad(d.getMinutes())
    return pad(d.getMonth() + 1) + "-" + pad(d.getDate()) + " " + pad(d.getHours()) + ":" + pad(d.getMinutes())
  }

  function makeRowObj(item) {
    return {
      itemId: String((item && item.id) || ""),
      promptKey: String((item && item.prompt_key) || "/default"),
      createdAt: String((item && item.created_at) || ""),
      summary: root.singleLineSummary(item)
    }
  }

  function syncModel() {
    var list = Array.isArray(root.items) ? root.items : []
    var curCount = historyModel.count

    // Fast path 1: pure append (pagination) -> append tail only so ListView never resets scroll
    if (list.length >= curCount && curCount > 0) {
      var prefixMatch = true
      for (var i = 0; i < curCount; i++) {
        if (historyModel.get(i).itemId !== String((list[i] && list[i].id) || "")) {
          prefixMatch = false
          break
        }
      }
      if (prefixMatch) {
        for (var j = curCount; j < list.length; j++) {
          historyModel.append(makeRowObj(list[j]))
        }
        return
      }
    }

    // Fast path 2: single item removed (delete) -> remove in place without resetting scroll
    if (list.length === curCount - 1 && curCount > 0) {
      var removedIdx = -1
      var li = 0
      for (var k = 0; k < curCount; k++) {
        if (li < list.length && historyModel.get(k).itemId === String((list[li] && list[li].id) || "")) {
          li++
        } else if (removedIdx === -1) {
          removedIdx = k
        } else {
          removedIdx = -2
          break
        }
      }
      if (removedIdx >= 0 && li === list.length) {
        historyModel.remove(removedIdx)
        return
      }
    }

    // Fallback: full replace (initial load, filter query change, refresh)
    historyModel.clear()
    for (var m = 0; m < list.length; m++) {
      historyModel.append(makeRowObj(list[m]))
    }
  }

  function positionAtIndex(idx) {
    if (idx >= 0 && idx < historyModel.count) {
      historyList.positionViewAtIndex(idx, ListView.Contain)
    }
  }

  function focusSearch() {
    filterField.forceActiveFocus()
    filterField.selectAll()
  }

  function handleEscape() {
    if (filterField.activeFocus) {
      if (filterField.text.length > 0) {
        filterField.text = ""
      } else {
        filterField.focus = false
      }
      return true
    }
    if (filterField.text.length > 0) {
      filterField.text = ""
      return true
    }
    return false
  }

  Component.onCompleted: syncModel()
  onItemsChanged: syncModel()

  Ui.TextField {
    id: filterField
    Layout.fillWidth: true
    foreground: root.fg
    accent: root.accent
    font.family: root.fontFamily
    placeholderText: root.showShortcutHints ? "Filter history... (/)" : "Filter history..."
    onTextChanged: root.searchQueryChanged(text)
    Keys.onUpPressed: root.moveRequested(-1)
    Keys.onDownPressed: root.moveRequested(1)
    Keys.onReturnPressed: root.copyResultRequested()
    Keys.onEnterPressed: root.copyResultRequested()
  }

  Item {
    visible: historyModel.count === 0
    Layout.fillWidth: true
    Layout.fillHeight: true

    Text {
      anchors.centerIn: parent
      text: "No matching records"
      color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55)
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }

  ListView {
    id: historyList
    visible: historyModel.count > 0
    Layout.fillWidth: true
    Layout.fillHeight: true
    clip: true
    spacing: Style.space(4)
    boundsBehavior: Flickable.StopAtBounds
    model: historyModel

    onContentYChanged: {
      if (contentHeight > height && contentY + height >= contentHeight - Style.space(80)) {
        root.loadMoreRequested()
      }
    }
    onAtYEndChanged: {
      if (atYEnd && contentHeight > height) {
        root.loadMoreRequested()
      }
    }

    delegate: Rectangle {
      id: listRow
      required property int index
      required property string itemId
      required property string promptKey
      required property string createdAt
      required property string summary
      readonly property bool selected: index === root.selectedIndex

      width: historyList.width
      height: rowCol.implicitHeight + Style.space(14)
      radius: Math.max(2, Style.cornerRadius)
      color: selected
        ? (root.detailFocused ? Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.08) : Style.selectionFillFor(root.fg, root.accent))
        : (rowMouse.containsMouse ? Style.hoverFillFor(root.fg, root.accent) : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.03))
      border.width: 1
      border.color: selected
        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, root.detailFocused ? 0.3 : 0.55)
        : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.1)

      ColumnLayout {
        id: rowCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: Style.space(8)
        anchors.rightMargin: Style.space(8)
        spacing: Style.space(4)

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(6)

          Rectangle {
            radius: Math.max(2, Style.cornerRadius)
            color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
            implicitWidth: rowKeyLabel.implicitWidth + Style.space(8)
            implicitHeight: rowKeyLabel.implicitHeight + Style.space(2)

            Text {
              id: rowKeyLabel
              anchors.centerIn: parent
              text: listRow.promptKey
              color: root.accent
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall - 1
              font.bold: true
            }
          }

          Item { Layout.fillWidth: true }

          Text {
            text: root.formatShortTime(listRow.createdAt)
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.5)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall - 1
          }
        }

        Text {
          Layout.fillWidth: true
          text: listRow.summary
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, listRow.selected ? 0.95 : 0.78)
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.Wrap
          maximumLineCount: 2
          elide: Text.ElideRight
        }
      }

      MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.itemSelected(listRow.itemId)
      }
    }
  }

  // Constant-height pagination strip while more pages exist (avoids list resize jitter)
  RowLayout {
    visible: historyModel.count > 0 && root.backend.historyNextPage > 0
    Layout.fillWidth: true
    spacing: Style.space(6)

    Item { Layout.fillWidth: true }

    Ui.Button {
      text: root.backend.historyLoading
        ? "Loading more..."
        : ("Load More (" + root.backend.historyItems.length + "/" + root.backend.historyTotalCount + ")")
      bordered: true
      foreground: root.fg
      accent: root.accent
      fontFamily: root.fontFamily
      fontSize: Style.font.bodySmall - 1
      enabled: !root.backend.historyLoading
      onClicked: root.loadMoreRequested()
    }

    Item { Layout.fillWidth: true }
  }
}

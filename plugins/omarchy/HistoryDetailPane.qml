import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui
import "TextDiff.js" as TextDiff

// Right-hand detail pane for HistoryView.qml (meta bar + word-level diff + actions).
Item {
  id: root

  required property var backend
  property var item: null
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  property string confirmingDeleteId: ""
  property string copiedId: ""

  readonly property string itemId: item ? String(item.id || "") : ""
  readonly property bool confirming: itemId.length > 0 && confirmingDeleteId === itemId

  clip: true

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

    // Scrollable diff sections (Polished + Original)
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
        spacing: Style.space(10)

        Rectangle {
          Layout.fillWidth: true
          implicitHeight: polishedCol.implicitHeight + Style.space(16)
          radius: Math.max(2, Style.cornerRadius)
          color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.07)
          border.width: 1
          border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.22)

          ColumnLayout {
            id: polishedCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(8)
            spacing: Style.space(6)

            Text {
              text: "POLISHED"
              color: root.accent
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall - 1
              font.bold: true
            }

            TextEdit {
              Layout.fillWidth: true
              Layout.minimumWidth: 0
              textFormat: TextEdit.RichText
              text: root.diffHtml.refinedHtml
              readOnly: true
              selectByMouse: true
              wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere
              color: root.fg
              selectionColor: root.accent
              selectedTextColor: Color.menu.background
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }
        }

        Rectangle {
          Layout.fillWidth: true
          implicitHeight: originalCol.implicitHeight + Style.space(16)
          radius: Math.max(2, Style.cornerRadius)
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.04)
          border.width: 1
          border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12)

          ColumnLayout {
            id: originalCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Style.space(8)
            spacing: Style.space(6)

            Text {
              text: "ORIGINAL"
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55)
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall - 1
              font.bold: true
            }

            TextEdit {
              Layout.fillWidth: true
              Layout.minimumWidth: 0
              textFormat: TextEdit.RichText
              text: root.diffHtml.originalHtml
              readOnly: true
              selectByMouse: true
              wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.85)
              selectionColor: root.accent
              selectedTextColor: Color.menu.background
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
            }
          }
        }
      }
    }

    // Bottom action bar
    RowLayout {
      visible: !!root.item
      Layout.fillWidth: true
      spacing: Style.space(6)

      Ui.Button {
        text: root.copiedId === (root.itemId + ":out") ? "Copied!" : "Copy Result"
        bordered: true
        selected: true
        foreground: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        onClicked: root.copyResult()
      }

      Ui.Button {
        text: root.copiedId === (root.itemId + ":in") ? "Copied!" : "Copy Input"
        bordered: true
        foreground: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
        onClicked: root.copyInput()
      }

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

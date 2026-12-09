import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui

Item {
  id: root

  required property var backend
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  signal openSettingsRequested()

  property string confirmingDeleteId: ""
  property string copiedId: ""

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

      Ui.Button {
        visible: root.backend.authStatus.logged_in
        text: root.backend.historyLoading ? "Loading..." : "Refresh"
        bordered: true
        foreground: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        fontSize: Style.font.bodySmall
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

    // History list
    ListView {
      id: historyList
      visible: root.backend.authStatus.logged_in && root.backend.historyItems.length > 0
      Layout.fillWidth: true
      Layout.fillHeight: true
      clip: true
      spacing: Style.space(8)
      boundsBehavior: Flickable.StopAtBounds
      model: root.backend.historyItems

      delegate: Rectangle {
        id: itemCard
        required property var modelData
        readonly property string itemId: String(modelData.id || "")
        readonly property bool confirming: root.confirmingDeleteId === itemId

        width: historyList.width
        height: cardCol.implicitHeight + Style.space(16)
        radius: Math.max(2, Style.cornerRadius)
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.05)
        border.width: 1
        border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)

        ColumnLayout {
          id: cardCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(8)
          spacing: Style.space(6)

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(8)

            Rectangle {
              radius: Math.max(2, Style.cornerRadius)
              color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
              implicitWidth: keyLabel.implicitWidth + Style.space(10)
              implicitHeight: keyLabel.implicitHeight + Style.space(4)

              Text {
                id: keyLabel
                anchors.centerIn: parent
                text: String(itemCard.modelData.prompt_key || "/default")
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }
            }

            Text {
              text: root.formatTime(itemCard.modelData.created_at)
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.55)
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
              Layout.fillWidth: true
            }

            Text {
              visible: typeof itemCard.modelData.duration_ms === "number"
              text: (itemCard.modelData.duration_ms || 0) + "ms"
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.5)
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          Text {
            Layout.fillWidth: true
            text: String(itemCard.modelData.output || "")
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
          }

          Text {
            Layout.fillWidth: true
            text: "Input: " + String(itemCard.modelData.input || "")
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.6)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
          }

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(6)

            Ui.Button {
              text: root.copiedId === (itemCard.itemId + ":out") ? "Copied!" : "Copy Result"
              bordered: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: {
                root.backend.copyText(itemCard.modelData.output || "")
                root.copiedId = itemCard.itemId + ":out"
                copiedResetTimer.restart()
              }
            }

            Ui.Button {
              text: root.copiedId === (itemCard.itemId + ":in") ? "Copied!" : "Copy Input"
              bordered: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: {
                root.backend.copyText(itemCard.modelData.input || "")
                root.copiedId = itemCard.itemId + ":in"
                copiedResetTimer.restart()
              }
            }

            Item { Layout.fillWidth: true }

            Ui.Button {
              visible: !itemCard.confirming
              text: "Delete"
              bordered: true
              foreground: "#fca5a5"
              accent: "#ef4444"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: root.confirmingDeleteId = itemCard.itemId
            }

            Ui.Button {
              visible: itemCard.confirming
              text: "Confirm Delete"
              bordered: true
              selected: true
              foreground: "#fecaca"
              accent: "#ef4444"
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: {
                root.confirmingDeleteId = ""
                root.backend.deleteHistory(itemCard.itemId)
              }
            }

            Ui.Button {
              visible: itemCard.confirming
              text: "Cancel"
              bordered: true
              foreground: root.fg
              accent: root.accent
              fontFamily: root.fontFamily
              fontSize: Style.font.bodySmall
              onClicked: root.confirmingDeleteId = ""
            }
          }
        }
      }

      footer: Item {
        width: historyList.width
        height: root.backend.historyNextPage > 0 ? Style.space(44) : 0
        visible: root.backend.historyNextPage > 0

        Ui.Button {
          anchors.centerIn: parent
          text: root.backend.historyLoading ? "Loading..." : "Load More"
          bordered: true
          foreground: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          enabled: !root.backend.historyLoading
          onClicked: root.backend.loadHistory(root.backend.historyNextPage, true)
        }
      }
    }
  }
}

import QtQuick
import QtQuick.Layouts
import qs.Commons

// Picking stage prompt list and footer key hints for QuickPickOverlay.qml.
ColumnLayout {
  id: root

  property var items: []
  property int selectedIndex: 0
  property string providerLabel: "typo"
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  signal hoveredIndex(int index)
  signal activatedIndex(int index)

  function ensureVisible(index) {
    if (index >= 0 && index < listView.count) {
      listView.positionViewAtIndex(index, ListView.Contain)
    }
  }

  spacing: Style.space(8)

  ListView {
    id: listView
    Layout.fillWidth: true
    Layout.preferredHeight: Style.space(260)
    clip: true
    spacing: Style.space(3)
    model: root.items
    boundsBehavior: Flickable.StopAtBounds

    delegate: Rectangle {
      id: row
      required property var modelData
      required property int index
      readonly property bool selected: index === root.selectedIndex

      width: listView.width
      height: rowCol.implicitHeight + Style.space(12)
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
        anchors.leftMargin: Style.space(8)
        anchors.rightMargin: Style.space(8)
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
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.52)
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
            font.bold: true
          }
        }

        Text {
          Layout.fillWidth: true
          text: row.modelData.description
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.7)
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
          maximumLineCount: 1
        }
      }

      MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.hoveredIndex(row.index)
        onClicked: root.activatedIndex(row.index)
      }
    }
  }

  RowLayout {
    Layout.fillWidth: true
    spacing: Style.space(12)

    KeyHint {
      keys: "↑↓"
      label: "Choose"
      fg: root.fg
      accent: root.accent
      fontFamily: root.fontFamily
    }

    KeyHint {
      keys: "↵"
      label: "Run"
      fg: root.fg
      accent: root.accent
      fontFamily: root.fontFamily
    }

    KeyHint {
      keys: "Esc"
      label: "Close"
      fg: root.fg
      accent: root.accent
      fontFamily: root.fontFamily
    }

    Item { Layout.fillWidth: true }

    Text {
      text: root.providerLabel
      color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.45)
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
    }
  }
}

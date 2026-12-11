import QtQuick
import QtQuick.Layouts
import qs.Commons

// <kbd> keycap + label hint, optionally interactive as a clickable action button.
Item {
  id: root

  property string keys: ""
  property string label: ""
  property bool interactive: false
  property bool primary: false
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  signal clicked()

  implicitWidth: container.implicitWidth
  implicitHeight: container.implicitHeight

  Rectangle {
    id: container
    anchors.fill: parent
    implicitWidth: row.implicitWidth + (root.interactive ? Style.space(12) : 0)
    implicitHeight: Math.max(row.implicitHeight, Style.space(22)) + (root.interactive ? Style.space(6) : 0)
    radius: Math.max(2, Style.cornerRadius)
    color: {
      if (!root.interactive) return "transparent"
      if (mouse.containsMouse) return Style.hoverFillFor(root.fg, root.accent)
      return root.primary ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14) : "transparent"
    }
    border.width: root.interactive ? 1 : 0
    border.color: {
      if (!root.interactive) return "transparent"
      if (root.primary) return Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45)
      return Qt.rgba(root.fg.r, root.fg.g, root.fg.b, mouse.containsMouse ? 0.28 : 0.14)
    }

    RowLayout {
      id: row
      anchors.centerIn: parent
      spacing: Style.space(5)

      Rectangle {
        radius: Math.max(2, Math.min(4, Style.cornerRadius))
        color: root.primary
          ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.22)
          : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.09)
        border.width: 1
        border.color: root.primary
          ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.5)
          : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.22)
        implicitWidth: keyText.implicitWidth + Style.space(8)
        implicitHeight: keyText.implicitHeight + Style.space(3)

        Text {
          id: keyText
          anchors.centerIn: parent
          text: root.keys
          color: root.primary ? root.accent : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.88)
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall - 1
          font.bold: true
        }
      }

      Text {
        visible: root.label.length > 0
        text: root.label
        color: root.primary ? root.fg : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, root.interactive ? 0.85 : 0.62)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: root.primary
      }
    }

    MouseArea {
      id: mouse
      anchors.fill: parent
      enabled: root.interactive
      hoverEnabled: root.interactive
      cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: root.clicked()
    }
  }
}

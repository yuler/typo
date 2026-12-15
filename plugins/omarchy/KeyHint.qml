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
  property bool danger: false
  property bool showKeycap: true
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  signal clicked()

  readonly property color toneAccent: root.danger ? "#ef4444" : root.accent
  readonly property color toneFg: root.danger ? (root.primary ? "#fecaca" : "#fca5a5") : root.fg
  readonly property bool keycapVisible: root.showKeycap && root.keys.length > 0

  implicitWidth: container.implicitWidth
  implicitHeight: container.implicitHeight
  opacity: root.enabled ? 1.0 : 0.5

  Rectangle {
    id: container
    anchors.fill: parent
    implicitWidth: row.implicitWidth + (root.interactive ? Style.space(12) : 0)
    implicitHeight: Math.max(row.implicitHeight, Style.space(22)) + (root.interactive ? Style.space(6) : 0)
    radius: Math.max(2, Style.cornerRadius)
    color: {
      if (!root.interactive) return "transparent"
      if (mouse.containsMouse && root.enabled) {
        return root.danger
          ? Qt.rgba(0.94, 0.27, 0.27, 0.22)
          : Style.hoverFillFor(root.fg, root.accent)
      }
      if (root.primary) {
        return root.danger
          ? Qt.rgba(0.94, 0.27, 0.27, 0.22)
          : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14)
      }
      return "transparent"
    }
    border.width: root.interactive ? 1 : 0
    border.color: {
      if (!root.interactive) return "transparent"
      if (root.danger) {
        return Qt.rgba(0.94, 0.27, 0.27, root.primary ? 0.75 : (mouse.containsMouse ? 0.65 : 0.45))
      }
      if (root.primary) return Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.45)
      return Qt.rgba(root.fg.r, root.fg.g, root.fg.b, mouse.containsMouse ? 0.28 : 0.14)
    }

    RowLayout {
      id: row
      anchors.centerIn: parent
      spacing: Style.space(5)

      Rectangle {
        visible: root.keycapVisible
        radius: Math.max(2, Math.min(4, Style.cornerRadius))
        color: root.primary
          ? Qt.rgba(root.toneAccent.r, root.toneAccent.g, root.toneAccent.b, 0.22)
          : Qt.rgba(root.toneFg.r, root.toneFg.g, root.toneFg.b, 0.09)
        border.width: 1
        border.color: root.primary
          ? Qt.rgba(root.toneAccent.r, root.toneAccent.g, root.toneAccent.b, 0.5)
          : Qt.rgba(root.toneFg.r, root.toneFg.g, root.toneFg.b, 0.22)
        implicitWidth: keyText.implicitWidth + Style.space(8)
        implicitHeight: keyText.implicitHeight + Style.space(3)

        Text {
          id: keyText
          anchors.centerIn: parent
          text: root.keys
          color: root.primary ? root.toneAccent : Qt.rgba(root.toneFg.r, root.toneFg.g, root.toneFg.b, 0.88)
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall - 1
          font.bold: true
        }
      }

      Text {
        visible: root.label.length > 0
        text: root.label
        color: root.primary
          ? root.toneFg
          : Qt.rgba(root.toneFg.r, root.toneFg.g, root.toneFg.b, root.interactive ? 0.88 : 0.62)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: root.primary
      }
    }

    MouseArea {
      id: mouse
      anchors.fill: parent
      enabled: root.interactive && root.enabled
      hoverEnabled: root.interactive
      cursorShape: (root.interactive && root.enabled) ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: root.clicked()
    }
  }
}

import QtQuick
import QtQuick.Layouts
import qs.Commons

// Running, result preview, and failure stage views for QuickPickOverlay.qml.
ColumnLayout {
  id: root

  required property var backend
  property bool opened: false
  property string stage: "picking"
  property string runningLabel: ""
  property string resultText: ""
  property string errorMessage: ""

  property color bg: Color.menu.background
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family

  signal acceptRequested()
  signal copyRequested()
  signal discardRequested()
  signal backToPickingRequested()

  readonly property string selectedResultText: resultEdit.selectedText || ""

  spacing: Style.space(8)

  // STAGE 2: Running
  ColumnLayout {
    visible: root.stage === "running"
    Layout.fillWidth: true
    spacing: Style.space(10)

    RowLayout {
      Layout.fillWidth: true
      Layout.topMargin: Style.space(6)
      Layout.bottomMargin: Style.space(6)
      spacing: Style.space(10)

      Rectangle {
        width: Style.space(10)
        height: Style.space(10)
        radius: width / 2
        color: root.accent

        SequentialAnimation on opacity {
          running: root.opened && root.stage === "running"
          loops: Animation.Infinite
          NumberAnimation { to: 0.25; duration: 480; easing.type: Easing.InOutSine }
          NumberAnimation { to: 1.0; duration: 480; easing.type: Easing.InOutSine }
        }
      }

      Text {
        text: "Running " + root.runningLabel + "..."
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
        Layout.fillWidth: true
      }
    }

    KeyHint {
      keys: "Esc"
      label: "Cancel"
      interactive: true
      fg: root.fg
      accent: root.accent
      fontFamily: root.fontFamily
      onClicked: root.discardRequested()
    }
  }

  // STAGE 3: Result preview
  ColumnLayout {
    visible: root.stage === "result"
    Layout.fillWidth: true
    spacing: Style.space(8)

    Rectangle {
      Layout.fillWidth: true
      Layout.preferredHeight: Math.min(Style.space(260), Math.max(Style.space(64), resultEdit.contentHeight + Style.space(20)))
      radius: Math.max(2, Style.cornerRadius)
      color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.08)
      border.width: 1
      border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.24)
      clip: true

      Flickable {
        id: resultFlick
        anchors.fill: parent
        anchors.margins: Style.space(10)
        contentWidth: width
        contentHeight: resultEdit.contentHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        TextEdit {
          id: resultEdit
          width: resultFlick.width
          text: root.resultText
          readOnly: true
          selectByMouse: true
          wrapMode: TextEdit.Wrap
          color: root.fg
          selectionColor: root.accent
          selectedTextColor: root.bg
          font.family: root.fontFamily
          font.pixelSize: Style.font.body

          Keys.onEscapePressed: root.discardRequested()
          Keys.onReturnPressed: root.acceptRequested()
          Keys.onEnterPressed: root.acceptRequested()
          Keys.onTabPressed: root.acceptRequested()
          Keys.onPressed: function(event) {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C) {
              if (resultEdit.selectedText && resultEdit.selectedText.length > 0) {
                root.backend.copyText(resultEdit.selectedText)
              } else {
                root.copyRequested()
              }
              event.accepted = true
            }
          }
        }
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      KeyHint {
        keys: "↵"
        label: "Replace"
        interactive: true
        primary: true
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        onClicked: root.acceptRequested()
      }

      KeyHint {
        keys: "Ctrl+C"
        label: "Copy"
        interactive: true
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        onClicked: root.copyRequested()
      }

      KeyHint {
        keys: "Esc"
        label: "Discard"
        interactive: true
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        onClicked: root.discardRequested()
      }

      Item { Layout.fillWidth: true }
    }
  }

  // STAGE 4: Failed
  ColumnLayout {
    visible: root.stage === "failed"
    Layout.fillWidth: true
    spacing: Style.space(8)

    Rectangle {
      Layout.fillWidth: true
      implicitHeight: failText.implicitHeight + Style.space(14)
      radius: Math.max(2, Style.cornerRadius)
      color: Qt.rgba(0.94, 0.27, 0.27, 0.14)
      border.width: 1
      border.color: Qt.rgba(0.94, 0.27, 0.27, 0.45)

      Text {
        id: failText
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Style.space(8)
        text: root.errorMessage
        color: "#fca5a5"
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.Wrap
      }
    }

    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      KeyHint {
        keys: "Esc"
        label: "Back to prompts"
        interactive: true
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        onClicked: root.backToPickingRequested()
      }

      Item { Layout.fillWidth: true }
    }
  }
}

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "typo"

  property bool menuOpen: false

  function close() {
    menuOpen = false
    managementOverlay.close()
    quickPickOverlay.close()
  }

  function closeForPopoutSwitch() {
    menuOpen = false
  }

  readonly property color foreground: bar ? bar.barForeground : Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  TypoBackend {
    id: backend
    customCliPath: String(root.setting("cliPath", ""))
  }

  ManagementOverlay {
    id: managementOverlay
    backend: backend
    onQuickPickRequested: quickPickOverlay.open(100)
  }

  QuickPickOverlay {
    id: quickPickOverlay
    backend: backend
  }

  IpcHandler {
    target: "typo"

    function setStatus(s: string): void {
      backend.setExternalStatus(s)
    }

    function refine(): void {
      root.menuOpen = false
      quickPickOverlay.close()
      backend.runRefine("")
    }

    function refineWith(prompt: string): void {
      root.menuOpen = false
      quickPickOverlay.close()
      backend.runRefine(prompt)
    }

    function quickpick(): void {
      root.menuOpen = false
      managementOverlay.close()
      quickPickOverlay.toggle()
    }

    function open(): void {
      root.menuOpen = false
      quickPickOverlay.close()
      managementOverlay.open()
    }

    function show(): void {
      root.menuOpen = false
      quickPickOverlay.close()
      managementOverlay.open()
    }

    function history(): void {
      root.menuOpen = false
      quickPickOverlay.close()
      managementOverlay.toggle("history")
    }

    function flashcards(): void {
      root.menuOpen = false
      quickPickOverlay.close()
      managementOverlay.toggle("flashcards")
    }

    function prompts(): void {
      root.menuOpen = false
      quickPickOverlay.close()
      managementOverlay.toggle("prompts")
    }

    function settings(): void {
      root.menuOpen = false
      quickPickOverlay.close()
      managementOverlay.toggle("settings")
    }

    function close(): void {
      root.close()
    }

    function toggleMenu(): void {
      root.menuOpen = !root.menuOpen
    }
  }

  // 360° Conic-gradient Marquee Border Runner (visible only while capturing/processing)
  Item {
    id: runnerContainer
    anchors.fill: parent
    z: 0
    enabled: false
    visible: opacity > 0
    opacity: backend.busy ? 1.0 : 0.0

    Behavior on opacity {
      NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }

    property real runnerAngle: 0
    NumberAnimation on runnerAngle {
      from: 0
      to: 360
      duration: 3600
      loops: Animation.Infinite
      running: backend.busy
    }

    Shape {
      id: runnerShape
      anchors.fill: parent
      layer.enabled: true
      layer.samples: 4

      readonly property real rOuter: Math.max(2, Style.cornerRadius)
      readonly property real rInner: Math.max(1, Style.cornerRadius - 2)

      ShapePath {
        strokeWidth: 0
        strokeColor: "transparent"
        fillRule: ShapePath.OddEvenFill
        fillGradient: ConicalGradient {
          centerX: runnerShape.width / 2
          centerY: runnerShape.height / 2
          angle: runnerContainer.runnerAngle
          GradientStop { position: 0.0; color: "transparent" }
          GradientStop { position: 0.65; color: "transparent" }
          GradientStop { position: 0.85; color: "#38bdf8" }
          GradientStop { position: 0.94; color: "#ffffff" }
          GradientStop { position: 0.98; color: "#38bdf8" }
          GradientStop { position: 1.0; color: "transparent" }
        }

        // Outer rounded rect
        startX: runnerShape.rOuter; startY: 0
        PathLine { x: runnerShape.width - runnerShape.rOuter; y: 0 }
        PathArc { x: runnerShape.width; y: runnerShape.rOuter; radiusX: runnerShape.rOuter; radiusY: runnerShape.rOuter }
        PathLine { x: runnerShape.width; y: runnerShape.height - runnerShape.rOuter }
        PathArc { x: runnerShape.width - runnerShape.rOuter; y: runnerShape.height; radiusX: runnerShape.rOuter; radiusY: runnerShape.rOuter }
        PathLine { x: runnerShape.rOuter; y: runnerShape.height }
        PathArc { x: 0; y: runnerShape.height - runnerShape.rOuter; radiusX: runnerShape.rOuter; radiusY: runnerShape.rOuter }
        PathLine { x: 0; y: runnerShape.rOuter }
        PathArc { x: runnerShape.rOuter; y: 0; radiusX: runnerShape.rOuter; radiusY: runnerShape.rOuter }

        // Inner cutout (inset by 2px)
        PathMove { x: runnerShape.rInner + 2; y: 2 }
        PathLine { x: runnerShape.width - runnerShape.rInner - 2; y: 2 }
        PathArc { x: runnerShape.width - 2; y: runnerShape.rInner + 2; radiusX: runnerShape.rInner; radiusY: runnerShape.rInner }
        PathLine { x: runnerShape.width - 2; y: runnerShape.height - runnerShape.rInner - 2 }
        PathArc { x: runnerShape.width - runnerShape.rInner - 2; y: runnerShape.height - 2; radiusX: runnerShape.rInner; radiusY: runnerShape.rInner }
        PathLine { x: runnerShape.rInner + 2; y: runnerShape.height - 2 }
        PathArc { x: 2; y: runnerShape.height - runnerShape.rInner - 2; radiusX: runnerShape.rInner; radiusY: runnerShape.rInner }
        PathLine { x: 2; y: runnerShape.rInner + 2 }
        PathArc { x: runnerShape.rInner + 2; y: 2; radiusX: runnerShape.rInner; radiusY: runnerShape.rInner }
      }
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    z: 1
    bar: root.bar
    text: ""
    tooltipText: {
      if (!backend.cliAvailable) return "Typo (CLI not found — click to configure)"
      if (backend.busy) return "Typo (Processing...)"
      if (backend.lastError.length > 0) return "Typo — Error: " + backend.lastError
      return "Typo"
    }
    iconComponent: Component {
      Item {
        anchors.fill: parent

        // macOS menu-bar style: outlined rounded tile + bold "T" (marquee handles busy).
        // Fixed size: BarIconContent rescales to the bar icon size; sizing from `parent` is circular (Loader).
        Item {
          id: trayGlyph
          anchors.centerIn: parent
          width: Style.space(16)
          height: Style.space(16)
          opacity: backend.cliAvailable ? 1.0 : 0.45

          Rectangle {
            anchors.fill: parent
            anchors.margins: Math.max(1, Math.round(trayGlyph.width * 0.08))
            radius: Math.max(2, Math.round(width * 0.28))
            color: "transparent"
            border.width: Math.max(1, Math.round(trayGlyph.width * 0.09))
            border.color: root.foreground
          }

          Text {
            anchors.centerIn: parent
            text: "T"
            color: root.foreground
            // Prefer a Latin UI face — bar.fontFamily can resolve to an icon/nerd font.
            font.family: Style.font.menuFamily || Style.font.family
            font.pixelSize: Math.round(trayGlyph.height * 0.66)
            font.weight: Font.Bold
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }
        }

        // Transient status dot: hidden when idle/processing; green on success, red on error or missing CLI
        Rectangle {
          id: statusBadge
          visible: !backend.cliAvailable || backend.status === "success" || backend.status === "error"
          anchors.top: parent.top
          anchors.right: parent.right
          anchors.topMargin: Style.space(1)
          anchors.rightMargin: Style.space(1)
          width: Style.space(6)
          height: Style.space(6)
          radius: width / 2
          color: (backend.cliAvailable && backend.status === "success") ? "#22c55e" : "#ef4444"
          border.width: 1
          border.color: bar ? (bar.background || "#1e1e2e") : "#1e1e2e"

          Behavior on color {
            ColorAnimation { duration: 180 }
          }
        }
      }
    }

    onPressed: function(btn) {
      if (btn === Qt.RightButton) {
        root.menuOpen = !root.menuOpen
      } else if (btn === Qt.LeftButton) {
        root.menuOpen = false
        quickPickOverlay.close()
        managementOverlay.toggle()
      }
    }
  }

  PopupCard {
    id: menuPopup
    anchorItem: root
    owner: root
    bar: root.bar
    open: root.menuOpen
    onOpenChanged: {
      if (!open) root.menuOpen = false
    }
    padding: Style.space(8)
    borderColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.45)
    contentWidth: menuPopup.fittedContentWidth(Style.space(190))
    contentHeight: menuPopup.fittedContentHeight(menuColumn.implicitHeight)

    Column {
      id: menuColumn
      anchors.fill: parent
      spacing: Style.space(4)

      Text {
        text: "Typo"
        color: root.foreground
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        leftPadding: Style.space(8)
        bottomPadding: Style.space(2)
      }

      Rectangle {
        width: parent.width
        height: 1
        color: Color.popups.border
        opacity: 0.3
      }

      MenuRow {
        iconText: "\uf0e7"
        title: "QuickPick"
        onTriggered: {
          root.menuOpen = false
          managementOverlay.close()
          quickPickOverlay.open(100)
        }
      }

      MenuRow {
        iconText: "\uf1da"
        title: "History"
        onTriggered: {
          root.menuOpen = false
          quickPickOverlay.close()
          managementOverlay.open("history")
        }
      }

      MenuRow {
        iconText: "\uf02d"
        title: "Flashcards"
        onTriggered: {
          root.menuOpen = false
          quickPickOverlay.close()
          managementOverlay.open("flashcards")
        }
      }

      MenuRow {
        iconText: "\uf120"
        title: "Prompts"
        onTriggered: {
          root.menuOpen = false
          quickPickOverlay.close()
          managementOverlay.open("prompts")
        }
      }

      MenuRow {
        iconText: "\uf013"
        title: "Settings"
        onTriggered: {
          root.menuOpen = false
          quickPickOverlay.close()
          managementOverlay.open("settings")
        }
      }

      Rectangle {
        width: parent.width
        height: 1
        color: Color.popups.border
        opacity: 0.3
      }

      MenuRow {
        iconText: "\uf021"
        title: "Recheck CLI"
        onTriggered: {
          root.menuOpen = false
          backend.checkCli()
        }
      }
    }
  }

  component MenuRow: Item {
    id: rowRoot
    property string iconText: ""
    property string title: ""
    signal triggered()

    width: parent ? parent.width : Style.space(170)
    implicitHeight: Style.space(28)

    Rectangle {
      id: hoverBg
      anchors.fill: parent
      radius: Math.max(2, Style.cornerRadius)
      color: mouseArea.containsMouse ? Style.hoverFillFor(root.foreground, root.foreground) : "transparent"
    }

    Text {
      id: rowIcon
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: parent.left
      anchors.leftMargin: Style.space(8)
      width: Style.space(18)
      horizontalAlignment: Text.AlignHCenter
      text: rowRoot.iconText
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: rowIcon.right
      anchors.leftMargin: Style.space(8)
      anchors.right: parent.right
      anchors.rightMargin: Style.space(8)
      text: rowRoot.title
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.bodySmall
      elide: Text.ElideRight
    }

    MouseArea {
      id: mouseArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: rowRoot.triggered()
    }
  }
}

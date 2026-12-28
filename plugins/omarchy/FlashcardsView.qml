import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui

// Daily review: one card at a time from `typo flashcards daily`; each decision
// goes through `typo flashcards review <id> <master|again|dismiss>`.
Item {
  id: root

  required property var backend
  property color fg: Color.menu.text
  property color accent: Color.accent
  property string fontFamily: Style.font.menuFamily || Style.font.family
  property bool showShortcutHints: true

  signal openSettingsRequested()

  readonly property bool isTextInputFocused: false
  readonly property bool signedIn: !!(root.backend && root.backend.authStatus.logged_in)

  property var cards: []
  property var meta: ({ active_count: 0, mastered_count: 0, reviewed_today_count: 0, pending_completions_count: 0 })
  property int index: 0
  property bool flipped: false
  property bool loaded: false
  property bool loading: false
  property bool reviewing: false
  property string error: ""
  property string language: ""
  // Languages of the last unfiltered deck; the filter shows when there are 2+.
  property var languages: []
  property string loadedOn: ""
  property int session: 0

  readonly property var current: (root.index >= 0 && root.index < root.cards.length) ? root.cards[root.index] : null
  readonly property bool finished: root.loaded && root.cards.length > 0 && !root.current

  readonly property var categoryLabels: ({ grammar: "Grammar", expression: "Expression", spelling: "Spelling", vocabulary: "Vocabulary" })

  function today() {
    return Qt.formatDate(new Date(), "yyyy-MM-dd")
  }

  function languagesOf(list) {
    var out = []
    for (var i = 0; i < list.length; i++) {
      var code = String(list[i].language || "")
      if (code && out.indexOf(code) === -1) out.push(code)
    }
    return out
  }

  function refresh() {
    if (!root.signedIn || root.loading || root.reviewing) return
    root.loading = true
    var session = root.session
    var filter = root.language
    var args = ["flashcards", "daily"]
    if (filter) args = args.concat(["--language", filter])
    root.backend.runCli(args, function(err, data) {
      if (session !== root.session) return
      root.loading = false
      if (err) {
        root.error = err.message || "Failed to load flashcards"
        if (err.code === "unauthorized") root.backend.loadAuthStatus(false)
        return
      }
      var list = (data && Array.isArray(data.cards)) ? data.cards : []
      root.cards = list
      if (data && data.meta) root.meta = data.meta
      if (!filter) root.languages = root.languagesOf(list)
      root.index = 0
      root.flipped = false
      root.error = ""
      root.loaded = true
      root.loadedOn = root.today()
    })
  }

  // The deck re-serves cards answered "again", so reloading mid-session would
  // undo progress: only reload when nothing is loaded, nothing was answered
  // yet, or the deck is from an earlier day.
  function refreshIfStale() {
    if (!root.loaded || root.index === 0 || root.loadedOn !== root.today()) root.refresh()
  }

  function setLanguage(code) {
    if (code === root.language || root.loading || root.reviewing) return
    root.language = code
    root.refresh()
  }

  function cycleLanguage() {
    var options = [""].concat(root.languages)
    var at = options.indexOf(root.language)
    root.setLanguage(options[(at + 1) % options.length])
  }

  function flip() {
    if (root.current) root.flipped = !root.flipped
  }

  function review(decision) {
    var card = root.current
    if (!card || !root.flipped || root.reviewing || root.loading) return
    root.reviewing = true
    var session = root.session
    root.backend.runCli(["flashcards", "review", String(card.id), decision], function(err, data) {
      if (session !== root.session) return
      root.reviewing = false
      if (err) {
        root.error = err.message || "Failed to save review"
        if (err.code === "unauthorized") root.backend.loadAuthStatus(false)
        return
      }
      var m = Object.assign({}, root.meta)
      m.reviewed_today_count = (m.reviewed_today_count || 0) + 1
      if (data && data.status === "mastered" && card.status !== "mastered") m.mastered_count = (m.mastered_count || 0) + 1
      root.meta = m
      root.error = ""
      root.flipped = false
      root.index += 1
    })
  }

  function handleEscape() {
    if (root.flipped) {
      root.flipped = false
      return true
    }
    return false
  }

  function handleKey(event, inTextInput) {
    if (!root.signedIn || inTextInput) return false
    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier)) return false
    if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.flip()
      return true
    }
    if (event.key === Qt.Key_A) { root.review("again"); return true }
    if (event.key === Qt.Key_M) { root.review("master"); return true }
    if (event.key === Qt.Key_D) { root.review("dismiss"); return true }
    if (event.key === Qt.Key_R) { root.refresh(); return true }
    if (event.key === Qt.Key_Tab && root.languages.length >= 2) { root.cycleLanguage(); return true }
    return false
  }

  onSignedInChanged: {
    if (!root.signedIn) {
      root.session += 1
      root.loading = false
      root.reviewing = false
      root.cards = []
      root.loaded = false
      root.index = 0
      root.flipped = false
      root.error = ""
      root.languages = []
      root.language = ""
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Style.space(10)

    RowLayout {
      Layout.fillWidth: true
      spacing: Style.space(8)

      Text {
        text: "Flashcards"
        color: root.fg
        font.family: root.fontFamily
        font.pixelSize: Style.font.body
        font.bold: true
      }

      Repeater {
        model: root.signedIn && root.languages.length >= 2 ? [""].concat(root.languages) : []
        delegate: Ui.Button {
          required property var modelData
          text: modelData === "" ? "All" : modelData
          bordered: true
          selected: root.language === modelData
          enabled: !root.loading && !root.reviewing
          foreground: root.fg
          accent: root.accent
          fontFamily: root.fontFamily
          fontSize: Style.font.bodySmall
          onClicked: root.setLanguage(modelData)
        }
      }

      Item { Layout.fillWidth: true }

      Text {
        visible: root.signedIn && root.cards.length > 0
        text: Math.min(root.index + 1, root.cards.length) + " / " + root.cards.length
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.6)
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
      }

      KeyHint {
        visible: root.signedIn
        keys: "r"
        label: root.loading ? "Loading..." : "Refresh"
        interactive: true
        showKeycap: root.showShortcutHints
        fg: root.fg
        accent: root.accent
        fontFamily: root.fontFamily
        enabled: !root.loading && !root.reviewing
        onClicked: root.refresh()
      }
    }

    // Error banner
    Rectangle {
      visible: root.signedIn && root.error.length > 0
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
        text: root.error
        color: "#fca5a5"
        font.family: root.fontFamily
        font.pixelSize: Style.font.bodySmall
        wrapMode: Text.Wrap
      }
    }

    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true

      // Signed out, loading, and empty states share one centered message.
      ColumnLayout {
        visible: !root.current
        anchors.centerIn: parent
        spacing: Style.space(10)
        width: Math.min(parent.width - Style.space(32), Style.space(420))

        Text {
          Layout.fillWidth: true
          text: {
            if (!root.signedIn) return "Sign in to review flashcards."
            if (!root.loaded) return root.loading ? "Loading flashcards..." : ""
            if (root.finished) return "Today's cards are done"
            return "No cards yet"
          }
          color: root.fg
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          font.bold: root.signedIn && root.loaded
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
        }

        Text {
          Layout.fillWidth: true
          visible: text.length > 0
          text: {
            if (!root.signedIn || !root.loaded) return ""
            if (root.finished) return root.meta.mastered_count + " cards mastered so far."
            var pending = root.meta.pending_completions_count || 0
            if (pending > 0) return pending + (pending === 1 ? " record" : " records") + " will be turned into cards tonight."
            return "Each night Typo distills your refinements into cards for the grammar, spelling and wording you keep fixing."
          }
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.7)
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          horizontalAlignment: Text.AlignHCenter
          wrapMode: Text.Wrap
        }

        Ui.Button {
          visible: !root.signedIn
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

      // Card
      Rectangle {
        visible: !!root.current
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.space(32), Style.space(620))
        height: Math.min(parent.height, Math.max(cardColumn.implicitHeight + Style.space(80), Style.space(260)))
        radius: Math.max(4, Style.cornerRadius)
        color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.04)
        border.width: 1
        border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, cardMouse.containsMouse && !root.flipped ? 0.3 : 0.14)

        MouseArea {
          id: cardMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: root.flipped ? Qt.ArrowCursor : Qt.PointingHandCursor
          onClicked: if (!root.flipped) root.flip()
        }

        ColumnLayout {
          id: cardColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(20)
          spacing: Style.space(12)

          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(8)

            Text {
              text: root.current ? (root.categoryLabels[root.current.category] || String(root.current.category || "")) : ""
              color: root.accent
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Text {
              text: root.current ? String(root.current.language || "") : ""
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.6)
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
            Item { Layout.fillWidth: true }
            Text {
              visible: !root.flipped
              text: "space to flip"
              color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.45)
              font.family: root.fontFamily
              font.pixelSize: Style.font.bodySmall
            }
          }

          Text {
            Layout.fillWidth: true
            text: root.current ? String(root.current.front || "") : ""
            textFormat: Text.PlainText
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.body + 6
            font.bold: true
            wrapMode: Text.Wrap
          }

          Rectangle {
            visible: root.flipped
            Layout.fillWidth: true
            height: 1
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)
          }

          Text {
            visible: root.flipped
            Layout.fillWidth: true
            text: root.current ? String(root.current.back || "") : ""
            textFormat: Text.PlainText
            color: root.fg
            font.family: root.fontFamily
            font.pixelSize: Style.font.body + 2
            wrapMode: Text.Wrap
          }

          Text {
            visible: root.flipped && root.current && String(root.current.explanation || "").length > 0
            Layout.fillWidth: true
            text: root.current ? String(root.current.explanation || "") : ""
            textFormat: Text.PlainText
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.7)
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.Wrap
          }
        }

        Row {
          visible: root.flipped
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.margins: Style.space(14)
          spacing: Style.space(8)

          Ui.Button {
            text: "Dismiss"
            bordered: true
            enabled: !root.reviewing && !root.loading
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: root.review("dismiss")
          }
          Ui.Button {
            text: "Again"
            bordered: true
            enabled: !root.reviewing && !root.loading
            foreground: root.fg
            accent: root.accent
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: root.review("again")
          }
          Ui.Button {
            text: "Mastered"
            bordered: true
            selected: true
            enabled: !root.reviewing && !root.loading
            foreground: "#86efac"
            accent: "#22c55e"
            fontFamily: root.fontFamily
            fontSize: Style.font.bodySmall
            onClicked: root.review("master")
          }
        }
      }
    }
  }
}

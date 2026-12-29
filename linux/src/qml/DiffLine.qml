import QtQuick

// One unified-diff line: "−" original with deleted words marked, or "+"
// result with inserted words in the accent colour.
Rectangle {
    id: root

    // "del" or "add"
    property string kind: "add"
    property var segments: []

    function css(c) {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + ","
                + Math.round(c.b * 255) + "," + Math.round(c.a * 100) + "%)"
    }
    function escapeHtml(s) {
        return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }
    function render() {
        var html = ""
        for (var i = 0; i < segments.length; ++i) {
            var s = segments[i]
            var t = escapeHtml(s.text)
            if (s.kind === "del")
                html += "<span style=\"background-color:" + css(theme.delBg) + ";color:" + css(theme.danger) + "\">" + t + "</span>"
            else if (s.kind === "ins")
                html += "<span style=\"background-color:" + css(theme.insBg) + ";color:" + css(theme.accentFg) + "\">" + t + "</span>"
            else
                html += t
        }
        var base = kind === "del" ? theme.muted : theme.text
        return "<div style=\"white-space:pre-wrap;color:" + css(base) + "\">" + (html === "" ? "&nbsp;" : html) + "</div>"
    }

    implicitHeight: body.implicitHeight + 6
    radius: 4
    color: kind === "del" ? theme.delLine : theme.insLine

    Label {
        id: sign
        x: 8
        y: 3
        text: root.kind === "del" ? "−" : "+"
        mono: true
        tone: root.kind === "del" ? "danger" : "accent"
        font.weight: Font.Bold
    }

    Text {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 26
        anchors.rightMargin: 10
        y: 3
        textFormat: Text.RichText
        wrapMode: Text.Wrap
        font.family: theme.monoFamily
        font.pixelSize: theme.fontCode
        lineHeight: 1.15
        text: root.render()
    }
}

import QtQuick

// Text in the system UI font (or the system monospace font) with a tone.
Text {
    property bool mono: false
    // text | muted | faint | accent | danger | ok | warn
    property string tone: "text"

    color: tone === "muted" ? theme.muted
         : tone === "faint" ? theme.faint
         : tone === "accent" ? theme.accentFg
         : tone === "danger" ? theme.danger
         : tone === "ok" ? theme.ok
         : tone === "warn" ? theme.warn
         : theme.text
    font.family: mono ? theme.monoFamily : theme.uiFamily
    font.pixelSize: mono ? theme.fontCode : theme.fontMd
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}

import QtQuick

// A row of keycaps, e.g. ["Ctrl", "Shift", "X"].
Row {
    id: root

    property var keys: []
    property bool small: false

    spacing: 4

    Repeater {
        model: root.keys
        Keycap {
            text: modelData
            small: root.small
        }
    }
}

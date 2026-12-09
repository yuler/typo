import QtQuick

// The four app tabs; the number prefix is also the key that selects it.
Row {
    id: root

    property var names: []
    property int currentIndex: 0
    signal selected(int index)

    spacing: 2

    Repeater {
        model: root.names
        TabButton {
            number: index + 1
            text: modelData
            current: index === root.currentIndex
            onClicked: root.selected(index)
        }
    }
}

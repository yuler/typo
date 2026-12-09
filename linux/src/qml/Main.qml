import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

Item {
    id: bootstrap
    // Invisible bootstrap root. Real UI lives in the Window children below.
    width: 0
    height: 0
    visible: false

    SettingsWindow {
        id: settingsWindow
        objectName: "settingsWindow"
    }

    Indicator {
        id: indicatorWindow
        objectName: "indicatorWindow"
    }

    QuickPick {
        id: quickPickWindow
        objectName: "quickPickWindow"
    }

    UpdateWindow {
        id: updateWindow
        objectName: "updateWindow"
    }
}

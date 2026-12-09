import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 420
    height: 320
    minimumWidth: 360
    minimumHeight: 260
    visible: updater.updateAvailable || updater.status === "error"
    title: qsTr("Typo Updater")
    flags: Qt.Dialog | Qt.WindowStaysOnTopHint

    Material.theme: theme.darkMode ? Material.Dark : Material.Light
    Material.accent: Material.Blue

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        Label {
            text: qsTr("Typo Updater")
            font.bold: true
            font.pixelSize: 18 * theme.textScale
        }

        Label {
            visible: updater.managedInstall
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            text: qsTr("This install is managed by the system package manager. Update with pacman / omarchy-pkgs instead of the in-app updater.")
        }

        Label {
            visible: !updater.managedInstall && updater.updateAvailable
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            text: qsTr("Version %1 is available (you have %2).").arg(updater.availableVersion).arg(app.version)
        }

        Label {
            visible: updater.notes.length > 0
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            opacity: 0.8
            text: updater.notes
        }

        Label {
            visible: updater.status === "error"
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            color: "#e35d6a"
            text: updater.error
        }

        ProgressBar {
            Layout.fillWidth: true
            visible: updater.busy
            value: updater.progress
            indeterminate: updater.status === "checking" || updater.status === "verifying" || updater.status === "installing"
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true
            Button {
                text: qsTr("Later")
                enabled: !updater.busy
                onClicked: updater.dismiss()
            }
            Button {
                text: qsTr("Ignore this version")
                enabled: !updater.busy && updater.updateAvailable
                onClicked: updater.ignoreAvailable()
            }
            Item { Layout.fillWidth: true }
            Button {
                text: qsTr("Update")
                highlighted: true
                enabled: !updater.busy && updater.updateAvailable && !updater.managedInstall
                onClicked: updater.downloadAndInstall()
            }
        }
    }
}

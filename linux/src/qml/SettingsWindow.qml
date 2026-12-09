import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 720
    height: 640
    minimumWidth: 560
    minimumHeight: 480
    visible: false
    title: qsTr("Settings") + " — Typo"

    Material.theme: theme.darkMode ? Material.Dark : Material.Light
    Material.accent: Material.Blue

    header: ToolBar {
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            Label {
                text: "Typo"
                font.bold: true
                font.pixelSize: 16 * theme.textScale
            }
            Label {
                text: "v" + app.version
                opacity: 0.6
            }
            Item { Layout.fillWidth: true }
            Button {
                text: auth.loggedIn ? qsTr("Log out") : qsTr("Sign in")
                onClicked: auth.loggedIn ? auth.logout() : auth.login()
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 16

        Label {
            text: auth.loggedIn
                  ? qsTr("Signed in as %1").arg(auth.email)
                  : (auth.status === "authorizing"
                     ? qsTr("Authorizing…") + (auth.userCode ? ("  " + qsTr("User code") + ": " + auth.userCode) : "")
                     : qsTr("Typo Cloud only in this Qt client (v1)."))
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        RowLayout {
            visible: auth.status === "authorizing"
            Button {
                text: qsTr("Open browser")
                onClicked: auth.openVerificationUri()
            }
            Button {
                text: qsTr("Cancel")
                onClicked: auth.cancel()
            }
        }

        GroupBox {
            title: qsTr("Global Shortcut")
            Layout.fillWidth: true
            ColumnLayout {
                anchors.fill: parent
                TextField {
                    Layout.fillWidth: true
                    text: settings.globalShortcut
                    onEditingFinished: settings.globalShortcut = text
                }
                TextField {
                    Layout.fillWidth: true
                    placeholderText: qsTr("Quick Pick Shortcut")
                    text: settings.quickPickShortcut
                    onEditingFinished: settings.quickPickShortcut = text
                }
                Label {
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    opacity: 0.75
                    text: qsTr("Prefer Hyprland binds on Wayland:") + "\n"
                          + qsTr("Launch Typo in the background, then bind:") + "\n"
                          + "bind = CTRL SHIFT, X, exec, typo --selection\n"
                          + "bind = CTRL SHIFT, SPACE, exec, typo --quick-pick\n"
                          + shortcuts.statusMessage
                }
            }
        }

        GroupBox {
            title: qsTr("Default Prompt")
            Layout.fillWidth: true
            Layout.fillHeight: true
            TextArea {
                anchors.fill: parent
                wrapMode: TextEdit.Wrap
                text: settings.defaultPrompt
                onTextChanged: settings.defaultPrompt = text
            }
        }

        RowLayout {
            CheckBox {
                text: qsTr("Copy Result to Clipboard")
                checked: settings.copyResult
                onToggled: settings.copyResult = checked
            }
            CheckBox {
                text: qsTr("Pin Indicator")
                checked: settings.pinIndicator
                onToggled: settings.pinIndicator = checked
            }
            Item { Layout.fillWidth: true }
            Button {
                text: qsTr("Check for updates")
                onClicked: updater.check()
            }
            Button {
                text: qsTr("Save")
                highlighted: true
                onClicked: {
                    settings.save()
                    app.saveSettings()
                }
            }
        }

        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.7
            text: updater.managedInstall
                  ? qsTr("Managed install: use pacman / omarchy-pkgs to update.")
                  : qsTr("Sideload builds can update from GitHub Releases (minisign-verified).")
        }
    }
}

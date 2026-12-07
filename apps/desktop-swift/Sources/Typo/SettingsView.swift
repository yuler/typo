import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        Form {
            Section(String(localized: "Account")) {
                if app.settings.isLoggedIn {
                    Text("Signed in as \(app.settings.email)")
                    Button(String(localized: "Log out")) { app.auth.logout() }
                } else {
                    Text(String(localized: "Typo Cloud only in this Swift client (v1)."))
                    if app.auth.status == "authorizing" {
                        Text(String(localized: "Authorizing…") + (app.auth.userCode.isEmpty ? "" : "  \(String(localized: "User code")): \(app.auth.userCode)"))
                        Button(String(localized: "Open browser")) { app.auth.openVerificationURI() }
                        Button(String(localized: "Cancel")) { app.auth.cancel() }
                    } else {
                        Button(String(localized: "Sign in")) { app.auth.login() }
                    }
                }
            }

            Section(String(localized: "Global Shortcut")) {
                TextField(String(localized: "Global Shortcut"), text: $app.settings.globalShortcut)
                TextField(String(localized: "Quick Pick Shortcut"), text: $app.settings.quickPickShortcut)
                Text(String(localized: "Defaults match the Tauri Mac app: ⌘⇧X and ⌘⇧Space (CommandOrControl). Accessibility permission is required for global hotkeys and paste-back."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section(String(localized: "Default Prompt")) {
                TextEditor(text: $app.settings.defaultPrompt)
                    .frame(minHeight: 120)
            }

            Section {
                Toggle(String(localized: "Copy Result to Clipboard"), isOn: $app.settings.copyResult)
                Toggle(String(localized: "Pin Indicator"), isOn: $app.settings.pinIndicator)
            }

            Section(String(localized: "Updates")) {
                Button(String(localized: "Check for updates")) {
                    Task { await app.updater.check() }
                }
                Text(String(localized: "Sideload / Developer ID builds update from GitHub Releases (minisign-verified). Not App Store."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button(String(localized: "Save")) { app.saveSettings() }
        }
        .padding()
        .frame(minWidth: 560, minHeight: 480)
    }
}

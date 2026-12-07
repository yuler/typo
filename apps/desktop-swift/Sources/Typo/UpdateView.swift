import SwiftUI

struct UpdateView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(String(localized: "Typo Updater")).font(.title2).bold()
            if app.updater.updateAvailable {
                Text(String(localized: "Version \(app.updater.availableVersion) is available (you have \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"))."))
            }
            if !app.updater.notes.isEmpty {
                Text(app.updater.notes).foregroundStyle(.secondary)
            }
            if app.updater.status == "error" {
                Text(app.updater.error).foregroundStyle(.red)
            }
            if app.updater.busy {
                ProgressView(value: app.updater.progress)
            }
            Spacer()
            HStack {
                Button(String(localized: "Later")) { app.updater.dismiss() }
                    .disabled(app.updater.busy)
                Button(String(localized: "Ignore this version")) { app.updater.ignoreAvailable() }
                    .disabled(app.updater.busy || !app.updater.updateAvailable)
                Spacer()
                Button(String(localized: "Update")) {
                    Task { await app.updater.downloadAndInstall() }
                }
                .disabled(app.updater.busy || !app.updater.updateAvailable)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 420, height: 320)
        .onChange(of: app.updater.updateAvailable) { _, available in
            if available {
                // WindowGroup visibility is controlled by the scene; keep simple.
            }
        }
    }
}

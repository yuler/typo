import Foundation
import Combine

@MainActor
final class SettingsStore: ObservableObject {
    // Match Tauri defaults: CommandOrControl maps to Command on macOS.
    @Published var globalShortcut: String = "CommandOrControl+Shift+X"
    @Published var quickPickShortcut: String = "CommandOrControl+Shift+Space"
    @Published var defaultPrompt: String = ""
    @Published var copyResult: Bool = false
    @Published var pinIndicator: Bool = false
    @Published var slashPrompts: [SlashPrompt] = []
    @Published var accessToken: String = ""
    @Published var email: String = ""

    var isLoggedIn: Bool { !accessToken.isEmpty }

    private var settingsURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("typo", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("settings.json")
    }

    private var authURL: URL {
        settingsURL.deletingLastPathComponent().appendingPathComponent("auth.json")
    }

    func load() {
        if let data = try? Data(contentsOf: settingsURL),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            globalShortcut = obj["global_shortcut"] as? String ?? globalShortcut
            quickPickShortcut = obj["quick_pick_shortcut"] as? String ?? quickPickShortcut
            defaultPrompt = obj["default_prompt"] as? String ?? ""
            copyResult = obj["copy_result"] as? Bool ?? false
            pinIndicator = obj["pin_indicator"] as? Bool ?? false
            if let raw = obj["slash_prompts"] {
                let data = try? JSONSerialization.data(withJSONObject: raw)
                slashPrompts = (try? JSONDecoder().decode([SlashPrompt].self, from: data ?? Data())) ?? []
            }
        }
        if let data = try? Data(contentsOf: authURL),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            accessToken = obj["access_token"] as? String ?? ""
            email = obj["email"] as? String ?? ""
        }
    }

    func save() {
        let settings: [String: Any] = [
            "global_shortcut": globalShortcut,
            "quick_pick_shortcut": quickPickShortcut,
            "default_prompt": defaultPrompt,
            "copy_result": copyResult,
            "pin_indicator": pinIndicator,
            "slash_prompts": (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(slashPrompts))) ?? []
        ]
        if let data = try? JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted]) {
            try? data.write(to: settingsURL, options: .atomic)
        }
        let auth: [String: Any] = ["access_token": accessToken, "email": email]
        if let data = try? JSONSerialization.data(withJSONObject: auth, options: [.prettyPrinted]) {
            try? data.write(to: authURL, options: .atomic)
        }
    }

    func setAuth(token: String, email: String) {
        accessToken = token
        self.email = email
        save()
    }

    func clearAuth() {
        accessToken = ""
        email = ""
        save()
    }
}

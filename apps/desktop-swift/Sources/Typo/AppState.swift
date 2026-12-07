import Foundation
import AppKit
import SwiftUI
import Combine

@MainActor
final class AppState: ObservableObject {
    let settings: SettingsStore
    let api: APIClient
    let auth: AuthManager
    let updater: Updater
    let shortcuts: ShortcutManager

    @Published var indicatorState: IndicatorState = .idle
    @Published var indicatorText = ""
    @Published var indicatorError = ""
    @Published var indicatorCommand = ""

    @Published var quickPickState: QuickPickState = .hidden
    @Published var quickPickSelection = ""
    @Published var quickPickQuery = ""
    @Published var quickPickIndex = 0
    @Published var quickPickResult = ""
    @Published var quickPickError = ""

    private var processing = false
    private var hideTask: Task<Void, Never>?

    enum IndicatorState: String { case idle, processing, result, error }
    enum QuickPickState: String { case hidden, search, processing, result, error }

    init() {
        let settings = SettingsStore()
        settings.load()
        let api = APIClient(settings: settings)
        self.settings = settings
        self.api = api
        self.auth = AuthManager(api: api, settings: settings)
        self.updater = Updater()
        self.shortcuts = ShortcutManager()

        shortcuts.onSelection = { [weak self] in
            Task { @MainActor in self?.triggerSelection() }
        }
        shortcuts.onQuickPick = { [weak self] in
            Task { @MainActor in self?.triggerQuickPick() }
        }
        shortcuts.bind(
            selection: settings.globalShortcut,
            quickPick: settings.quickPickShortcut
        )

        if settings.isLoggedIn {
            Task { await auth.syncPromptsFromServer() }
        }

        // Delayed silent update check (matches Tauri ~60s).
        Task {
            try? await Task.sleep(nanoseconds: 60_000_000_000)
            await updater.check()
        }
    }

    var filteredQuickPickPrompts: [SlashPrompt] {
        let query = quickPickQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return settings.slashPrompts.filter { prompt in
            guard !prompt.key.isEmpty, !prompt.value.isEmpty else { return false }
            if query.isEmpty { return true }
            let command = prompt.key.hasPrefix("/") ? prompt.key : "/\(prompt.key)"
            return command.lowercased().contains(query)
                || prompt.value.lowercased().contains(query)
                || prompt.aliases.contains { $0.lowercased().contains(query) }
        }
    }

    func triggerSelection() {
        guard !processing else { return }
        let text = SelectionService.capture()
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            indicatorState = .error
            indicatorError = String(localized: "No text to improve")
            scheduleHide(afterMs: 1500)
            return
        }
        Task { await runSelectionPipeline(text: text) }
    }

    func triggerQuickPick() {
        quickPickSelection = SelectionService.capture()
        quickPickQuery = ""
        quickPickIndex = 0
        quickPickResult = ""
        quickPickError = ""
        quickPickState = .search
        openWindow(id: "quick-pick")
    }

    func confirmQuickPick() {
        let prompts = filteredQuickPickPrompts
        let prompt: (key: String, value: String)
        if !prompts.isEmpty {
            let index = min(max(quickPickIndex, 0), prompts.count - 1)
            let item = prompts[index]
            let key = item.key.hasPrefix("/") ? item.key : "/\(item.key)"
            prompt = (key, item.value)
        } else if !quickPickQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            prompt = ("/custom", quickPickQuery.trimmingCharacters(in: .whitespacesAndNewlines))
        } else {
            return
        }

        quickPickState = .processing
        Task {
            do {
                let result = try await api.complete(
                    text: quickPickSelection,
                    prompt: prompt.value,
                    promptKey: prompt.key
                )
                quickPickResult = result
                quickPickState = .result
            } catch {
                quickPickError = error.localizedDescription
                quickPickState = .error
            }
        }
    }

    func insertQuickPickResult() {
        let text = quickPickResult
        quickPickState = .hidden
        closeWindow(id: "quick-pick")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            _ = PasteService.paste(text)
        }
    }

    func copyQuickPickResult() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(quickPickResult, forType: .string)
        quickPickState = .hidden
        closeWindow(id: "quick-pick")
    }

    func hideQuickPick() {
        quickPickState = .hidden
        closeWindow(id: "quick-pick")
    }

    func saveSettings() {
        settings.save()
        shortcuts.bind(selection: settings.globalShortcut, quickPick: settings.quickPickShortcut)
        if settings.isLoggedIn {
            Task { try? await api.patchDefaultPrompt(settings.defaultPrompt) }
        }
    }

    private func runSelectionPipeline(text: String) async {
        processing = true
        defer { processing = false }
        let resolved = SlashPrompts.resolve(
            text: text,
            defaultPrompt: settings.defaultPrompt,
            map: SlashPrompts.parseMap(settings.slashPrompts)
        )
        indicatorState = .processing
        indicatorText = resolved.text
        indicatorCommand = resolved.command
        indicatorError = ""
        openWindow(id: "indicator")

        do {
            let output = try await api.complete(
                text: resolved.text,
                prompt: resolved.prompt,
                promptKey: resolved.command.isEmpty ? "/default" : resolved.command
            )
            indicatorState = .result
            indicatorText = output
            _ = PasteService.paste(output)
            if settings.copyResult {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(output, forType: .string)
            }
            scheduleHide(afterMs: 1000)
        } catch {
            let message = error.localizedDescription
            if message.localizedCaseInsensitiveContains("429")
                || message.localizedCaseInsensitiveContains("rate limit") {
                indicatorError = String(localized: "Rate limit exceeded. Sign in for Unlimited Access")
                scheduleHide(afterMs: 15000)
            } else {
                indicatorError = message
                scheduleHide(afterMs: 2500)
            }
            indicatorState = .error
        }
    }

    private func scheduleHide(afterMs: UInt64) {
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(nanoseconds: afterMs * 1_000_000)
            guard !Task.isCancelled else { return }
            if settings.pinIndicator {
                indicatorState = .idle
            } else {
                indicatorState = .idle
                closeWindow(id: "indicator")
            }
        }
    }

    private func openWindow(id: String) {
        // Best-effort: show a window whose title/identifier matches.
        for window in NSApp.windows {
            let title = window.title.lowercased()
            if id == "indicator", title.contains("typo"), !title.contains("quick"), !title.contains("updater"), !title.contains("settings") {
                window.level = .floating
                window.makeKeyAndOrderFront(nil)
                return
            }
            if id == "quick-pick", title.contains("quick") {
                window.level = .floating
                window.makeKeyAndOrderFront(nil)
                return
            }
            if id == "updater", title.contains("updater") {
                window.makeKeyAndOrderFront(nil)
                return
            }
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private func closeWindow(id: String) {
        for window in NSApp.windows {
            let title = window.title.lowercased()
            let match = (id == "indicator" && title == "typo")
                || (id == "quick-pick" && title.contains("quick"))
                || (id == "updater" && title.contains("updater"))
            if match { window.orderOut(nil) }
        }
    }
}

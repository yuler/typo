import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        }
        return true
    }
}

@main
struct TypoApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(appState)
                .frame(minWidth: 560, minHeight: 480)
        }

        Window("Typo", id: "indicator") {
            IndicatorView()
                .environmentObject(appState)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 280, height: 56)

        Window("Typo Quick Pick", id: "quick-pick") {
            QuickPickView()
                .environmentObject(appState)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 380, height: 440)

        Window("Typo Updater", id: "updater") {
            UpdateView()
                .environmentObject(appState)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 420, height: 320)
    }
}

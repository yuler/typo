import SwiftUI

/// The standard macOS Settings window with icon tabs along the top.
struct SettingsView: View {
  enum Tab: Hashable { case general, shortcuts, prompts, ai, account, about }

  @State private var tab: Tab = .general

  var body: some View {
    TabView(selection: $tab) {
      GeneralTab()
        .tabItem { Label("General", systemImage: "gearshape") }
        .tag(Tab.general)
      ShortcutsTab()
        .tabItem { Label("Shortcuts", systemImage: "command") }
        .tag(Tab.shortcuts)
      PromptsTab()
        .tabItem { Label("Prompts", systemImage: "text.bubble") }
        .tag(Tab.prompts)
      AITab()
        .tabItem { Label("AI", systemImage: "sparkles") }
        .tag(Tab.ai)
      AccountTab()
        .tabItem { Label("Account", systemImage: "person.crop.circle") }
        .tag(Tab.account)
      AboutTab()
        .tabItem { Label("About", systemImage: "info.circle") }
        .tag(Tab.about)
    }
    .frame(width: 680)
  }
}

/// Right-aligned labels in a fixed column, like the prototype's settings forms.
struct SettingsForm<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    Form { content }
      .formStyle(.columns)
      .padding(.horizontal, 40)
      .padding(.vertical, 24)
      .frame(maxWidth: .infinity, alignment: .top)
  }
}

struct GeneralTab: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    @Bindable var preferences = model.preferences

    SettingsForm {
      Section {
        LabeledContent("Startup:") {
          Toggle("Launch typo at login", isOn: $preferences.launchAtLogin)
        }
        LabeledContent("Selection:") {
          Toggle("Select all when nothing is selected", isOn: $preferences.autoSelectAll)
        }
        LabeledContent("Result:") {
          Toggle("Copy result to clipboard", isOn: $preferences.copyResult)
        }
      }

      Section {
        Picker("Indicator:", selection: $preferences.indicatorMode) {
          Text("Pinned · always visible").tag(IndicatorMode.pinned)
          Text("Auto · while working").tag(IndicatorMode.auto)
          Text("Silent · menu bar only").tag(IndicatorMode.silent)
        }
        .pickerStyle(.radioGroup)
      }

      Section {
        Picker("Language:", selection: $preferences.language) {
          Text("System").tag(AppLanguage.system)
          Text(verbatim: "English").tag(AppLanguage.english)
          Text(verbatim: "中文").tag(AppLanguage.chinese)
        }
        .fixedSize()
        if preferences.needsRestartForLanguage {
          LabeledContent {
            HStack(spacing: 8) {
              Text("Restart typo to apply.").foregroundStyle(.secondary)
              Button("Restart") { AppRelauncher.relaunch() }
            }
          } label: {
            EmptyView()
          }
        }
        LabeledContent("Logs:") {
          Button("Open log folder") {
            try? FileManager.default.createDirectory(at: AppEnvironment.logsDirectory, withIntermediateDirectories: true)
            NSWorkspace.shared.open(AppEnvironment.logsDirectory)
          }
        }
      }
    }
    .onAppear { model.preferences.refreshLaunchAtLogin() }
  }
}

enum AppRelauncher {
  @MainActor
  static func relaunch() {
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.createsNewApplicationInstance = true
    NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, _ in
      DispatchQueue.main.async { NSApp.terminate(nil) }
    }
  }
}

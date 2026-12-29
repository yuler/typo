import SwiftUI

/// The standard macOS Settings window with icon tabs along the top.
struct SettingsView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    @Bindable var model = model

    TabView(selection: $model.settingsTab) {
      GeneralTab()
        .tabItem { Label("General", systemImage: "gearshape") }
        .tag(SettingsTab.general)
      ShortcutsTab()
        .tabItem { Label("Shortcuts", systemImage: "command") }
        .tag(SettingsTab.shortcuts)
      PromptsTab()
        .tabItem { Label("Prompts", systemImage: "text.bubble") }
        .tag(SettingsTab.prompts)
      AITab()
        .tabItem { Label("AI", systemImage: "sparkles") }
        .tag(SettingsTab.ai)
      AccountTab()
        .tabItem { Label("Account", systemImage: "person.crop.circle") }
        .tag(SettingsTab.account)
      AboutTab()
        .tabItem { Label("About", systemImage: "info.circle") }
        .tag(SettingsTab.about)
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
        LabeledContent("CLI engine:") {
          VStack(alignment: .leading, spacing: 6) {
            if preferences.cliAvailable {
              HStack(spacing: 6) {
                Text(verbatim: preferences.cliPath)
                  .font(.system(size: 11, design: .monospaced))
                  .foregroundStyle(.secondary)
                  .textSelection(.enabled)
                if let version = preferences.cliVersion {
                  Text(verbatim: "v\(version)")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                      (preferences.cliNeedsUpdate ? Color.orange : Color.secondary).opacity(0.14),
                      in: Capsule()
                    )
                    .foregroundStyle(preferences.cliNeedsUpdate ? .orange : .secondary)
                }
              }
              if preferences.cliNeedsUpdate {
                Text("CLI version does not match Typo v\(AppEnvironment.version). Update recommended.")
                  .font(.system(size: 11))
                  .foregroundStyle(.orange)
              }
            }
            else {
              Text(verbatim: preferences.cliError ?? String(localized: "typo CLI not found"))
                .foregroundStyle(.orange)
            }
            if case let .installing(status, progress) = model.cliInstall {
              HStack(spacing: 8) {
                if let progress {
                  ProgressView(value: progress)
                    .frame(maxWidth: 160)
                }
                else {
                  Spinner(size: 12)
                }
                Text(verbatim: status)
                  .font(.system(size: 11))
                  .foregroundStyle(.secondary)
              }
            }
            else {
              if case let .failed(message) = model.cliInstall {
                Text(verbatim: message)
                  .font(.system(size: 11))
                  .foregroundStyle(.orange)
              }
              HStack(spacing: 8) {
                if !preferences.cliAvailable {
                  Button("Install CLI") {
                    Task { await model.installOrUpdateCLI() }
                  }
                  .buttonStyle(.borderedProminent)
                }
                else if preferences.cliNeedsUpdate {
                  Button("Update CLI to v\(AppEnvironment.version)") {
                    Task { await model.installOrUpdateCLI() }
                  }
                  .buttonStyle(.borderedProminent)
                }
                Button("Recheck CLI") {
                  Task { await model.refreshCLI() }
                }
                Link("Releases", destination: AppEnvironment.cliReleasesURL)
              }
            }
            TextField("Custom CLI path (optional)", text: $preferences.customCliPath)
              .textFieldStyle(.roundedBorder)
              .frame(maxWidth: 360)
          }
        }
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
      .onChange(of: preferences.autoSelectAll) { _, _ in
        Task { await model.pushPreferencesToCLI() }
      }
      .onChange(of: preferences.copyResult) { _, _ in
        Task { await model.pushPreferencesToCLI() }
      }

      Section {
        Picker(selection: indicatorModeBinding) {
          Text("Pinned · always visible")
            .tag(IndicatorMode.pinned)
            .disabled(!preferences.canPinIndicator)
          Text("Auto · while working").tag(IndicatorMode.auto)
          Text("Silent · menu bar only").tag(IndicatorMode.silent)
        } label: {
          Text("Indicator:")
            .onTapGesture {
              guard NSEvent.modifierFlags.contains(.option) else { return }
              let on = preferences.toggleForceNotchPreview()
              PreviewToast.show(on ? "Notch preview on" : "Notch preview off")
            }
        }
        .pickerStyle(.radioGroup)
        .help("Option-click the label to preview the notch indicator on non-notched displays.")

        if !preferences.canPinIndicator {
          LabeledContent {
            Text("Pinned is only available at the top on notched displays.")
              .font(.system(size: 11))
              .foregroundStyle(.secondary)
          } label: {
            EmptyView()
          }
        }

        Picker("Position:", selection: $preferences.indicatorPosition) {
          Text("Top").tag(IndicatorPosition.top)
          Text("Bottom").tag(IndicatorPosition.bottom)
          Text("Near cursor").tag(IndicatorPosition.cursor)
        }
        .pickerStyle(.segmented)
        .fixedSize()
        .disabled(preferences.indicatorMode == .silent)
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
    .onAppear {
      model.preferences.refreshLaunchAtLogin()
      model.preferences.refreshScreenNotch()
      Task { await model.refreshCLI() }
    }
  }

  private var indicatorModeBinding: Binding<IndicatorMode> {
    Binding(
      get: { model.preferences.effectiveIndicatorMode },
      set: { mode in
        if mode == .pinned, !model.preferences.canPinIndicator { return }
        model.preferences.indicatorMode = mode
      }
    )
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

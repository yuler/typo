import SwiftUI
import TypoKit

struct AITab: View {
  @Environment(AppModel.self) private var model
  @State private var deepseekKey = ""
  @State private var deepseekModel = ""
  @State private var bailianKey = ""
  @State private var bailianModel = ""
  @State private var ollamaModelInput = ""
  @State private var customBaseUrl = ""
  @State private var customKey = ""
  @State private var customModel = ""

  private var ai: AIConfig { model.aiConfig }

  var body: some View {
    SettingsForm {
      Section {
        Picker("Provider:", selection: Binding(
          get: { ai.provider },
          set: { next in Task { await ai.setProvider(next) } }
        )) {
          ForEach(AIProviderKind.allCases) { kind in
            Text(verbatim: kind.displayName).tag(kind)
          }
        }
        .fixedSize()

        switch ai.provider {
        case .typo:
          typoSection
        case .deepseek:
          deepseekSection
        case .bailian:
          bailianSection
        case .ollama:
          ollamaSection
        case .custom:
          customSection
        }
      }

      if ai.provider.isDirect {
        Section {
          Toggle("Sync direct refinements to account", isOn: Binding(
            get: { ai.syncHistory },
            set: { next in Task { await ai.setSyncHistory(next) } }
          ))
          .disabled(!model.account.isSignedIn)

          LabeledContent {
            directNoticeText
              .settingsNote()
          } label: {
            EmptyView()
          }
        }
      }

      if let feedback = ai.feedback {
        Section {
          LabeledContent {
            Text(verbatim: feedback)
              .font(.system(size: 11.5))
              .foregroundStyle(Color.accentColor)
          } label: {
            EmptyView()
          }
        }
      }

      if let error = ai.error {
        Section {
          LabeledContent {
            Text(verbatim: error)
              .font(.system(size: 11.5))
              .foregroundStyle(.orange)
          } label: {
            EmptyView()
          }
        }
      }
    }
    .task {
      await ai.reload()
      syncDraftsFromConfig()
    }
    .onChange(of: ai.isLoaded) { _, _ in syncDraftsFromConfig() }
    .onChange(of: ai.provider) { _, _ in syncDraftsFromConfig() }
  }

  @ViewBuilder
  private var typoSection: some View {
    LabeledContent("Model:") {
      Text("Chosen by Typo Cloud")
    }
    LabeledContent("Usage:") {
      if model.account.isSignedIn {
        Text("Signed in. Refinements are saved to your account.")
      }
      else {
        Text("Without an account: 5 refinements every 15 minutes.")
      }
    }
  }

  @ViewBuilder
  private var deepseekSection: some View {
    LabeledContent("API Key:") {
      HStack(spacing: 8) {
        SecureField(ai.deepseekKeySet ? "Configured (enter new key to replace)" : "sk-…", text: $deepseekKey)
          .textFieldStyle(.roundedBorder)
        Button("Save") {
          let value = deepseekKey.trimmingCharacters(in: .whitespacesAndNewlines)
          guard !value.isEmpty else { return }
          Task {
            await ai.saveConfig(key: "deepseek_api_key", value: value, successMessage: String(localized: "DeepSeek API key saved."))
            deepseekKey = ""
          }
        }
        .disabled(deepseekKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
    LabeledContent("Model:") {
      HStack(spacing: 8) {
        TextField("deepseek-chat", text: $deepseekModel)
          .textFieldStyle(.roundedBorder)
          .onSubmit { saveDeepseekModel() }
        Button("Save") { saveDeepseekModel() }
          .disabled(deepseekModel.trimmingCharacters(in: .whitespacesAndNewlines) == ai.deepseekModel)
      }
    }
  }

  @ViewBuilder
  private var bailianSection: some View {
    LabeledContent("API Key:") {
      HStack(spacing: 8) {
        SecureField(ai.bailianKeySet ? "Configured (enter new key to replace)" : "sk-…", text: $bailianKey)
          .textFieldStyle(.roundedBorder)
        Button("Save") {
          let value = bailianKey.trimmingCharacters(in: .whitespacesAndNewlines)
          guard !value.isEmpty else { return }
          Task {
            await ai.saveConfig(key: "bailian_api_key", value: value, successMessage: String(localized: "Alibaba Bailian API key saved."))
            bailianKey = ""
          }
        }
        .disabled(bailianKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      }
    }
    LabeledContent("Model:") {
      HStack(spacing: 8) {
        TextField("qwen-plus", text: $bailianModel)
          .textFieldStyle(.roundedBorder)
          .onSubmit { saveBailianModel() }
        Button("Save") { saveBailianModel() }
          .disabled(bailianModel.trimmingCharacters(in: .whitespacesAndNewlines) == ai.bailianModel)
      }
    }
  }

  @ViewBuilder
  private var ollamaSection: some View {
    LabeledContent("Status:") {
      HStack(spacing: 8) {
        Circle()
          .fill(ai.ollamaAvailable ? Color.green : Color.red)
          .frame(width: 7, height: 7)
        if ai.isLoadingOllama {
          Text("Checking Ollama…")
            .foregroundStyle(.secondary)
        }
        else if ai.ollamaAvailable {
          Text("Connected (\(ai.ollamaHost))")
            .foregroundStyle(.secondary)
        }
        else {
          Text("Unreachable (\(ai.ollamaHost))")
            .foregroundStyle(.secondary)
        }
        Spacer()
        Button("Refresh") {
          Task { await ai.refreshOllama() }
        }
        .disabled(ai.isLoadingOllama)
      }
    }
    if !ai.ollamaModels.isEmpty {
      Picker("Model:", selection: Binding(
        get: { ai.ollamaModel },
        set: { next in
          Task {
            await ai.saveConfig(key: "ollama_model", value: next, successMessage: String(localized: "Ollama model updated."))
          }
        }
      )) {
        if ai.ollamaModel.isEmpty || !ai.ollamaModels.contains(where: { $0.name == ai.ollamaModel }) {
          Text(ai.ollamaModel.isEmpty ? String(localized: "Select a model") : ai.ollamaModel)
            .tag(ai.ollamaModel)
        }
        ForEach(ai.ollamaModels) { item in
          Text(verbatim: item.displayName).tag(item.name)
        }
      }
    }
    else {
      LabeledContent("Model:") {
        HStack(spacing: 8) {
          TextField("qwen2.5:7b", text: $ollamaModelInput)
            .textFieldStyle(.roundedBorder)
            .onSubmit { saveOllamaModel() }
          Button("Save") { saveOllamaModel() }
            .disabled(ollamaModelInput.trimmingCharacters(in: .whitespacesAndNewlines) == ai.ollamaModel)
        }
      }
    }
  }

  @ViewBuilder
  private var customSection: some View {
    LabeledContent("Base URL:") {
      TextField("https://api.openai.com/v1", text: $customBaseUrl)
        .textFieldStyle(.roundedBorder)
        .onSubmit { saveCustomSettings() }
    }
    LabeledContent("Model:") {
      TextField("gpt-4o-mini", text: $customModel)
        .textFieldStyle(.roundedBorder)
        .onSubmit { saveCustomSettings() }
    }
    LabeledContent("API Key:") {
      SecureField(ai.customKeySet ? "Configured (optional, enter to replace)" : "Optional", text: $customKey)
        .textFieldStyle(.roundedBorder)
        .onSubmit { saveCustomSettings() }
    }
    LabeledContent {
      HStack {
        Button("Save") { saveCustomSettings() }
          .disabled(
            customBaseUrl.trimmingCharacters(in: .whitespacesAndNewlines) == ai.customBaseUrl
              && customModel.trimmingCharacters(in: .whitespacesAndNewlines) == ai.customModel
              && customKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
          )
        Spacer()
      }
    } label: {
      EmptyView()
    }
  }

  private var directNoticeText: Text {
    if !model.account.isSignedIn {
      return Text("Requests go directly to this provider without Typo Cloud limits. Sign in to sync refinement history across devices.")
    }
    else if ai.syncHistory {
      return Text("Requests go directly to this provider. Completed refinements are synced asynchronously to your Typo account.")
    }
    else {
      return Text("Requests go directly to this provider and are not sent to Typo Cloud.")
    }
  }

  private func syncDraftsFromConfig() {
    deepseekModel = ai.deepseekModel
    bailianModel = ai.bailianModel
    ollamaModelInput = ai.ollamaModel
    customBaseUrl = ai.customBaseUrl
    customModel = ai.customModel
  }

  private func saveDeepseekModel() {
    let value = deepseekModel.trimmingCharacters(in: .whitespacesAndNewlines)
    Task {
      await ai.saveConfig(key: "deepseek_model", value: value, successMessage: String(localized: "DeepSeek model saved."))
    }
  }

  private func saveBailianModel() {
    let value = bailianModel.trimmingCharacters(in: .whitespacesAndNewlines)
    Task {
      await ai.saveConfig(key: "bailian_model", value: value, successMessage: String(localized: "Alibaba Bailian model saved."))
    }
  }

  private func saveOllamaModel() {
    let value = ollamaModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
    Task {
      await ai.saveConfig(key: "ollama_model", value: value, successMessage: String(localized: "Ollama model saved."))
    }
  }

  private func saveCustomSettings() {
    let baseUrl = customBaseUrl.trimmingCharacters(in: .whitespacesAndNewlines)
    let modelName = customModel.trimmingCharacters(in: .whitespacesAndNewlines)
    let key = customKey.trimmingCharacters(in: .whitespacesAndNewlines)
    Task {
      if baseUrl != ai.customBaseUrl {
        await ai.saveConfig(key: "custom_base_url", value: baseUrl)
      }
      if modelName != ai.customModel {
        await ai.saveConfig(key: "custom_model", value: modelName)
      }
      if !key.isEmpty {
        await ai.saveConfig(key: "custom_api_key", value: key)
        customKey = ""
      }
      await ai.saveConfig(key: "custom_model", value: modelName, successMessage: String(localized: "Custom provider settings saved."))
    }
  }
}

struct AccountTab: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    VStack(spacing: 16) {
      if model.account.isSignedIn {
        signedIn(model.account.identity ?? Identity(email: String(localized: "Signed in")))
      }
      else {
        signedOut
      }
    }
    .frame(maxWidth: .infinity)
    .padding(32)
  }

  private func signedIn(_ identity: Identity) -> some View {
    VStack(spacing: 14) {
      Avatar(identity: identity, size: 64)
      VStack(spacing: 2) {
        Text(verbatim: identity.name ?? identity.email).font(.system(size: 15, weight: .semibold))
        if identity.name != nil {
          Text(verbatim: identity.email).foregroundStyle(.secondary)
        }
      }
      Text("Prompts and history sync with Typo Cloud.")
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
      HStack(spacing: 10) {
        Button("Manage on the web") { NSWorkspace.shared.open(AppEnvironment.cloudURL) }
        Button("Sign out") { Task { await model.account.signOut() } }
      }
    }
  }

  private var signedOut: some View {
    VStack(spacing: 14) {
      Image(systemName: "person.crop.circle.badge.plus")
        .font(.system(size: 44, weight: .light))
        .foregroundStyle(Color.accentColor)
      Text("Sign in to Typo Cloud").font(.system(size: 15, weight: .semibold))
      Text("Keep your prompts and history in sync across devices, without the anonymous limit.")
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 360)
      SignInControls()
    }
  }
}

private struct Avatar: View {
  let identity: Identity
  let size: CGFloat

  private var initials: String {
    let source = identity.name ?? identity.email
    let words = source.split(whereSeparator: { $0 == " " || $0 == "@" || $0 == "." })
    return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
  }

  var body: some View {
    Circle()
      .fill(Color.accentColor.gradient)
      .frame(width: size, height: size)
      .overlay {
        Text(verbatim: initials)
          .font(.system(size: size * 0.36, weight: .semibold, design: .rounded))
          .foregroundStyle(.white)
      }
  }
}

struct AboutTab: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    @Bindable var updater = model.updater

    VStack(spacing: 10) {
      AppMark(size: 64)
      Text(verbatim: "Typo").font(.system(size: 20, weight: .bold))
      Text("Version \(AppEnvironment.version) (\(AppEnvironment.build))")
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .textSelection(.enabled)
      Text("Refine selected text in any app.")
        .font(.system(size: 12))
        .padding(.top, 2)

      VStack(spacing: 8) {
        HStack(spacing: 8) {
          if let available = updater.availableVersion {
            Button("Update to v\(available)…") {
              updater.checkForUpdates()
            }
            .buttonStyle(.borderedProminent)
          }
          else {
            Button("Check for Updates…") {
              updater.checkForUpdates()
            }
            .disabled(updater.isChecking)
          }
          if updater.isChecking {
            Spinner(size: 12)
          }
        }

        updateStatusText

        Toggle("Automatically check for updates", isOn: $updater.automaticallyChecksForUpdates)
          .toggleStyle(.checkbox)
          .font(.system(size: 11.5))
          .disabled(!updater.isConfigured)
      }
      .padding(.top, 6)

      HStack(spacing: 10) {
        Button("Website") { NSWorkspace.shared.open(AppEnvironment.webURL) }
        Button("GitHub") { NSWorkspace.shared.open(AppEnvironment.repositoryURL) }
      }
      .padding(.top, 6)
      Text(verbatim: "© yuler")
        .font(.system(size: 10.5))
        .foregroundStyle(.tertiary)
        .padding(.top, 8)
    }
    .frame(maxWidth: .infinity)
    .padding(32)
  }

  @ViewBuilder
  private var updateStatusText: some View {
    switch model.updater.status {
    case .idle:
      EmptyView()
    case .checking:
      Text("Checking for updates…")
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    case .upToDate:
      Text("You're up to date.")
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    case let .available(version):
      Text("Typo v\(version) is available.")
        .font(.system(size: 11))
        .foregroundStyle(Color.accentColor)
    case let .unavailable(message):
      Text(verbatim: message)
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    case let .failed(message):
      Text(verbatim: message)
        .font(.system(size: 11))
        .foregroundStyle(.orange)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 360)
    }
  }
}

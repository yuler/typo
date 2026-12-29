import Foundation
import Observation
import TypoKit

enum AIProviderKind: String, CaseIterable, Identifiable {
  case typo
  case deepseek
  case bailian
  case ollama
  case custom

  var id: String { rawValue }

  var isDirect: Bool { self != .typo }

  var displayName: String {
    switch self {
    case .typo: "Typo Cloud"
    case .deepseek: "DeepSeek"
    case .bailian: String(localized: "Alibaba Bailian")
    case .ollama: String(localized: "Ollama (Local)")
    case .custom: String(localized: "Custom")
    }
  }
}

/// Manages AI provider settings stored in the CLI (`~/.config/typo/settings.json` & `auth.json`).
@MainActor
@Observable
final class AIConfig {
  var provider: AIProviderKind = .typo
  var deepseekKeySet = false
  var deepseekModel = ""
  var bailianKeySet = false
  var bailianModel = ""
  var ollamaModel = ""
  var customBaseUrl = ""
  var customKeySet = false
  var customModel = ""
  var syncHistory = true

  var ollamaAvailable = false
  var ollamaHost = "http://localhost:11434"
  var ollamaModels: [OllamaModel] = []
  var isLoadingOllama = false

  var isLoaded = false
  var error: String?
  var feedback: String?

  @ObservationIgnored private let cli: CliEngine
  @ObservationIgnored private var feedbackTask: Task<Void, Never>?

  init(cli: CliEngine) {
    self.cli = cli
  }

  func reload() async {
    do {
      let snapshot = try await cli.configList()
      apply(snapshot)
      isLoaded = true
      error = nil
      if provider == .ollama {
        await refreshOllama()
      }
    }
    catch {
      self.error = ErrorText.describe(error)
    }
  }

  func setProvider(_ next: AIProviderKind) async {
    guard next != provider else { return }
    let previous = provider
    provider = next
    do {
      try await cli.configSet(key: "ai_provider", value: next.rawValue)
      error = nil
      if next == .ollama {
        await refreshOllama()
      }
    }
    catch {
      provider = previous
      self.error = ErrorText.describe(error)
    }
  }

  func setSyncHistory(_ enabled: Bool) async {
    let previous = syncHistory
    syncHistory = enabled
    do {
      try await cli.configSet(key: "sync_history", value: enabled ? "true" : "false")
      error = nil
    }
    catch {
      syncHistory = previous
      self.error = ErrorText.describe(error)
    }
  }

  func saveConfig(key: String, value: String, successMessage: String? = nil) async {
    do {
      try await cli.configSet(key: key, value: value)
      let snapshot = try await cli.configList()
      apply(snapshot)
      error = nil
      if let successMessage {
        flash(successMessage)
      }
    }
    catch {
      self.error = ErrorText.describe(error)
    }
  }

  func refreshOllama() async {
    isLoadingOllama = true
    defer { isLoadingOllama = false }
    async let statusTask = try? cli.ollamaStatus()
    async let modelsTask = try? cli.ollamaModels()
    let (status, models) = await (statusTask, modelsTask)
    if let status {
      ollamaAvailable = status.available
      ollamaHost = status.host
    }
    else {
      ollamaAvailable = false
    }
    ollamaModels = models ?? []
  }

  private func apply(_ snapshot: ConfigSnapshot) {
    provider = AIProviderKind(rawValue: snapshot.aiProvider) ?? .typo
    deepseekKeySet = !snapshot.deepseekApiKey.isEmpty
    deepseekModel = snapshot.deepseekModel
    bailianKeySet = !snapshot.bailianApiKey.isEmpty
    bailianModel = snapshot.bailianModel
    ollamaModel = snapshot.ollamaModel
    customBaseUrl = snapshot.customBaseUrl
    customKeySet = !snapshot.customApiKey.isEmpty
    customModel = snapshot.customModel
    syncHistory = snapshot.syncHistory
  }

  private func flash(_ message: String) {
    feedback = message
    feedbackTask?.cancel()
    feedbackTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(2))
      guard !Task.isCancelled else { return }
      self?.feedback = nil
    }
  }
}

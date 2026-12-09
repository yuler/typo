import Foundation
import Observation
import TypoKit

/// The default prompt and slash prompts. Signed in, Typo Cloud is the source of truth and a copy is
/// cached for offline launches; signed out, they live only on this Mac.
@MainActor
@Observable
final class PromptLibrary {
  struct Snapshot: Codable {
    var defaultPrompt: String
    var slashPrompts: [SlashPrompt]
  }

  private(set) var defaultPrompt = ""
  private(set) var slashPrompts: [SlashPrompt] = []
  private(set) var isSyncing = false
  private(set) var syncError: String?

  @ObservationIgnored private let api: TypoAPI
  @ObservationIgnored private let account: Account
  @ObservationIgnored private let localFile = JSONFile<Snapshot>(AppEnvironment.supportDirectory.appendingPathComponent("prompts.json"))
  @ObservationIgnored private let cloudFile = JSONFile<Snapshot>(AppEnvironment.supportDirectory.appendingPathComponent("prompts-cloud.json"))

  var canAddPrompt: Bool { slashPrompts.count < SlashPrompt.maxCount }

  init(api: TypoAPI, account: Account) {
    self.api = api
    self.account = account
    loadCached()
  }

  /// Resolves a `/key` in `text`, falling back to the default prompt.
  func resolve(_ text: String) -> ResolvedPrompt {
    SlashPromptResolver.resolve(text, defaultPrompt: defaultPrompt, prompts: slashPrompts)
  }

  /// Switches to the cached copy for the current account state, then pulls from Typo Cloud when signed in.
  func reload() async {
    loadCached()
    guard let token = account.token else { return }
    isSyncing = true
    defer { isSyncing = false }
    do {
      async let remoteDefault = api.defaultPrompt(token: token)
      async let remoteSlash = api.slashPrompts(token: token)
      let fetchedDefault = try await remoteDefault
      let fetchedSlash = try await remoteSlash
      defaultPrompt = fetchedDefault ?? ""
      slashPrompts = fetchedSlash
      syncError = nil
      persist()
    }
    catch {
      fail(error, "Prompt sync")
    }
  }

  func setDefaultPrompt(_ value: String) async throws {
    if let token = account.token {
      do {
        try await api.updateDefaultPrompt(value, token: token)
      }
      catch {
        fail(error, "Save default prompt")
        throw error
      }
    }
    defaultPrompt = value
    persist()
  }

  /// Creates `prompt`, or updates it when its id already exists.
  func save(_ prompt: SlashPrompt) async throws {
    let isNew = !slashPrompts.contains { $0.id == prompt.id }
    if isNew, !canAddPrompt { throw SlashPromptValidation.limitReached }
    if let problem = SlashPromptValidation.validate(prompt, against: slashPrompts.filter { $0.id != prompt.id }) {
      throw problem
    }

    var saved = prompt
    if let token = account.token {
      do {
        if isNew {
          saved = try await api.createSlashPrompt(prompt, token: token)
        }
        else {
          saved = try await api.updateSlashPrompt(prompt, token: token)
        }
      }
      catch {
        fail(error, "Save slash prompt")
        throw error
      }
    }
    if let index = slashPrompts.firstIndex(where: { $0.id == prompt.id }) {
      slashPrompts[index] = saved
    }
    else {
      slashPrompts.append(saved)
    }
    persist()
  }

  func delete(_ prompt: SlashPrompt) async throws {
    if let token = account.token {
      do {
        try await api.deleteSlashPrompt(id: prompt.id, token: token)
      }
      catch {
        fail(error, "Delete slash prompt")
        throw error
      }
    }
    slashPrompts.removeAll { $0.id == prompt.id }
    persist()
  }

  private var file: JSONFile<Snapshot> { account.isSignedIn ? cloudFile : localFile }

  private func loadCached() {
    if let snapshot = file.load() {
      defaultPrompt = snapshot.defaultPrompt
      slashPrompts = snapshot.slashPrompts
    }
    else {
      defaultPrompt = ""
      slashPrompts = account.isSignedIn ? [] : SlashPrompt.defaults
    }
  }

  private func persist() {
    do {
      try file.save(Snapshot(defaultPrompt: defaultPrompt, slashPrompts: slashPrompts))
    }
    catch {
      Log.error("Saving prompts failed: \(error.localizedDescription)")
    }
  }

  private func fail(_ error: Error, _ action: String) {
    Log.error("\(action) failed: \(error)")
    if case APIError.unauthorized = error { account.handleUnauthorized() }
    syncError = ErrorText.describe(error)
  }
}

extension SlashPromptValidation: @retroactive LocalizedError {
  public var errorDescription: String? {
    switch self {
    case let .invalidKey(trigger):
      String(localized: "\(trigger) must start with / followed by letters, digits or _.")
    case .emptyValue:
      String(localized: "The instruction can't be empty.")
    case let .duplicateTrigger(trigger):
      String(localized: "\(trigger) is already used by another prompt.")
    case .limitReached:
      String(localized: "You can have up to \(SlashPrompt.maxCount) slash prompts.")
    }
  }
}

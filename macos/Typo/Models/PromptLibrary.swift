import Foundation
import Observation
import TypoKit

/// Default and slash prompts via `typo config` / `typo prompts`.
@MainActor
@Observable
final class PromptLibrary {
  private(set) var defaultPrompt = ""
  private(set) var slashPrompts: [SlashPrompt] = []
  private(set) var isSyncing = false
  private(set) var syncError: String?

  @ObservationIgnored private let cli: CliEngine
  @ObservationIgnored private let account: Account

  var canAddPrompt: Bool { slashPrompts.count < SlashPrompt.maxCount }

  init(cli: CliEngine, account: Account) {
    self.cli = cli
    self.account = account
  }

  func resolve(_ text: String) -> ResolvedPrompt {
    SlashPromptResolver.resolve(text, defaultPrompt: defaultPrompt, prompts: slashPrompts)
  }

  func reload() async {
    isSyncing = true
    defer { isSyncing = false }
    do {
      if account.isSignedIn {
        try? await cli.promptsSync()
      }
      let config = try await cli.configList()
      defaultPrompt = config.defaultPrompt
      slashPrompts = config.slashPrompts.isEmpty && !account.isSignedIn
        ? SlashPrompt.defaults
        : config.slashPrompts
      syncError = nil
    }
    catch let error as CliError where error.isUnauthorized {
      account.handleUnauthorized()
      fail(error, "Prompt sync")
    }
    catch {
      fail(error, "Prompt sync")
    }
  }

  func setDefaultPrompt(_ value: String) async throws {
    do {
      try await cli.promptsDefault(value)
      defaultPrompt = value
    }
    catch {
      fail(error, "Save default prompt")
      throw error
    }
  }

  func save(_ prompt: SlashPrompt) async throws {
    let isNew = !slashPrompts.contains { $0.id == prompt.id }
    if isNew, !canAddPrompt { throw SlashPromptValidation.limitReached }
    if let problem = SlashPromptValidation.validate(prompt, against: slashPrompts.filter { $0.id != prompt.id }) {
      throw problem
    }

    do {
      if isNew {
        try await cli.promptsAdd(key: prompt.key, value: prompt.value, aliases: prompt.aliases)
      }
      else {
        try await cli.promptsUpdate(
          target: prompt.id,
          key: prompt.key,
          value: prompt.value,
          aliases: prompt.aliases
        )
      }
      await reload()
    }
    catch {
      fail(error, "Save slash prompt")
      throw error
    }
  }

  func delete(_ prompt: SlashPrompt) async throws {
    do {
      try await cli.promptsDelete(target: prompt.id)
      slashPrompts.removeAll { $0.id == prompt.id }
    }
    catch {
      fail(error, "Delete slash prompt")
      throw error
    }
  }

  private func fail(_ error: Error, _ action: String) {
    Log.error("\(action) failed: \(error)")
    if let error = error as? CliError, error.isUnauthorized {
      account.handleUnauthorized()
    }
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

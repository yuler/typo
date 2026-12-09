import Foundation
import Observation
import TypoKit

/// Runs refinements and publishes their progress for the status capsule and menu bar icon.
@MainActor
@Observable
final class Refiner {
  enum Phase: Equatable {
    case idle
    case working(label: String, since: Date)
    case succeeded(String)
    case failed(String)
  }

  private(set) var phase: Phase = .idle

  @ObservationIgnored private let api: TypoAPI
  @ObservationIgnored private let account: Account
  @ObservationIgnored private let prompts: PromptLibrary
  @ObservationIgnored private let history: HistoryStore
  @ObservationIgnored private let preferences: Preferences
  @ObservationIgnored private var resetTask: Task<Void, Never>?

  var isWorking: Bool {
    if case .working = phase { return true }
    return false
  }

  init(api: TypoAPI, account: Account, prompts: PromptLibrary, history: HistoryStore, preferences: Preferences) {
    self.api = api
    self.account = account
    self.prompts = prompts
    self.history = history
    self.preferences = preferences
  }

  /// The ⇧⌘X flow: read the selection, refine it with its slash prompt (or the default), paste it back.
  func refineSelection() async {
    guard !isWorking else { return }
    guard Accessibility.isTrusted else {
      Accessibility.requestTrust()
      fail(RefineError.needsAccessibility)
      return
    }
    guard let selection = await TextBridge.captureSelection(selectAllIfEmpty: preferences.autoSelectAll),
          !selection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      fail(RefineError.noSelection)
      return
    }

    let resolved = prompts.resolve(selection)
    do {
      let output = try await complete(text: resolved.text, prompt: resolved.prompt, command: resolved.command)
      await TextBridge.replaceSelection(with: output, keepOnClipboard: preferences.copyResult)
    }
    catch {
      // Already reported by `complete`.
    }
  }

  /// Sends one completion, records it in History and reports progress. Shared with Quick Pick.
  func complete(text: String, prompt: String, command: String?) async throws -> String {
    resetTask?.cancel()
    phase = .working(label: Self.label(for: command), since: Date())
    let started = ContinuousClock.now
    do {
      let output = try await api.complete(text: text, prompt: prompt, promptKey: command, token: account.token)
      guard !output.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw RefineError.emptyResult }
      let milliseconds = Int((ContinuousClock.now - started) / .milliseconds(1))
      history.record(HistoryEntry(input: text, output: output, prompt: prompt, promptKey: command ?? HistoryEntry.defaultKey, durationMs: milliseconds))
      let seconds = String(format: "%.1fs", Double(milliseconds) / 1000)
      succeed(String(localized: "Done · \(seconds)"))
      return output
    }
    catch {
      if case APIError.unauthorized = error { account.handleUnauthorized() }
      fail(error)
      throw error
    }
  }

  /// A short confirmation such as "Copied", shown like a finished refinement.
  func notify(_ message: String) {
    succeed(message)
  }

  func fail(_ error: Error) {
    Log.error("Refine failed: \(error)")
    settle(.failed(ErrorText.describe(error)), after: .seconds(3))
  }

  private func succeed(_ message: String) {
    settle(.succeeded(message), after: .milliseconds(1600))
  }

  private func settle(_ phase: Phase, after delay: Duration) {
    self.phase = phase
    resetTask?.cancel()
    resetTask = Task { [weak self] in
      try? await Task.sleep(for: delay)
      guard !Task.isCancelled else { return }
      self?.phase = .idle
    }
  }

  private static func label(for command: String?) -> String {
    guard let command else { return String(localized: "Polishing") }
    return String(localized: "Running \(command)")
  }
}

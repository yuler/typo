import Foundation
import Observation
import TypoKit

/// Runs refinements through the CLI and publishes progress for the status capsule.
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

  @ObservationIgnored private let cli: CliEngine
  @ObservationIgnored private let account: Account
  @ObservationIgnored private let history: HistoryStore
  @ObservationIgnored private let preferences: Preferences
  @ObservationIgnored private var resetTask: Task<Void, Never>?

  var isWorking: Bool {
    if case .working = phase { return true }
    return false
  }

  init(cli: CliEngine, account: Account, history: HistoryStore, preferences: Preferences) {
    self.cli = cli
    self.account = account
    self.history = history
    self.preferences = preferences
  }

  /// ⇧⌘X: CLI captures selection, refines, and pastes.
  func refineSelection() async {
    guard !isWorking else { return }
    guard preferences.cliAvailable else {
      fail(RefineError.needsCLI)
      return
    }

    resetTask?.cancel()
    phase = .working(label: String(localized: "Polishing"), since: Date())
    let started = ContinuousClock.now

    do {
      for try await event in cli.refineSelection(
        prompt: nil,
        autoselect: preferences.autoSelectAll,
        copy: preferences.copyResult
      ) {
        switch event {
        case .capturing:
          phase = .working(label: String(localized: "Capturing"), since: Date())
        case let .processing(_, command, _):
          phase = .working(label: Self.label(for: command), since: Date())
        case let .done(result, _, _, delivery):
          guard !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RefineError.emptyResult
          }
          let milliseconds = Int((ContinuousClock.now - started) / .milliseconds(1))
          let seconds = String(format: "%.1fs", Double(milliseconds) / 1000)
          let suffix = delivery == "copied" ? String(localized: " · copied") : ""
          succeed(String(localized: "Done · \(seconds)\(suffix)"))
          await history.reload()
          return
        case let .error(code, message):
          if code == "unauthorized" { account.handleUnauthorized() }
          if code == "empty_selection" { throw RefineError.noSelection }
          throw CliError.nonZeroExit(code: code, message: message, exitCode: 1)
        case .cancelled:
          phase = .idle
          return
        }
      }
    }
    catch {
      fail(error)
    }
  }

  /// Quick Pick: refine without paste; caller pastes via `cli.paste` after preview.
  func complete(text: String, prompt: String, command: String?) async throws -> String {
    resetTask?.cancel()
    phase = .working(label: Self.label(for: command), since: Date())
    let started = ContinuousClock.now
    do {
      let promptArg = command ?? prompt
      for try await event in cli.refineText(input: text, prompt: promptArg) {
        switch event {
        case .capturing, .processing:
          continue
        case let .done(result, _, _, _):
          guard !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw RefineError.emptyResult
          }
          let milliseconds = Int((ContinuousClock.now - started) / .milliseconds(1))
          let seconds = String(format: "%.1fs", Double(milliseconds) / 1000)
          succeed(String(localized: "Done · \(seconds)"))
          await history.reload()
          return result
        case let .error(code, message):
          if code == "unauthorized" { account.handleUnauthorized() }
          throw CliError.nonZeroExit(code: code, message: message, exitCode: 1)
        case .cancelled:
          throw CancellationError()
        }
      }
      throw RefineError.emptyResult
    }
    catch {
      fail(error)
      throw error
    }
  }

  func pasteResult(_ text: String) async throws {
    _ = try await cli.paste(text, copy: preferences.copyResult)
  }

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

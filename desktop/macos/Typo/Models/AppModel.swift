import AppKit
import KeyboardShortcuts
import Observation
import TypoKit

/// Owns every model and overlay; injected into SwiftUI with `.environment`.
@MainActor
@Observable
final class AppModel {
  let cli: CliEngine
  let preferences: Preferences
  let account: Account
  let prompts: PromptLibrary
  let history: HistoryStore
  let refiner: Refiner

  /// Polled, because macOS posts no notification when Accessibility access changes.
  private(set) var isAccessibilityTrusted = Accessibility.isTrusted

  @ObservationIgnored private(set) var indicator: IndicatorController!
  @ObservationIgnored private(set) var quickPick: QuickPickController!
  @ObservationIgnored private var trustTask: Task<Void, Never>?

  init() {
    let preferences = Preferences()
    let cli = CliEngine()
    let account = Account(cli: cli)
    let prompts = PromptLibrary(cli: cli, account: account)
    let history = HistoryStore(cli: cli, account: account)
    let refiner = Refiner(cli: cli, account: account, history: history, preferences: preferences)
    self.cli = cli
    self.preferences = preferences
    self.account = account
    self.prompts = prompts
    self.history = history
    self.refiner = refiner
    indicator = IndicatorController(model: self)
    quickPick = QuickPickController(model: self)

    account.onChange = { [weak self] in
      Task { await self?.sync() }
    }
  }

  /// Show onboarding until Accessibility, CLI, and sign-in (or skip) are done.
  var needsOnboarding: Bool {
    !isAccessibilityTrusted
      || !preferences.cliAvailable
      || (!account.isSignedIn && !preferences.skippedSignIn)
  }

  func start() {
    Log.info("Typo \(AppEnvironment.version) (\(AppEnvironment.build)) starting; CLI-forward")

    KeyboardShortcuts.onKeyUp(for: .refine) { [weak self] in
      Task { @MainActor in await self?.refiner.refineSelection() }
    }
    KeyboardShortcuts.onKeyUp(for: .quickPick) { [weak self] in
      Task { @MainActor in await self?.quickPick.toggle() }
    }

    indicator.start()
    watchAccessibility()

    Task {
      await refreshCLI()
      if preferences.cliAvailable {
        await account.refresh()
        await pushPreferencesToCLI()
        await sync()
      }
    }
  }

  func refreshCLI() async {
    do {
      let url = try await cli.resolve(customPath: preferences.customCliPath)
      preferences.cliPath = url.path
      preferences.cliAvailable = true
      preferences.cliError = nil
    }
    catch {
      preferences.cliPath = ""
      preferences.cliAvailable = false
      preferences.cliError = ErrorText.describe(error)
      Log.error("CLI probe failed: \(error)")
    }
  }

  func sync() async {
    guard preferences.cliAvailable else { return }
    async let promptsDone: Void = prompts.reload()
    async let historyDone: Void = history.reload()
    _ = await (promptsDone, historyDone)
  }

  func pushPreferencesToCLI() async {
    guard preferences.cliAvailable else { return }
    try? await cli.configSet(key: "autoselect", value: preferences.autoSelectAll ? "true" : "false")
    try? await cli.configSet(key: "copy_result", value: preferences.copyResult ? "true" : "false")
  }

  func requestAccessibility() {
    Accessibility.requestTrust()
    watchAccessibility()
  }

  private func watchAccessibility() {
    trustTask?.cancel()
    trustTask = Task { [weak self] in
      while !Task.isCancelled {
        let trusted = Accessibility.isTrusted
        if self?.isAccessibilityTrusted != trusted { self?.isAccessibilityTrusted = trusted }
        try? await Task.sleep(for: .seconds(trusted ? 10 : 1.5))
      }
    }
  }
}

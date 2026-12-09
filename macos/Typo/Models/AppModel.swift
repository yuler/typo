import AppKit
import KeyboardShortcuts
import Observation
import TypoKit

/// Owns every model and overlay; injected into SwiftUI with `.environment`.
@MainActor
@Observable
final class AppModel {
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
    let api = TypoAPI(baseURL: AppEnvironment.apiBaseURL, userAgent: AppEnvironment.userAgent)
    let preferences = Preferences()
    let account = Account(api: api)
    let prompts = PromptLibrary(api: api, account: account)
    let history = HistoryStore(api: api, account: account)
    self.preferences = preferences
    self.account = account
    self.prompts = prompts
    self.history = history
    refiner = Refiner(api: api, account: account, prompts: prompts, history: history, preferences: preferences)
    indicator = IndicatorController(model: self)
    quickPick = QuickPickController(model: self)

    account.onChange = { [weak self] in
      Task { await self?.sync() }
    }
  }

  /// Show onboarding in the menu bar until Accessibility is granted and sign-in was done or skipped.
  var needsOnboarding: Bool {
    !isAccessibilityTrusted || (!account.isSignedIn && !preferences.skippedSignIn)
  }

  func start() {
    Log.info("Typo \(AppEnvironment.version) (\(AppEnvironment.build)) starting; API \(AppEnvironment.apiBaseURL.absoluteString)")

    KeyboardShortcuts.onKeyUp(for: .refine) { [weak self] in
      Task { @MainActor in await self?.refiner.refineSelection() }
    }
    KeyboardShortcuts.onKeyUp(for: .quickPick) { [weak self] in
      Task { @MainActor in await self?.quickPick.toggle() }
    }

    indicator.start()
    watchAccessibility()

    Task {
      await account.refresh()
      await sync()
    }
  }

  /// Pulls prompts and history for the current account state.
  func sync() async {
    async let promptsDone: Void = prompts.reload()
    async let historyDone: Void = history.reload()
    _ = await (promptsDone, historyDone)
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

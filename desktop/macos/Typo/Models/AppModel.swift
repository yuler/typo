import AppKit
import KeyboardShortcuts
import Observation
import TypoKit

/// State of the in-app CLI downloader/installer.
enum CliInstallState: Equatable {
  case idle
  case installing(status: String, progress: Double?)
  case failed(String)

  var isInstalling: Bool {
    if case .installing = self { return true }
    return false
  }
}

/// Settings window tabs, shared so menu actions can open a specific tab.
enum SettingsTab: Hashable {
  case general, shortcuts, prompts, ai, account, about
}

/// Owns every model and overlay; injected into SwiftUI with `.environment`.
@MainActor
@Observable
final class AppModel {
  let cli: CliEngine
  let preferences: Preferences
  let account: Account
  let aiConfig: AIConfig
  let prompts: PromptLibrary
  let history: HistoryStore
  let flashcards: FlashcardStore
  let refiner: Refiner
  let updater: AppUpdater

  /// Active tab in the Settings window.
  var settingsTab: SettingsTab = .general

  /// Polled, because macOS posts no notification when Accessibility access changes.
  private(set) var isAccessibilityTrusted = Accessibility.isTrusted
  private(set) var cliInstall: CliInstallState = .idle

  @ObservationIgnored private(set) var indicator: IndicatorController!
  @ObservationIgnored private(set) var quickPick: QuickPickController!
  @ObservationIgnored private var trustTask: Task<Void, Never>?
  @ObservationIgnored private var activationObserver: NotificationObserverToken?
  @ObservationIgnored private var isRefreshingCLI = false

  init() {
    let preferences = Preferences()
    let cli = CliEngine()
    let account = Account(cli: cli)
    let aiConfig = AIConfig(cli: cli)
    let prompts = PromptLibrary(cli: cli, account: account)
    let history = HistoryStore(cli: cli, account: account)
    let flashcards = FlashcardStore(cli: cli, account: account)
    let refiner = Refiner(cli: cli, account: account, history: history, preferences: preferences)
    let updater = AppUpdater(cli: cli)
    self.cli = cli
    self.preferences = preferences
    self.account = account
    self.aiConfig = aiConfig
    self.prompts = prompts
    self.history = history
    self.flashcards = flashcards
    self.refiner = refiner
    self.updater = updater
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
      Task { @MainActor in
        guard let self else { return }
        if !self.refiner.isWorking {
          self.indicator.dropQuickPickCursorAnchorForShortcutRefine()
        }
        await self.refiner.refineSelection()
      }
    }
    KeyboardShortcuts.onKeyUp(for: .quickPick) { [weak self] in
      Task { @MainActor in await self?.quickPick.toggle() }
    }

    indicator.start()
    updater.start()
    watchAccessibility()

    // Pure event-driven CLI recheck whenever the app becomes active.
    activationObserver = NotificationObserverToken(NotificationCenter.default.addObserver(
      forName: NSApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor in await self?.refreshCLI() }
    })

    Task {
      await refreshCLI()
    }
  }

  func refreshCLI() async {
    guard !isRefreshingCLI else { return }
    isRefreshingCLI = true
    defer { isRefreshingCLI = false }

    let wasAvailable = preferences.cliAvailable
    let previousPath = preferences.cliPath
    let previousVersion = preferences.cliVersion

    do {
      let url = try await cli.resolve(customPath: preferences.customCliPath, forceRecheck: true)
      let version = await cli.cliVersion()
      preferences.cliPath = url.path
      preferences.cliVersion = version
      preferences.cliIsBundled = cli.isUsingBundledCLI
      preferences.cliAvailable = true
      preferences.cliError = nil

      if !wasAvailable || previousPath != url.path || previousVersion != version {
        await account.refresh()
        await pushPreferencesToCLI()
        await sync()
      }
    }
    catch {
      preferences.cliPath = ""
      preferences.cliVersion = nil
      preferences.cliIsBundled = false
      preferences.cliAvailable = false
      preferences.cliError = ErrorText.describe(error)
      Log.error("CLI probe failed: \(error)")
    }
  }

  func installOrUpdateCLI() async {
    guard !cliInstall.isInstalling else { return }
    let appVersion = AppEnvironment.version
    let targetVersion = appVersion == "0.0.0" ? nil : appVersion
    cliInstall = .installing(status: String(localized: "Downloading typo CLI…"), progress: nil)

    // Prefer CLI self-update (`typo update --to <ver> --json`) when a CLI is already installed.
    // Fall back to Swift's bootstrap `CliInstaller` when CLI is missing or an older CLI lacks `update`.
    if preferences.cliAvailable {
      do {
        if try await selfUpdateCLI(to: targetVersion) {
          cliInstall = .idle
          await refreshCLI()
          return
        }
      }
      catch {
        Log.info("CLI self-update unavailable, falling back to bootstrap installer: \(error.localizedDescription)")
      }
    }

    do {
      let installedURL = try await CliInstaller.install(version: targetVersion) { [weak self] step in
        Task { @MainActor [weak self] in
          guard let self else { return }
          switch step {
          case let .downloading(fraction):
            self.cliInstall = .installing(status: String(localized: "Downloading typo CLI…"), progress: fraction)
          case .verifying:
            self.cliInstall = .installing(status: String(localized: "Verifying checksum…"), progress: nil)
          case .extracting:
            self.cliInstall = .installing(status: String(localized: "Installing…"), progress: nil)
          case .done:
            break
          }
        }
      }
      Log.info("Installed typo CLI to \(installedURL.path)")
      if !preferences.customCliPath.isEmpty {
        preferences.customCliPath = ""
      }
      cliInstall = .idle
      await refreshCLI()
    }
    catch {
      Log.error("CLI install failed: \(error)")
      cliInstall = .failed(error.localizedDescription)
    }
  }

  private func selfUpdateCLI(to targetVersion: String?) async throws -> Bool {
    var completed = false
    for try await event in cli.updateCLI(to: targetVersion) {
      switch event {
      case .checking:
        cliInstall = .installing(status: String(localized: "Checking for CLI update…"), progress: nil)
      case let .downloading(_, progress):
        cliInstall = .installing(status: String(localized: "Downloading typo CLI…"), progress: progress)
      case .verifying:
        cliInstall = .installing(status: String(localized: "Verifying checksum…"), progress: nil)
      case .extracting:
        cliInstall = .installing(status: String(localized: "Installing…"), progress: nil)
      case let .done(version, path):
        Log.info("Self-updated typo CLI\(version.map { " to v\($0)" } ?? "") at \(path)")
        completed = true
      case let .error(_, message):
        throw CliError.nonZeroExit(code: "update_failed", message: message, exitCode: 1)
      case .cancelled:
        throw CliError.cancelled
      }
    }
    return completed
  }

  func sync() async {
    guard preferences.cliAvailable else { return }
    async let aiDone: Void = aiConfig.reload()
    async let promptsDone: Void = prompts.reload()
    async let historyDone: Void = history.reload()
    _ = await (aiDone, promptsDone, historyDone)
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

/// Owns a NotificationCenter block observer and removes it when released.
private final class NotificationObserverToken {
  private let token: NSObjectProtocol

  init(_ token: NSObjectProtocol) {
    self.token = token
  }

  deinit {
    NotificationCenter.default.removeObserver(token)
  }
}

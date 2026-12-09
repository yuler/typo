import AppKit
import Observation
import TypoKit

/// When the status capsule at the top of the screen is visible.
enum IndicatorMode: String, CaseIterable, Identifiable {
  /// Always visible, showing Ready when idle.
  case pinned
  /// Only while working, and briefly after.
  case auto
  /// Never; only the menu bar icon changes.
  case silent

  var id: String { rawValue }
}

enum AppLanguage: String, CaseIterable, Identifiable {
  case system
  case english = "en"
  case chinese = "zh-Hans"

  var id: String { rawValue }
}

/// Local, per-Mac settings backed by `UserDefaults`.
@MainActor
@Observable
final class Preferences {
  @ObservationIgnored private let defaults: UserDefaults
  /// KVO on the `forceNotchPreview` defaults key. Unlike `UserDefaults.didChangeNotification`,
  /// KVO also fires when another process (for example `defaults write`) changes the key.
  @ObservationIgnored private var forceNotchPreviewObservation: NSKeyValueObservation?
  /// The language the process started with, to tell whether a restart is pending.
  @ObservationIgnored private let launchLanguage: AppLanguage

  var autoSelectAll: Bool {
    didSet { defaults.set(autoSelectAll, forKey: Key.autoSelectAll) }
  }

  var copyResult: Bool {
    didSet { defaults.set(copyResult, forKey: Key.copyResult) }
  }

  var indicatorMode: IndicatorMode {
    didSet { defaults.set(indicatorMode.rawValue, forKey: Key.indicatorMode) }
  }

  /// Hidden preview: draw the notch silhouette on displays without a physical notch.
  /// Toggle via Option-click on Settings → Indicator, or:
  /// `defaults write cc.yuler.typo.macos forceNotchPreview -bool true`
  var forceNotchPreview: Bool {
    didSet { defaults.set(forceNotchPreview, forKey: Key.forceNotchPreview) }
  }

  var language: AppLanguage {
    didSet { Self.apply(language, to: defaults) }
  }

  /// Read from and written to `SMAppService`, so it reflects changes made in System Settings.
  var launchAtLogin: Bool {
    didSet {
      if launchAtLogin != LaunchAtLogin.isEnabled { LaunchAtLogin.set(launchAtLogin) }
    }
  }

  /// The user chose "Not now" on the sign-in step of onboarding.
  var skippedSignIn: Bool {
    didSet { defaults.set(skippedSignIn, forKey: Key.skippedSignIn) }
  }

  /// Absolute path override when `typo` is not on PATH.
  var customCliPath: String {
    didSet { defaults.set(customCliPath, forKey: Key.customCliPath) }
  }

  /// Last successful CLI probe (not persisted).
  var cliPath = ""
  var cliAvailable = false
  var cliVersion: SemanticVersion?
  var cliError: String?

  /// True when an installed CLI is older than this app or has a different major version.
  /// Dev builds (`0.0.0`) skip the warning.
  var cliNeedsUpdate: Bool {
    guard cliAvailable,
          let appVersion = SemanticVersion(AppEnvironment.version),
          appVersion != SemanticVersion(0, 0, 0),
          let installed = cliVersion else { return false }
    return installed < appVersion || installed.major != appVersion.major
  }

  var needsRestartForLanguage: Bool { language != launchLanguage }

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    defaults.register(defaults: [
      Key.autoSelectAll: true,
      Key.copyResult: false,
      Key.indicatorMode: IndicatorMode.auto.rawValue,
      Key.forceNotchPreview: false,
    ])
    autoSelectAll = defaults.bool(forKey: Key.autoSelectAll)
    copyResult = defaults.bool(forKey: Key.copyResult)
    indicatorMode = IndicatorMode(rawValue: defaults.string(forKey: Key.indicatorMode) ?? "") ?? .auto
    forceNotchPreview = defaults.bool(forKey: Key.forceNotchPreview)
    skippedSignIn = defaults.bool(forKey: Key.skippedSignIn)
    customCliPath = defaults.string(forKey: Key.customCliPath) ?? ""
    launchAtLogin = LaunchAtLogin.isEnabled
    let language = Self.currentLanguage(defaults)
    self.language = language
    launchLanguage = language

    forceNotchPreviewObservation = defaults.observe(\.forceNotchPreview, options: [.new]) { [weak self] _, _ in
      if Thread.isMainThread {
        MainActor.assumeIsolated { self?.refreshForceNotchPreview() }
      }
      else {
        Task { @MainActor in self?.refreshForceNotchPreview() }
      }
    }
  }

  func refreshLaunchAtLogin() {
    let enabled = LaunchAtLogin.isEnabled
    if launchAtLogin != enabled { launchAtLogin = enabled }
  }

  /// Copy the stored `forceNotchPreview` value into memory, for example after an external `defaults write`.
  func refreshForceNotchPreview() {
    let value = defaults.bool(forKey: Key.forceNotchPreview)
    if forceNotchPreview != value { forceNotchPreview = value }
  }

  /// Flip the hidden notch preview and return the new value.
  @discardableResult
  func toggleForceNotchPreview() -> Bool {
    forceNotchPreview.toggle()
    return forceNotchPreview
  }

  private enum Key {
    static let autoSelectAll = "autoSelectAll"
    static let copyResult = "copyResult"
    static let indicatorMode = "indicatorMode"
    static let forceNotchPreview = "forceNotchPreview"
    static let skippedSignIn = "skippedSignIn"
    static let customCliPath = "customCliPath"
    static let appleLanguages = "AppleLanguages"
  }

  /// An app-level `AppleLanguages` override; Foundation reads it at launch.
  private static func currentLanguage(_ defaults: UserDefaults) -> AppLanguage {
    guard defaults.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?[Key.appleLanguages] != nil,
          let first = defaults.stringArray(forKey: Key.appleLanguages)?.first else { return .system }
    return AppLanguage(rawValue: first) ?? .system
  }

  private static func apply(_ language: AppLanguage, to defaults: UserDefaults) {
    if language == .system {
      defaults.removeObject(forKey: Key.appleLanguages)
    }
    else {
      defaults.set([language.rawValue], forKey: Key.appleLanguages)
    }
  }
}

private extension UserDefaults {
  /// Exposes the `forceNotchPreview` defaults key as a KVO-compliant key path.
  /// The property name must match the defaults key for KVO to observe it.
  @objc dynamic var forceNotchPreview: Bool { bool(forKey: "forceNotchPreview") }
}

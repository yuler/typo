import AppKit
import Observation
import Sparkle

/// Current status of the in-app Sparkle updater, rendered in About and MenuBarPopover.
enum AppUpdateStatus: Equatable {
  case idle
  case checking
  case upToDate
  case available(version: String)
  case unavailable(String)
  case failed(String)
}

/// Bridges Sparkle 2 (`SPUStandardUpdaterController`) into `@Observable` SwiftUI state.
///
/// Background scheduled checks use gentle reminders (`available(version:)`) so the menu bar
/// popover can show a non-intrusive banner instead of stealing focus with a modal dialog.
/// Explicit user actions ("Check for Updates…" or clicking the banner) present Sparkle's
/// native update/install UI.
@MainActor
@Observable
final class AppUpdater {
  private(set) var status: AppUpdateStatus = .idle
  private(set) var availableVersion: String?
  private(set) var canCheckForUpdates = false

  var automaticallyChecksForUpdates: Bool {
    didSet {
      guard isConfigured, let updater = controller?.updater else { return }
      if updater.automaticallyChecksForUpdates != automaticallyChecksForUpdates {
        updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates
      }
    }
  }

  /// True only in signed release builds that embed a Sparkle EdDSA public key.
  var isConfigured: Bool {
    !AppEnvironment.isDevBuild && !AppEnvironment.sparklePublicEDKey.isEmpty
  }

  var isChecking: Bool {
    status == .checking
  }

  @ObservationIgnored private var controller: SPUStandardUpdaterController?
  @ObservationIgnored private var delegateBridge: SparkleDelegateBridge?
  @ObservationIgnored private var canCheckObservation: NSKeyValueObservation?
  @ObservationIgnored private var isUserInitiatedCheck = false

  init() {
    automaticallyChecksForUpdates = true
  }

  func start() {
    guard isConfigured else {
      Log.info("Sparkle updater skipped (dev build or missing SUPublicEDKey)")
      canCheckForUpdates = false
      return
    }

    let bridge = SparkleDelegateBridge(owner: self)
    let controller = SPUStandardUpdaterController(
      startingUpdater: false,
      updaterDelegate: bridge,
      userDriverDelegate: bridge
    )
    self.delegateBridge = bridge
    self.controller = controller

    automaticallyChecksForUpdates = controller.updater.automaticallyChecksForUpdates
    canCheckForUpdates = controller.updater.canCheckForUpdates
    canCheckObservation = controller.updater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
      let canCheck = updater.canCheckForUpdates
      Task { @MainActor [weak self] in
        self?.canCheckForUpdates = canCheck
      }
    }

    controller.startUpdater()
  }

  /// Triggered by user clicking "Check for Updates…" or the popover update banner.
  func checkForUpdates() {
    guard isConfigured, let controller else {
      status = .unavailable(String(localized: "Updates are only available in signed release builds."))
      return
    }
    guard controller.updater.canCheckForUpdates else { return }

    isUserInitiatedCheck = true
    status = .checking
    NSApp.activate()
    controller.checkForUpdates(nil)
  }

  // MARK: - Delegate callbacks

  fileprivate func handleFoundUpdate(version: String) {
    availableVersion = version
    status = .available(version: version)
  }

  fileprivate func handleNoUpdateFound() {
    availableVersion = nil
    status = .upToDate
    isUserInitiatedCheck = false
  }

  fileprivate func handleAbort(error: Error) {
    let nsError = error as NSError
    // Sparkle reports "up to date" as SUErrorDomain code 1001 (SUNoUpdateError).
    if nsError.domain == SUSparkleErrorDomain, nsError.code == Int(SUError.noUpdateError.rawValue) {
      handleNoUpdateFound()
      return
    }
    if isUserInitiatedCheck {
      status = .failed(error.localizedDescription)
    }
    else if availableVersion == nil {
      status = .idle
    }
    isUserInitiatedCheck = false
    Log.error("Sparkle update check aborted: \(error.localizedDescription)")
  }

  fileprivate func handleFinishedCycle() {
    if status == .checking {
      status = availableVersion.map { .available(version: $0) } ?? .idle
    }
    isUserInitiatedCheck = false
  }
}

/// Objective-C delegate bridge kept separate from `@Observable` `AppUpdater`.
private final class SparkleDelegateBridge: NSObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
  weak var owner: AppUpdater?

  init(owner: AppUpdater) {
    self.owner = owner
  }

  var supportsGentleScheduledUpdateReminders: Bool {
    true
  }

  func standardUserDriverShouldHandleShowingScheduledUpdate(
    _ update: SUAppcastItem,
    andInImmediateFocus immediateFocus: Bool
  ) -> Bool {
    // Let background checks update the gentle popover banner without stealing focus;
    // when the user explicitly triggers a check, show Sparkle's native dialog immediately.
    immediateFocus
  }

  func standardUserDriverWillHandleShowingUpdate(
    _ handleShowingUpdate: Bool,
    forUpdate update: SUAppcastItem,
    state: SPUUserUpdateState
  ) {
    let version = update.displayVersionString
    Task { @MainActor [weak owner] in
      owner?.handleFoundUpdate(version: version)
    }
  }

  func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
    let version = item.displayVersionString
    Task { @MainActor [weak owner] in
      owner?.handleFoundUpdate(version: version)
    }
  }

  func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: any Error) {
    Task { @MainActor [weak owner] in
      owner?.handleNoUpdateFound()
    }
  }

  func updater(_ updater: SPUUpdater, didAbortWithError error: any Error) {
    Task { @MainActor [weak owner] in
      owner?.handleAbort(error: error)
    }
  }

  func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
    Task { @MainActor [weak owner] in
      owner?.handleFinishedCycle()
    }
  }
}

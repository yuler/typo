import AppKit
import Observation
import Sparkle
import TypoKit

/// Current status of the in-app Sparkle updater, rendered in About and MenuBarPopover.
enum AppUpdateStatus: Equatable {
  case idle
  case checking
  case upToDate
  case available(version: String)
  case unavailable(String)
  case failed(String)
}

enum UpdateReadyStage: Equatable {
  case notDownloaded
  case downloaded
  case installing
}

enum UpdatePhase: Equatable {
  case available(stage: UpdateReadyStage)
  case downloading(received: UInt64, expected: UInt64)
  case extracting(progress: Double)
  case readyToInstall
  case installing(terminated: Bool)
  case upToDate
  case failed(String)
}

enum ChangelogState: Equatable {
  case loading
  case loaded(UpdateCheckResult)
  case unavailable
}

struct UpdateSession: Equatable {
  var currentVersion: String
  var targetVersion: String
  var releaseURL: URL
  var phase: UpdatePhase
  var changelog: ChangelogState
  var canCancel: Bool
  var isInformationalOnly: Bool
}

/// Bridges Sparkle 2 (`SPUUpdater` + custom `SPUUserDriver`) into `@Observable` SwiftUI state.
///
/// Background scheduled checks update the gentle banner in `MenuBarPopover` without stealing focus.
/// User-initiated checks present a native SwiftUI `UpdateWindow` with merged multi-release notes
/// fetched from `typo update --check` (gracefully degrading to a GitHub link if CLI is unavailable).
@MainActor
@Observable
final class AppUpdater {
  private(set) var status: AppUpdateStatus = .idle
  private(set) var availableVersion: String?
  private(set) var canCheckForUpdates = false
  private(set) var session: UpdateSession?

  var onPresentWindow: (() -> Void)?
  var onDismissWindow: (() -> Void)?

  var automaticallyChecksForUpdates: Bool {
    didSet {
      guard isConfigured, let updater else { return }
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

  @ObservationIgnored private let cli: CliEngine
  @ObservationIgnored private var updater: SPUUpdater?
  @ObservationIgnored private var driver: SparkleUserDriverBridge?
  @ObservationIgnored private var canCheckObservation: NSKeyValueObservation?
  @ObservationIgnored private var changelogTask: Task<Void, Never>?
  @ObservationIgnored private var isUserInitiatedCheck = false

  @ObservationIgnored private var pendingChoiceReply: ((SPUUserUpdateChoice) -> Void)?
  @ObservationIgnored private var pendingAcknowledgement: (() -> Void)?
  @ObservationIgnored private var pendingCancellation: (() -> Void)?
  @ObservationIgnored private var pendingRetryTermination: (() -> Void)?

  init(cli: CliEngine) {
    self.cli = cli
    automaticallyChecksForUpdates = true
  }

  func start() {
    guard isConfigured else {
      Log.info("Sparkle updater skipped (dev build or missing SUPublicEDKey)")
      canCheckForUpdates = false
      return
    }

    let bridge = SparkleUserDriverBridge(owner: self)
    let spuUpdater = SPUUpdater(
      hostBundle: Bundle.main,
      applicationBundle: Bundle.main,
      userDriver: bridge,
      delegate: bridge
    )
    self.driver = bridge
    self.updater = spuUpdater

    automaticallyChecksForUpdates = spuUpdater.automaticallyChecksForUpdates
    canCheckForUpdates = spuUpdater.canCheckForUpdates
    canCheckObservation = spuUpdater.observe(\.canCheckForUpdates, options: [.initial, .new]) { [weak self] updater, _ in
      let canCheck = updater.canCheckForUpdates
      Task { @MainActor [weak self] in
        self?.canCheckForUpdates = canCheck
      }
    }

    do {
      try spuUpdater.startUpdater()
    }
    catch {
      Log.error("Sparkle updater failed to start: \(error.localizedDescription)")
      status = .failed(error.localizedDescription)
    }
  }

  /// Triggered by user clicking "Check for Updates…" or the popover update banner.
  func checkForUpdates() {
    guard isConfigured, let updater else {
      status = .unavailable(String(localized: "Updates are only available in signed release builds."))
      return
    }
    if session != nil {
      onPresentWindow?()
      return
    }
    guard updater.canCheckForUpdates else { return }

    isUserInitiatedCheck = true
    status = .checking
    NSApp.activate()
    updater.checkForUpdates()
  }

  // MARK: - User Actions from UpdateWindow

  func installUpdate() {
    if let session, session.isInformationalOnly {
      NSWorkspace.shared.open(session.releaseURL)
      dismissUpdate()
      return
    }
    let reply = pendingChoiceReply
    pendingChoiceReply = nil
    reply?(.install)
  }

  func skipUpdate() {
    let reply = pendingChoiceReply
    pendingChoiceReply = nil
    reply?(.skip)
    closeSession()
  }

  func dismissUpdate() {
    if let reply = pendingChoiceReply {
      pendingChoiceReply = nil
      reply(.dismiss)
    }
    else if let ack = pendingAcknowledgement {
      pendingAcknowledgement = nil
      ack()
    }
    else if let cancel = pendingCancellation {
      pendingCancellation = nil
      cancel()
    }
    closeSession()
  }

  func cancelUpdate() {
    if let cancel = pendingCancellation {
      pendingCancellation = nil
      cancel()
    }
    closeSession()
  }

  func retryTermination() {
    pendingRetryTermination?()
  }

  /// Called when the user closes the UpdateWindow via its titlebar close button.
  func handleWindowClosed() {
    if let reply = pendingChoiceReply {
      pendingChoiceReply = nil
      reply(.dismiss)
    }
    if let ack = pendingAcknowledgement {
      pendingAcknowledgement = nil
      ack()
    }
    if let cancel = pendingCancellation {
      pendingCancellation = nil
      cancel()
    }
    changelogTask?.cancel()
    changelogTask = nil
    pendingRetryTermination = nil
    session = nil
  }

  // MARK: - Sparkle User Driver Callbacks

  fileprivate func handlePermissionRequest(reply: @escaping (SUUpdatePermissionResponse) -> Void) {
    reply(SUUpdatePermissionResponse(automaticUpdateChecks: automaticallyChecksForUpdates, sendSystemProfile: false))
  }

  fileprivate func handleUserInitiatedCheck(cancellation: @escaping () -> Void) {
    isUserInitiatedCheck = true
    status = .checking
    pendingCancellation = cancellation
  }

  fileprivate func handleUpdateFound(
    item: SUAppcastItem,
    state: SPUUserUpdateState,
    reply: @escaping (SPUUserUpdateChoice) -> Void
  ) {
    let version = item.displayVersionString
    availableVersion = version
    status = .available(version: version)
    pendingCancellation = nil

    // Background scheduled checks stay quiet and only surface the menu bar popover banner.
    if !state.userInitiated && !isUserInitiatedCheck {
      reply(.dismiss)
      return
    }

    let stage: UpdateReadyStage = switch state.stage {
    case .notDownloaded: .notDownloaded
    case .downloaded: .downloaded
    case .installing: .installing
    @unknown default: .notDownloaded
    }

    let releaseURL = item.infoURL
      ?? URL(string: "https://github.com/yuler/typo/releases/tag/v\(version)")
      ?? AppEnvironment.repositoryURL

    pendingChoiceReply = reply
    session = UpdateSession(
      currentVersion: AppEnvironment.version,
      targetVersion: version,
      releaseURL: releaseURL,
      phase: .available(stage: stage),
      changelog: .loading,
      canCancel: false,
      isInformationalOnly: item.isInformationOnlyUpdate
    )
    onPresentWindow?()
    loadChangelog(from: AppEnvironment.version, to: version)
  }

  fileprivate func handleUpdateNotFound(error: Error, acknowledgement: @escaping () -> Void) {
    availableVersion = nil
    status = .upToDate
    pendingCancellation = nil
    let shouldPresent = isUserInitiatedCheck
    isUserInitiatedCheck = false

    if shouldPresent {
      pendingAcknowledgement = acknowledgement
      session = UpdateSession(
        currentVersion: AppEnvironment.version,
        targetVersion: AppEnvironment.version,
        releaseURL: AppEnvironment.repositoryURL,
        phase: .upToDate,
        changelog: .unavailable,
        canCancel: false,
        isInformationalOnly: false
      )
      onPresentWindow?()
    }
    else {
      acknowledgement()
    }
  }

  fileprivate func handleUpdaterError(error: Error, acknowledgement: @escaping () -> Void) {
    let message = error.localizedDescription
    Log.error("Sparkle updater error: \(message)")
    status = .failed(message)
    pendingCancellation = nil
    pendingChoiceReply = nil
    let shouldPresent = isUserInitiatedCheck || session != nil
    isUserInitiatedCheck = false

    if shouldPresent {
      pendingAcknowledgement = acknowledgement
      if var current = session {
        current.phase = .failed(message)
        current.canCancel = false
        session = current
      }
      else {
        session = UpdateSession(
          currentVersion: AppEnvironment.version,
          targetVersion: availableVersion ?? AppEnvironment.version,
          releaseURL: AppEnvironment.repositoryURL,
          phase: .failed(message),
          changelog: .unavailable,
          canCancel: false,
          isInformationalOnly: false
        )
      }
      onPresentWindow?()
    }
    else {
      acknowledgement()
    }
  }

  fileprivate func handleDownloadInitiated(cancellation: @escaping () -> Void) {
    pendingCancellation = cancellation
    if var current = session {
      current.phase = .downloading(received: 0, expected: 0)
      current.canCancel = true
      session = current
    }
    onPresentWindow?()
  }

  fileprivate func handleDownloadExpectedLength(_ expectedLength: UInt64) {
    guard var current = session else { return }
    if case let .downloading(received, _) = current.phase {
      current.phase = .downloading(received: received, expected: expectedLength)
    }
    else {
      current.phase = .downloading(received: 0, expected: expectedLength)
    }
    session = current
  }

  fileprivate func handleDownloadReceivedData(length: UInt64) {
    guard var current = session else { return }
    if case let .downloading(received, expected) = current.phase {
      current.phase = .downloading(received: received + length, expected: expected)
    }
    else {
      current.phase = .downloading(received: length, expected: 0)
    }
    session = current
  }

  fileprivate func handleDownloadStartedExtracting() {
    pendingCancellation = nil
    guard var current = session else { return }
    current.phase = .extracting(progress: 0)
    current.canCancel = false
    session = current
  }

  fileprivate func handleExtractionProgress(_ progress: Double) {
    guard var current = session else { return }
    current.phase = .extracting(progress: min(max(progress, 0), 1))
    session = current
  }

  fileprivate func handleReadyToInstall(reply: @escaping (SPUUserUpdateChoice) -> Void) {
    pendingChoiceReply = reply
    pendingCancellation = nil
    if var current = session {
      current.phase = .readyToInstall
      current.canCancel = false
      session = current
    }
    onPresentWindow?()
  }

  fileprivate func handleInstallingUpdate(
    applicationTerminated: Bool,
    retryTerminatingApplication: @escaping () -> Void
  ) {
    pendingChoiceReply = nil
    pendingCancellation = nil
    pendingRetryTermination = applicationTerminated ? nil : retryTerminatingApplication
    if var current = session {
      current.phase = .installing(terminated: applicationTerminated)
      current.canCancel = false
      session = current
    }
    onPresentWindow?()
  }

  fileprivate func handleInstalledAndRelaunched(acknowledgement: @escaping () -> Void) {
    acknowledgement()
    closeSession()
  }

  fileprivate func handleDismissInstallation() {
    closeSession()
  }

  fileprivate func handleShowInFocus() {
    if session != nil {
      onPresentWindow?()
    }
  }

  // MARK: - SPUUpdaterDelegate Callbacks

  fileprivate func handleDelegateFoundUpdate(version: String) {
    availableVersion = version
    status = .available(version: version)
  }

  fileprivate func handleDelegateNoUpdateFound() {
    availableVersion = nil
    status = .upToDate
  }

  fileprivate func handleDelegateAbort(error: Error) {
    let nsError = error as NSError
    if nsError.domain == SUSparkleErrorDomain, nsError.code == Int(SUError.noUpdateError.rawValue) {
      handleDelegateNoUpdateFound()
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

  fileprivate func handleDelegateFinishedCycle() {
    if status == .checking {
      status = availableVersion.map { .available(version: $0) } ?? .idle
    }
    isUserInitiatedCheck = false
  }

  // MARK: - Private Helpers

  private func closeSession() {
    changelogTask?.cancel()
    changelogTask = nil
    pendingChoiceReply = nil
    pendingAcknowledgement = nil
    pendingCancellation = nil
    pendingRetryTermination = nil
    session = nil
    onDismissWindow?()
  }

  private func loadChangelog(from currentVersion: String, to targetVersion: String) {
    changelogTask?.cancel()
    let cliEngine = cli
    changelogTask = Task { [weak self] in
      do {
        let result = try await cliEngine.updateCheck(from: currentVersion, to: targetVersion)
        guard !Task.isCancelled else { return }
        await MainActor.run {
          guard let self, var current = self.session, current.targetVersion == targetVersion else { return }
          current.changelog = .loaded(result)
          self.session = current
        }
      }
      catch {
        guard !Task.isCancelled else { return }
        Log.info("Changelog fetch via CLI unavailable: \(error.localizedDescription)")
        await MainActor.run {
          guard let self, var current = self.session, current.targetVersion == targetVersion else { return }
          current.changelog = .unavailable
          self.session = current
        }
      }
    }
  }
}

/// Objective-C delegate & `SPUUserDriver` bridge kept separate from `@Observable` `AppUpdater`.
@MainActor
private final class SparkleUserDriverBridge: NSObject, SPUUserDriver, SPUUpdaterDelegate {
  weak var owner: AppUpdater?

  init(owner: AppUpdater) {
    self.owner = owner
  }

  // MARK: - SPUUserDriver

  func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
    owner?.handlePermissionRequest(reply: reply)
  }

  func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
    owner?.handleUserInitiatedCheck(cancellation: cancellation)
  }

  func showUpdateFound(
    with appcastItem: SUAppcastItem,
    state: SPUUserUpdateState,
    reply: @escaping (SPUUserUpdateChoice) -> Void
  ) {
    owner?.handleUpdateFound(item: appcastItem, state: state, reply: reply)
  }

  func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {
    // Release notes are fetched and merged via `typo update --check` instead of Sparkle's WebView.
  }

  func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {
    // Ignored: we do not render Sparkle's HTML release notes.
  }

  func showUpdateNotFoundWithError(_ error: any Error, acknowledgement: @escaping () -> Void) {
    owner?.handleUpdateNotFound(error: error, acknowledgement: acknowledgement)
  }

  func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
    owner?.handleUpdaterError(error: error, acknowledgement: acknowledgement)
  }

  func showDownloadInitiated(cancellation: @escaping () -> Void) {
    owner?.handleDownloadInitiated(cancellation: cancellation)
  }

  func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
    owner?.handleDownloadExpectedLength(expectedContentLength)
  }

  func showDownloadDidReceiveData(ofLength length: UInt64) {
    owner?.handleDownloadReceivedData(length: length)
  }

  func showDownloadDidStartExtractingUpdate() {
    owner?.handleDownloadStartedExtracting()
  }

  func showExtractionReceivedProgress(_ progress: Double) {
    owner?.handleExtractionProgress(progress)
  }

  func showReadyToInstallAndRelaunch(_ reply: @escaping (SPUUserUpdateChoice) -> Void) {
    owner?.handleReadyToInstall(reply: reply)
  }

  func showInstallingUpdate(
    withApplicationTerminated applicationTerminated: Bool,
    retryTerminatingApplication: @escaping () -> Void
  ) {
    owner?.handleInstallingUpdate(
      applicationTerminated: applicationTerminated,
      retryTerminatingApplication: retryTerminatingApplication
    )
  }

  func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
    owner?.handleInstalledAndRelaunched(acknowledgement: acknowledgement)
  }

  func dismissUpdateInstallation() {
    owner?.handleDismissInstallation()
  }

  func showUpdateInFocus() {
    owner?.handleShowInFocus()
  }

  // MARK: - SPUUpdaterDelegate

  func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
    owner?.handleDelegateFoundUpdate(version: item.displayVersionString)
  }

  func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: any Error) {
    owner?.handleDelegateNoUpdateFound()
  }

  func updater(_ updater: SPUUpdater, didAbortWithError error: any Error) {
    owner?.handleDelegateAbort(error: error)
  }

  func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: (any Error)?) {
    owner?.handleDelegateFinishedCycle()
  }
}

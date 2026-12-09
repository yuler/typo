import AppKit
import Observation
import TypoKit

/// Sign-in driven entirely by `typo auth … --json`.
@MainActor
@Observable
final class Account {
  enum SignIn: Equatable {
    case idle
    case starting
    case waiting(userCode: String, url: URL)
    case failed(String)
  }

  private(set) var identity: Identity?
  private(set) var signIn: SignIn = .idle
  private(set) var isSignedIn = false

  @ObservationIgnored var onChange: (() -> Void)?
  @ObservationIgnored private let cli: CliEngine
  @ObservationIgnored private var loginTask: Task<Void, Never>?

  init(cli: CliEngine) {
    self.cli = cli
  }

  func startSignIn() {
    loginTask?.cancel()
    signIn = .starting
    loginTask = Task { [weak self] in
      await self?.runSignIn()
    }
  }

  func cancelSignIn() {
    loginTask?.cancel()
    loginTask = nil
    signIn = .idle
  }

  private func runSignIn() async {
    do {
      for try await event in cli.authLogin() {
        guard !Task.isCancelled else { return }
        switch event {
        case let .code(userCode, url, _):
          signIn = .waiting(userCode: userCode, url: url)
        case let .authenticated(email, name, _):
          identity = Identity(name: name.isEmpty ? nil : name, email: email)
          isSignedIn = true
          signIn = .idle
          loginTask = nil
          Log.info("Signed in")
          onChange?()
          return
        case let .error(message):
          signIn = .failed(message)
          return
        case .cancelled:
          signIn = .idle
          return
        }
      }
    }
    catch is CancellationError {
      return
    }
    catch {
      Log.error("Sign in failed: \(error)")
      signIn = .failed(ErrorText.describe(error))
    }
  }

  func refresh() async {
    do {
      let status = try await cli.authStatus(verify: true)
      apply(status)
    }
    catch let error as CliError where error.isUnauthorized {
      handleUnauthorized()
    }
    catch {
      Log.error("Session refresh failed: \(error)")
    }
  }

  func signOut() async {
    do {
      try await cli.authLogout()
    }
    catch {
      Log.error("Sign out failed: \(error)")
    }
    clear()
    Log.info("Signed out")
  }

  func handleUnauthorized() {
    guard isSignedIn else { return }
    Log.info("Token rejected; signing out locally")
    clear()
  }

  func apply(_ status: AuthStatus) {
    let was = isSignedIn
    isSignedIn = status.loggedIn
    identity = status.identity
    if was != isSignedIn { onChange?() }
  }

  private func clear() {
    isSignedIn = false
    identity = nil
    onChange?()
  }
}

extension CliError {
  var isUnauthorized: Bool {
    if case let .nonZeroExit(code, _, _) = self { return code == "unauthorized" }
    return false
  }
}

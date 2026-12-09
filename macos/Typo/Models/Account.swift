import AppKit
import Observation
import TypoKit

/// The Typo Cloud sign-in: device-code login, the token in Keychain, and the signed-in identity.
@MainActor
@Observable
final class Account {
  enum SignIn: Equatable {
    case idle
    case starting
    /// The browser is open on `url`; the user confirms `userCode` there.
    case waiting(userCode: String, url: URL)
    case failed(String)
  }

  private(set) var token: String?
  private(set) var identity: Identity?
  private(set) var signIn: SignIn = .idle

  /// Called after sign-in and sign-out so prompts and history can switch source.
  @ObservationIgnored var onChange: (() -> Void)?

  @ObservationIgnored private let api: TypoAPI
  @ObservationIgnored private var pollTask: Task<Void, Never>?
  @ObservationIgnored private let identityFile = JSONFile<Identity>(AppEnvironment.supportDirectory.appendingPathComponent("identity.json"))

  private static let tokenKey = "access_token"

  var isSignedIn: Bool { token != nil }

  init(api: TypoAPI) {
    self.api = api
    token = Keychain.read(Self.tokenKey)
    identity = token == nil ? nil : identityFile.load()
  }

  // MARK: Sign in

  func startSignIn() {
    pollTask?.cancel()
    signIn = .starting
    pollTask = Task { [weak self] in
      await self?.runSignIn()
    }
  }

  func cancelSignIn() {
    pollTask?.cancel()
    pollTask = nil
    signIn = .idle
  }

  private func runSignIn() async {
    do {
      let authorization = try await api.startDeviceAuthorization()
      signIn = .waiting(userCode: authorization.userCode, url: authorization.verificationURI)
      NSWorkspace.shared.open(authorization.verificationURI)

      var interval = max(authorization.interval, 1)
      let deadline = Date().addingTimeInterval(TimeInterval(authorization.expiresIn))
      while Date() < deadline {
        try await Task.sleep(for: .seconds(interval))
        switch try await api.pollDeviceToken(deviceCode: authorization.deviceCode) {
        case .pending:
          continue
        case .slowDown:
          interval += 5
        case .expired:
          signIn = .failed(String(localized: "The code expired. Try again."))
          return
        case .denied:
          signIn = .failed(String(localized: "Sign-in was denied."))
          return
        case let .approved(token, identity):
          complete(token: token, identity: identity)
          return
        }
      }
      signIn = .failed(String(localized: "The code expired. Try again."))
    }
    catch is CancellationError {
      return
    }
    catch {
      Log.error("Sign in failed: \(error)")
      signIn = .failed(ErrorText.describe(error))
    }
  }

  private func complete(token: String, identity: Identity) {
    Keychain.write(token, for: Self.tokenKey)
    try? identityFile.save(identity)
    self.token = token
    self.identity = identity
    signIn = .idle
    pollTask = nil
    Log.info("Signed in")
    onChange?()
  }

  // MARK: Session

  /// Refreshes the name and email, and signs out locally when the server revoked the token.
  func refresh() async {
    guard let token else { return }
    do {
      let identity = try await api.session(token: token)
      self.identity = identity
      try? identityFile.save(identity)
    }
    catch APIError.unauthorized {
      handleUnauthorized()
    }
    catch {
      Log.error("Session refresh failed: \(error)")
    }
  }

  func signOut() async {
    if let token { try? await api.signOut(token: token) }
    clear()
    Log.info("Signed out")
  }

  /// The server rejected the token (revoked from the web, or expired).
  func handleUnauthorized() {
    guard token != nil else { return }
    Log.info("Token rejected; signing out locally")
    clear()
  }

  private func clear() {
    Keychain.delete(Self.tokenKey)
    try? FileManager.default.removeItem(at: identityFile.url)
    token = nil
    identity = nil
    onChange?()
  }
}

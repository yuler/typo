import Foundation
import SystemConfiguration
import TypoKit

/// Build- and machine-level facts the rest of the app reads.
enum AppEnvironment {
  static var version: String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
  }

  static var build: String {
    Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
  }

  /// Typo Cloud. Debug builds can point at a local `mise run core:dev` with `TYPO_API_BASE_URL`.
  static var apiBaseURL: URL {
    #if DEBUG
    if let value = ProcessInfo.processInfo.environment["TYPO_API_BASE_URL"], let url = URL(string: value) {
      return url
    }
    #endif
    return TypoAPI.defaultBaseURL
  }

  /// Deliberately not `Typo Desktop/…`: the server's minimum-version gate applies to the Tauri app only.
  /// The computer name comes from SystemConfiguration because `Host.current()` can block on DNS.
  static let userAgent: String = {
    let host = (SCDynamicStoreCopyComputerName(nil, nil) as String?) ?? "Mac"
    return "Typo macOS/\(version) (macOS; \(host))"
  }()

  static var supportDirectory: URL {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    return base.appendingPathComponent("Typo", isDirectory: true)
  }

  static var logsDirectory: URL {
    let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
    return library.appendingPathComponent("Logs/Typo", isDirectory: true)
  }

  static let webURL = URL(string: "https://typo.yuler.cc")!
  static let repositoryURL = URL(string: "https://github.com/yuler/typo")!
}

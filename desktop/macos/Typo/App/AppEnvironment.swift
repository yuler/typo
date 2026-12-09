import Foundation

/// Build- and machine-level facts the rest of the app reads.
enum AppEnvironment {
  static var version: String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
  }

  static var build: String {
    Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
  }

  static var isDevBuild: Bool {
    version == "0.0.0"
  }

  static var sparklePublicEDKey: String {
    (Bundle.main.infoDictionary?["SUPublicEDKey"] as? String ?? "")
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  static var logsDirectory: URL {
    let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
    return library.appendingPathComponent("Logs/Typo", isDirectory: true)
  }

  static let webURL = URL(string: "https://typo.yuler.cc")!
  static let cloudURL = URL(string: "https://app.typo.yuler.cc")!
  static let repositoryURL = URL(string: "https://github.com/yuler/typo")!
  static let cliReleasesURL = URL(string: "https://github.com/yuler/typo/releases")!
}

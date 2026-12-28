import Foundation

/// Thin spawn + JSON/NDJSON client for the `typo` CLI engine.
public final class CliEngine: @unchecked Sendable {
  public let runner: any ProcessRunning
  private let lock = NSLock()
  private var storedExecutableURL: URL?
  private var storedIsUsingBundledCLI = false

  public init(
    runner: any ProcessRunning = FoundationProcessRunner(),
    executableURL: URL? = nil
  ) {
    self.runner = runner
    self.storedExecutableURL = executableURL
  }

  public var executableURL: URL? {
    get { lock.withLock { storedExecutableURL } }
    set { lock.withLock { storedExecutableURL = newValue } }
  }

  /// True when the active executable was resolved from `Typo.app/Contents/Helpers/typo`.
  public var isUsingBundledCLI: Bool {
    lock.withLock { storedIsUsingBundledCLI }
  }

  /// Bundled CLI path. Lives under `Contents/Helpers` so it cannot collide with
  /// `Contents/MacOS/Typo` on case-insensitive APFS volumes.
  public static func bundledCLIURL(bundleURL: URL) -> URL {
    bundleURL.appendingPathComponent("Contents/Helpers/typo")
  }

  public static func defaultBundledURL() -> URL? {
    let url = bundledCLIURL(bundleURL: Bundle.main.bundleURL)
    guard FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
    return url
  }

  /// Probe custom path, bundled CLI, then PATH and common install locations;
  /// succeeds when `config path --json` contains `"dir"`.
  public func resolve(
    customPath: String? = nil,
    bundledURL: URL? = CliEngine.defaultBundledURL(),
    forceRecheck: Bool = false
  ) async throws -> URL {
    if forceRecheck {
      lock.withLock {
        storedExecutableURL = nil
        storedIsUsingBundledCLI = false
      }
    }
    if let customPath, !customPath.isEmpty {
      let url = URL(fileURLWithPath: customPath)
      if try await probe(url) {
        lock.withLock {
          storedExecutableURL = url
          storedIsUsingBundledCLI = false
        }
        return url
      }
    }
    if let current = executableURL, try await probe(current) {
      return current
    }
    if let bundledURL, try await probe(bundledURL) {
      lock.withLock {
        storedExecutableURL = bundledURL
        storedIsUsingBundledCLI = true
      }
      return bundledURL
    }
    for candidate in Self.candidateURLs() {
      if try await probe(candidate) {
        lock.withLock {
          storedExecutableURL = candidate
          storedIsUsingBundledCLI = false
        }
        return candidate
      }
    }
    throw CliError.missingCLI("typo CLI not found. Click Install CLI or download from GitHub Releases.")
  }

  /// Parse the version printed by `typo --version` (e.g. `typo 2.0.0`).
  public func cliVersion() async -> SemanticVersion? {
    guard let exe = executableURL else { return nil }
    guard let result = try? await runner.run(executable: exe, arguments: ["--version"], stdin: nil),
          result.exitCode == 0 else { return nil }
    let text = String(decoding: result.stdout, as: UTF8.self)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    for token in text.split(whereSeparator: { $0.isWhitespace }) {
      if let version = SemanticVersion(String(token)) {
        return version
      }
    }
    return nil
  }

  public func run<T: Decodable>(_ args: [String], as type: T.Type) async throws -> T {
    let data = try await runRaw(args)
    return try CLIJSON.decoder.decode(T.self, from: data)
  }

  public func runRaw(_ args: [String]) async throws -> Data {
    let exe = try await requireExecutable()
    let result = try await runner.run(executable: exe, arguments: args + ["--json"], stdin: nil)
    if result.exitCode != 0 {
      throw decodeFailure(stdout: result.stdout, stderr: result.stderr, exitCode: result.exitCode)
    }
    return try CLIJSON.lastObject(in: result.stdout)
  }

  public func events(_ args: [String]) -> AsyncThrowingStream<Data, Error> {
    AsyncThrowingStream { continuation in
      Task {
        do {
          let exe = try await requireExecutable()
          var exitCode: Int32 = 0
          var sawTerminal = false
          for try await event in runner.stream(executable: exe, arguments: args + ["--json"], stdin: nil) {
            switch event {
            case let .stdoutLine(line):
              guard let data = line.data(using: .utf8) else { continue }
              if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                 let name = obj["event"] as? String,
                 name == "done" || name == "error" || name == "cancelled" || name == "authenticated" {
                sawTerminal = true
              }
              continuation.yield(data)
            case .stderrLine:
              continue
            case let .exited(code):
              exitCode = code
            }
          }
          if exitCode != 0 && !sawTerminal {
            continuation.finish(throwing: CliError.nonZeroExit(code: "error", message: "CLI exited \(exitCode)", exitCode: exitCode))
            return
          }
          continuation.finish()
        }
        catch {
          continuation.finish(throwing: error)
        }
      }
    }
  }

  public func refineSelection(prompt: String?, autoselect: Bool, copy: Bool) -> AsyncThrowingStream<RefineEvent, Error> {
    var args = ["refine", "--selection", "--paste", "--no-notify"]
    if autoselect { args.append("--autoselect") }
    if copy { args.append("--copy") }
    if let prompt, !prompt.isEmpty {
      args.append(contentsOf: ["--prompt", prompt])
    }
    return refineEvents(args)
  }

  public func refineText(input: String, prompt: String?) -> AsyncThrowingStream<RefineEvent, Error> {
    var args = ["refine", "--input", input, "--no-notify"]
    if let prompt, !prompt.isEmpty {
      args.append(contentsOf: ["--prompt", prompt])
    }
    return refineEvents(args)
  }

  public func paste(_ text: String, copy: Bool = false) async throws -> PasteResult {
    var args = ["paste", "--input", text]
    if copy { args.append("--copy") }
    return try await run(args, as: PasteResult.self)
  }

  public func authLogin() -> AsyncThrowingStream<AuthEvent, Error> {
    AsyncThrowingStream { continuation in
      Task {
        do {
          for try await data in events(["auth", "login"]) {
            let event = try CLIJSON.decoder.decode(AuthEvent.self, from: data)
            continuation.yield(event)
            if case .authenticated = event { break }
            if case .error = event { break }
            if case .cancelled = event { break }
          }
          continuation.finish()
        }
        catch {
          continuation.finish(throwing: error)
        }
      }
    }
  }

  public func authStatus(verify: Bool = false) async throws -> AuthStatus {
    var args = ["auth", "status"]
    if verify { args.append("--verify") }
    return try await run(args, as: AuthStatus.self)
  }

  public func authLogout() async throws {
    _ = try await runRaw(["auth", "logout"])
  }

  public func configList() async throws -> ConfigSnapshot {
    try await run(["config", "list"], as: ConfigSnapshot.self)
  }

  public func configSet(key: String, value: String) async throws {
    _ = try await runRaw(["config", "set", key, value])
  }

  public func ollamaStatus() async throws -> OllamaStatus {
    try await run(["ollama", "status"], as: OllamaStatus.self)
  }

  public func ollamaModels() async throws -> [OllamaModel] {
    try await run(["ollama", "models"], as: [OllamaModel].self)
  }

  public func promptsAdd(key: String, value: String, aliases: [String]) async throws {
    var args = ["prompts", "add", "--key", key, "--value", value]
    for alias in aliases {
      args.append(contentsOf: ["--alias", alias])
    }
    _ = try await runRaw(args)
  }

  public func promptsUpdate(target: String, key: String?, value: String?, aliases: [String]?) async throws {
    var args = ["prompts", "update", target]
    if let key { args.append(contentsOf: ["--key", key]) }
    if let value { args.append(contentsOf: ["--value", value]) }
    if let aliases {
      if aliases.isEmpty {
        args.append(contentsOf: ["--alias", ""])
      }
      else {
        for alias in aliases {
          args.append(contentsOf: ["--alias", alias])
        }
      }
    }
    _ = try await runRaw(args)
  }

  public func promptsDelete(target: String) async throws {
    _ = try await runRaw(["prompts", "delete", target])
  }

  public func promptsSync() async throws {
    _ = try await runRaw(["prompts", "sync"])
  }

  public func promptsDefault(_ value: String?) async throws {
    if let value {
      _ = try await runRaw(["prompts", "default", value])
    }
    else {
      _ = try await runRaw(["prompts", "default"])
    }
  }

  public func historyList(page: Int) async throws -> HistoryPage {
    try await run(["history", "list", "--page", String(page)], as: HistoryPage.self)
  }

  public func historyDelete(id: String) async throws {
    _ = try await runRaw(["history", "delete", id])
  }

  public func flashcardsDaily(language: String? = nil, limit: Int? = nil) async throws -> FlashcardDeck {
    var args = ["flashcards", "daily"]
    if let language, !language.isEmpty {
      args.append(contentsOf: ["--language", language])
    }
    if let limit {
      args.append(contentsOf: ["--limit", String(limit)])
    }
    return try await run(args, as: FlashcardDeck.self)
  }

  public func flashcardsReview(id: String, decision: FlashcardDecision) async throws -> Flashcard {
    try await run(["flashcards", "review", id, decision.rawValue], as: Flashcard.self)
  }

  public func updateCheck(from: String? = nil, to: String? = nil) async throws -> UpdateCheckResult {
    var args = ["update", "--check"]
    if let from, !from.isEmpty {
      args.append(contentsOf: ["--from", from])
    }
    if let to, !to.isEmpty {
      args.append(contentsOf: ["--to", to])
    }
    return try await run(args, as: UpdateCheckResult.self)
  }

  public func updateCLI(to version: String? = nil) -> AsyncThrowingStream<UpdateEvent, Error> {
    var args = ["update"]
    if let version, !version.isEmpty {
      args.append(contentsOf: ["--to", version])
    }
    let commandArgs = args
    return AsyncThrowingStream { continuation in
      Task {
        do {
          for try await data in events(commandArgs) {
            let event = try CLIJSON.decoder.decode(UpdateEvent.self, from: data)
            continuation.yield(event)
            switch event {
            case .done, .error, .cancelled:
              continuation.finish()
              return
            default:
              continue
            }
          }
          continuation.finish()
        }
        catch {
          continuation.finish(throwing: error)
        }
      }
    }
  }

  // MARK: - Private

  private func refineEvents(_ args: [String]) -> AsyncThrowingStream<RefineEvent, Error> {
    AsyncThrowingStream { continuation in
      Task {
        do {
          for try await data in events(args) {
            let event = try CLIJSON.decoder.decode(RefineEvent.self, from: data)
            continuation.yield(event)
            switch event {
            case .done, .error, .cancelled:
              continuation.finish()
              return
            default:
              continue
            }
          }
          continuation.finish()
        }
        catch {
          continuation.finish(throwing: error)
        }
      }
    }
  }

  private func requireExecutable() async throws -> URL {
    if let url = executableURL { return url }
    return try await resolve()
  }

  private func probe(_ url: URL) async throws -> Bool {
    guard FileManager.default.isExecutableFile(atPath: url.path) else { return false }
    let result = try await runner.run(executable: url, arguments: ["config", "path", "--json"], stdin: nil)
    guard result.exitCode == 0 else { return false }
    let text = String(decoding: result.stdout, as: UTF8.self)
    return text.contains("\"dir\"")
  }

  private func decodeFailure(stdout: Data, stderr: Data, exitCode: Int32) -> CliError {
    if let data = try? CLIJSON.lastObject(in: stdout),
       let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
      let code = obj["code"] as? String ?? "error"
      let message = obj["message"] as? String ?? String(decoding: stderr, as: UTF8.self)
      return .nonZeroExit(code: code, message: message.isEmpty ? "CLI failed" : message, exitCode: exitCode)
    }
    let message = String(decoding: stderr, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    return .nonZeroExit(code: "error", message: message.isEmpty ? "CLI exited \(exitCode)" : message, exitCode: exitCode)
  }

  public static func candidateURLs() -> [URL] {
    var urls: [URL] = []
    let home = FileManager.default.homeDirectoryForCurrentUser
    // Prefer user-local install (~/.local/bin/typo) so in-app updates are never shadowed by system installs.
    urls.append(home.appendingPathComponent(".local/bin/typo"))
    if let path = ProcessInfo.processInfo.environment["PATH"] {
      for dir in path.split(separator: ":") {
        let candidate = URL(fileURLWithPath: String(dir)).appendingPathComponent("typo")
        if !urls.contains(candidate) {
          urls.append(candidate)
        }
      }
    }
    let cargo = home.appendingPathComponent(".cargo/bin/typo")
    if !urls.contains(cargo) {
      urls.append(cargo)
    }
    return urls
  }
}

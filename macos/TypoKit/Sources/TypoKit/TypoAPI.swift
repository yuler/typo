import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum APIError: Error, Equatable, Sendable {
  /// The token is missing, expired or revoked.
  case unauthorized
  /// Anonymous use is limited per IP; the message comes from the server.
  case rateLimited(String)
  /// The server refuses this client version (HTTP 426).
  case upgradeRequired(minimum: String?)
  case server(status: Int, message: String?)
  case transport(String)
  case decoding(String)
}

public struct DeviceAuthorization: Decodable, Equatable, Sendable {
  public var deviceCode: String
  public var userCode: String
  public var verificationURI: URL
  public var expiresIn: Int
  public var interval: Int

  enum CodingKeys: String, CodingKey {
    case deviceCode = "device_code"
    case userCode = "user_code"
    case verificationURI = "verification_uri"
    case expiresIn = "expires_in"
    case interval
  }
}

public struct Identity: Codable, Equatable, Sendable {
  public var name: String?
  public var email: String

  public init(name: String? = nil, email: String) {
    self.name = name
    self.email = email
  }
}

public enum DeviceTokenResult: Equatable, Sendable {
  case pending
  case slowDown
  case expired
  case denied
  case approved(token: String, identity: Identity)
}

public struct Stats: Decodable, Equatable, Sendable {
  public var completions: Int
  public var slashPrompts: Int

  enum CodingKeys: String, CodingKey {
    case completions
    case slashPrompts = "slash_prompts"
  }
}

/// Typo Cloud client for `core/` `api/v1`. Stateless: callers pass the token.
public final class TypoAPI: Sendable {
  public let baseURL: URL
  public let userAgent: String
  private let session: URLSession

  public static let defaultBaseURL = URL(string: "https://app.typo.yuler.cc")!

  public init(baseURL: URL = TypoAPI.defaultBaseURL, userAgent: String, session: URLSession = .shared) {
    self.baseURL = baseURL
    self.userAgent = userAgent
    self.session = session
  }

  // MARK: Device authorization

  public func startDeviceAuthorization() async throws -> DeviceAuthorization {
    try await request("POST", "api/v1/device/authorization")
  }

  public func pollDeviceToken(deviceCode: String) async throws -> DeviceTokenResult {
    struct Approved: Decodable {
      var access_token: String
      var identity: Identity
    }
    let (data, status) = try await send("POST", "api/v1/device/token", token: nil, body: ["device_code": deviceCode])
    if (200..<300).contains(status) {
      let approved: Approved = try decode(data)
      return .approved(token: approved.access_token, identity: approved.identity)
    }
    switch Self.errorMessage(in: data) {
    case "authorization_pending": return .pending
    case "slow_down": return .slowDown
    case "expired_token": return .expired
    case "invalid_grant", "access_denied": return .denied
    default: throw Self.error(status: status, data: data)
    }
  }

  public func session(token: String) async throws -> Identity {
    try await request("GET", "api/v1/session", token: token)
  }

  public func signOut(token: String) async throws {
    try await requestVoid("DELETE", "api/v1/session", token: token)
  }

  // MARK: Completions

  /// Refines `text` with `prompt`. Works without a token, subject to the anonymous rate limit.
  public func complete(text: String, prompt: String, promptKey: String?, token: String?) async throws -> String {
    struct Result: Decodable { var result: String? }
    var body: [String: Any] = ["text": text, "prompt": prompt]
    if let promptKey { body["prompt_key"] = promptKey }
    let result: Result = try await request("POST", "api/v1/completions", token: token, body: body)
    return result.result ?? ""
  }

  /// One page of history, newest first. An empty page means there is nothing older.
  public func completions(page: Int, token: String) async throws -> [HistoryEntry] {
    try await request("GET", "api/v1/completions?page=\(page)", token: token)
  }

  public func deleteCompletion(id: String, token: String) async throws {
    try await requestVoid("DELETE", "api/v1/completions/\(id)", token: token)
  }

  public func stats(token: String) async throws -> Stats {
    try await request("GET", "api/v1/stats", token: token)
  }

  // MARK: Prompts

  /// The account's default prompt, or nil when none is saved.
  public func defaultPrompt(token: String) async throws -> String? {
    struct Value: Decodable { var value: String? }
    do {
      let value: Value = try await request("GET", "api/v1/default_prompt", token: token)
      return value.value
    }
    catch APIError.server(status: 404, _) {
      return nil
    }
  }

  public func updateDefaultPrompt(_ value: String, token: String) async throws {
    try await requestVoid("PATCH", "api/v1/default_prompt", token: token, body: ["default_prompt": ["value": value]])
  }

  public func slashPrompts(token: String) async throws -> [SlashPrompt] {
    try await request("GET", "api/v1/slash_prompts", token: token)
  }

  public func createSlashPrompt(_ prompt: SlashPrompt, token: String) async throws -> SlashPrompt {
    try await request("POST", "api/v1/slash_prompts", token: token, body: Self.payload(prompt))
  }

  public func updateSlashPrompt(_ prompt: SlashPrompt, token: String) async throws -> SlashPrompt {
    try await request("PATCH", "api/v1/slash_prompts/\(prompt.id)", token: token, body: Self.payload(prompt))
  }

  public func deleteSlashPrompt(id: String, token: String) async throws {
    try await requestVoid("DELETE", "api/v1/slash_prompts/\(id)", token: token)
  }

  private static func payload(_ prompt: SlashPrompt) -> [String: Any] {
    ["slash_prompt": ["key": prompt.key, "value": prompt.value, "aliases": prompt.aliases]]
  }

  // MARK: Transport

  private func request<T: Decodable>(_ method: String, _ path: String, token: String? = nil, body: [String: Any]? = nil) async throws -> T {
    let (data, status) = try await send(method, path, token: token, body: body)
    guard (200..<300).contains(status) else { throw Self.error(status: status, data: data) }
    return try decode(data)
  }

  private func requestVoid(_ method: String, _ path: String, token: String?, body: [String: Any]? = nil) async throws {
    let (data, status) = try await send(method, path, token: token, body: body)
    guard (200..<300).contains(status) else { throw Self.error(status: status, data: data) }
  }

  private func send(_ method: String, _ path: String, token: String?, body: [String: Any]?) async throws -> (Data, Int) {
    guard let url = URL(string: path, relativeTo: baseURL) else { throw APIError.transport("Invalid URL: \(path)") }
    var request = URLRequest(url: url)
    request.httpMethod = method
    request.timeoutInterval = 60
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
    if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
    if let body {
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
      request.httpBody = try JSONSerialization.data(withJSONObject: body)
    }
    do {
      let (data, response) = try await session.data(for: request)
      return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
    catch {
      throw APIError.transport(error.localizedDescription)
    }
  }

  private func decode<T: Decodable>(_ data: Data) throws -> T {
    do {
      return try Self.decoder.decode(T.self, from: data)
    }
    catch {
      throw APIError.decoding(String(describing: error))
    }
  }

  static func error(status: Int, data: Data) -> APIError {
    let message = errorMessage(in: data)
    switch status {
    case 401: return .unauthorized
    case 426:
      let minimum = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["minimum_version"] as? String
      return .upgradeRequired(minimum: minimum)
    case 429: return .rateLimited(message ?? "Rate limit exceeded.")
    default: return .server(status: status, message: message)
    }
  }

  /// Reads `{ "error": "..." }` or `{ "errors": ["...", ...] }`.
  static func errorMessage(in data: Data) -> String? {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
    if let error = object["error"] as? String { return error }
    if let errors = object["errors"] as? [String], !errors.isEmpty { return errors.joined(separator: "\n") }
    return nil
  }

  /// Rails renders times as ISO 8601, usually with milliseconds.
  public static var decoder: JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let string = try decoder.singleValueContainer().decode(String.self)
      if let date = try? Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
      if let date = try? Date(string, strategy: Date.ISO8601FormatStyle()) { return date }
      throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid date: \(string)"))
    }
    return decoder
  }
}

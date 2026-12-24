import Foundation

public struct Identity: Codable, Equatable, Sendable {
  public var name: String?
  public var email: String

  public init(name: String? = nil, email: String) {
    self.name = name
    self.email = email
  }
}

public enum CliError: Error, Equatable, Sendable {
  case missingCLI(String)
  case nonZeroExit(code: String, message: String, exitCode: Int32)
  case decoding(String)
  case cancelled
}

extension CliError: LocalizedError {
  public var errorDescription: String? {
    switch self {
    case let .missingCLI(message): message
    case let .nonZeroExit(_, message, _): message
    case let .decoding(message): message
    case .cancelled: "Cancelled"
    }
  }
}

public struct AuthStatus: Decodable, Equatable, Sendable {
  public var loggedIn: Bool
  public var email: String?
  public var name: String?
  public var avatarURL: String?
  public var verified: Bool?

  enum CodingKeys: String, CodingKey {
    case loggedIn = "logged_in"
    case email, name
    case avatarURL = "avatar_url"
    case verified
  }

  public var identity: Identity? {
    guard loggedIn, let email else { return nil }
    return Identity(name: name, email: email)
  }
}

public struct HistoryPage: Decodable, Equatable, Sendable {
  public var completions: [HistoryEntry]
  public var totalCount: Int?
  public var nextPage: Int?

  enum CodingKeys: String, CodingKey {
    case completions
    case totalCount = "total_count"
    case nextPage = "next_page"
  }
}

public struct OllamaStatus: Decodable, Equatable, Sendable {
  public var available: Bool
  public var host: String

  public init(available: Bool, host: String) {
    self.available = available
    self.host = host
  }
}

public struct OllamaModel: Decodable, Equatable, Sendable, Identifiable {
  public struct Details: Decodable, Equatable, Sendable {
    public var parameterSize: String?

    enum CodingKeys: String, CodingKey {
      case parameterSize = "parameter_size"
    }

    public init(parameterSize: String? = nil) {
      self.parameterSize = parameterSize
    }
  }

  public var name: String
  public var details: Details?

  public var id: String { name }

  public var displayName: String {
    if let size = details?.parameterSize, !size.isEmpty {
      return "\(name) (\(size))"
    }
    return name
  }

  public init(name: String, details: Details? = nil) {
    self.name = name
    self.details = details
  }
}

public struct ConfigSnapshot: Decodable, Equatable, Sendable {
  public var autoselect: Bool
  public var copyResult: Bool
  public var defaultPrompt: String
  public var slashPrompts: [SlashPrompt]
  public var locale: String
  public var aiProvider: String
  public var deepseekApiKey: String
  public var deepseekModel: String
  public var bailianApiKey: String
  public var bailianModel: String
  public var ollamaModel: String
  public var customBaseUrl: String
  public var customApiKey: String
  public var customModel: String
  public var syncHistory: Bool

  enum CodingKeys: String, CodingKey {
    case autoselect
    case copyResult = "copy_result"
    case defaultPrompt = "default_prompt"
    case slashPrompts = "slash_prompts"
    case locale
    case aiProvider = "ai_provider"
    case deepseekApiKey = "deepseek_api_key"
    case deepseekModel = "deepseek_model"
    case bailianApiKey = "bailian_api_key"
    case bailianModel = "bailian_model"
    case ollamaModel = "ollama_model"
    case customBaseUrl = "custom_base_url"
    case customApiKey = "custom_api_key"
    case customModel = "custom_model"
    case syncHistory = "sync_history"
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    autoselect = try c.decodeIfPresent(Bool.self, forKey: .autoselect) ?? false
    copyResult = try c.decodeIfPresent(Bool.self, forKey: .copyResult) ?? false
    defaultPrompt = try c.decodeIfPresent(String.self, forKey: .defaultPrompt) ?? ""
    slashPrompts = try c.decodeIfPresent([SlashPrompt].self, forKey: .slashPrompts) ?? []
    locale = try c.decodeIfPresent(String.self, forKey: .locale) ?? "auto"
    deepseekApiKey = try c.decodeIfPresent(String.self, forKey: .deepseekApiKey) ?? ""
    deepseekModel = try c.decodeIfPresent(String.self, forKey: .deepseekModel) ?? ""
    bailianApiKey = try c.decodeIfPresent(String.self, forKey: .bailianApiKey) ?? ""
    bailianModel = try c.decodeIfPresent(String.self, forKey: .bailianModel) ?? ""
    ollamaModel = try c.decodeIfPresent(String.self, forKey: .ollamaModel) ?? ""
    customBaseUrl = try c.decodeIfPresent(String.self, forKey: .customBaseUrl) ?? ""
    customApiKey = try c.decodeIfPresent(String.self, forKey: .customApiKey) ?? ""
    customModel = try c.decodeIfPresent(String.self, forKey: .customModel) ?? ""
    syncHistory = try c.decodeIfPresent(Bool.self, forKey: .syncHistory) ?? true
    if let provider = try c.decodeIfPresent(String.self, forKey: .aiProvider) {
      aiProvider = provider
    }
    else if let object = try c.decodeIfPresent(AIProviderObject.self, forKey: .aiProvider) {
      aiProvider = object.raw
    }
    else {
      aiProvider = "typo"
    }
  }

  private struct AIProviderObject: Decodable {
    var raw: String
    init(from decoder: Decoder) throws {
      if let s = try? decoder.singleValueContainer().decode(String.self) {
        raw = s
      }
      else {
        raw = "typo"
      }
    }
  }
}

public struct PasteResult: Decodable, Equatable, Sendable {
  public var event: String
  public var delivery: String
}

public enum RefineEvent: Equatable, Sendable {
  case capturing
  case processing(input: String, command: String?, provider: String)
  case done(result: String, command: String?, provider: String, delivery: String)
  case error(code: String, message: String)
  case cancelled
}

extension RefineEvent: Decodable {
  private enum CodingKeys: String, CodingKey {
    case event, input, command, provider, result, delivery, code, message
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let event = try c.decode(String.self, forKey: .event)
    switch event {
    case "capturing":
      self = .capturing
    case "processing":
      self = .processing(
        input: try c.decodeIfPresent(String.self, forKey: .input) ?? "",
        command: try c.decodeIfPresent(String.self, forKey: .command),
        provider: try c.decodeIfPresent(String.self, forKey: .provider) ?? "typo"
      )
    case "done":
      self = .done(
        result: try c.decodeIfPresent(String.self, forKey: .result) ?? "",
        command: try c.decodeIfPresent(String.self, forKey: .command),
        provider: try c.decodeIfPresent(String.self, forKey: .provider) ?? "typo",
        delivery: try c.decodeIfPresent(String.self, forKey: .delivery) ?? "stdout"
      )
    case "error":
      self = .error(
        code: try c.decodeIfPresent(String.self, forKey: .code) ?? "error",
        message: try c.decodeIfPresent(String.self, forKey: .message) ?? "Refine failed"
      )
    case "cancelled":
      self = .cancelled
    default:
      throw DecodingError.dataCorruptedError(forKey: .event, in: c, debugDescription: "Unknown refine event: \(event)")
    }
  }
}

public enum AuthEvent: Equatable, Sendable {
  case code(userCode: String, verificationURI: URL, expiresIn: Int?)
  case authenticated(email: String, name: String, avatarURL: String?)
  case error(message: String)
  case cancelled
}

extension AuthEvent: Decodable {
  private enum CodingKeys: String, CodingKey {
    case event
    case userCode = "user_code"
    case verificationURI = "verification_uri"
    case expiresIn = "expires_in"
    case email, name
    case avatarURL = "avatar_url"
    case message
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let event = try c.decode(String.self, forKey: .event)
    switch event {
    case "code":
      let uri = try c.decode(URL.self, forKey: .verificationURI)
      self = .code(
        userCode: try c.decode(String.self, forKey: .userCode),
        verificationURI: uri,
        expiresIn: try c.decodeIfPresent(Int.self, forKey: .expiresIn)
      )
    case "authenticated":
      self = .authenticated(
        email: try c.decode(String.self, forKey: .email),
        name: try c.decodeIfPresent(String.self, forKey: .name) ?? "",
        avatarURL: try c.decodeIfPresent(String.self, forKey: .avatarURL)
      )
    case "error":
      self = .error(message: try c.decodeIfPresent(String.self, forKey: .message) ?? "Sign-in failed")
    case "cancelled":
      self = .cancelled
    default:
      throw DecodingError.dataCorruptedError(forKey: .event, in: c, debugDescription: "Unknown auth event: \(event)")
    }
  }
}

public struct ReleaseNotesEntry: Decodable, Equatable, Sendable, Identifiable {
  public var version: String
  public var tag: String
  public var publishedAt: String?
  public var url: String
  public var changes: [String]

  public var id: String { tag }

  enum CodingKeys: String, CodingKey {
    case version, tag
    case publishedAt = "published_at"
    case url, changes
  }

  public init(version: String, tag: String, publishedAt: String? = nil, url: String, changes: [String]) {
    self.version = version
    self.tag = tag
    self.publishedAt = publishedAt
    self.url = url
    self.changes = changes
  }
}

public struct UpdateCheckResult: Decodable, Equatable, Sendable {
  public var currentVersion: String
  public var latestVersion: String?
  public var targetVersion: String?
  public var updateAvailable: Bool
  public var truncated: Bool
  public var compareURL: String?
  public var releases: [ReleaseNotesEntry]

  enum CodingKeys: String, CodingKey {
    case currentVersion = "current_version"
    case latestVersion = "latest_version"
    case targetVersion = "target_version"
    case updateAvailable = "update_available"
    case truncated
    case compareURL = "compare_url"
    case releases
  }

  public init(
    currentVersion: String,
    latestVersion: String? = nil,
    targetVersion: String? = nil,
    updateAvailable: Bool,
    truncated: Bool = false,
    compareURL: String? = nil,
    releases: [ReleaseNotesEntry] = []
  ) {
    self.currentVersion = currentVersion
    self.latestVersion = latestVersion
    self.targetVersion = targetVersion
    self.updateAvailable = updateAvailable
    self.truncated = truncated
    self.compareURL = compareURL
    self.releases = releases
  }
}

public enum UpdateEvent: Equatable, Sendable {
  case checking
  case downloading(version: String?, progress: Double?)
  case verifying
  case extracting
  case done(version: String?, path: String)
  case error(code: String, message: String)
  case cancelled
}

extension UpdateEvent: Decodable {
  private enum CodingKeys: String, CodingKey {
    case event, version, progress, path, code, message
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    let event = try c.decode(String.self, forKey: .event)
    switch event {
    case "checking":
      self = .checking
    case "downloading":
      self = .downloading(
        version: try c.decodeIfPresent(String.self, forKey: .version),
        progress: try c.decodeIfPresent(Double.self, forKey: .progress)
      )
    case "verifying":
      self = .verifying
    case "extracting":
      self = .extracting
    case "done":
      self = .done(
        version: try c.decodeIfPresent(String.self, forKey: .version),
        path: try c.decodeIfPresent(String.self, forKey: .path) ?? ""
      )
    case "error":
      self = .error(
        code: try c.decodeIfPresent(String.self, forKey: .code) ?? "error",
        message: try c.decodeIfPresent(String.self, forKey: .message) ?? "Update failed"
      )
    case "cancelled":
      self = .cancelled
    default:
      throw DecodingError.dataCorruptedError(forKey: .event, in: c, debugDescription: "Unknown update event: \(event)")
    }
  }
}

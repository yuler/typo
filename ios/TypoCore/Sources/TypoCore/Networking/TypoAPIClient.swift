import Foundation

public enum TypoAPIError: LocalizedError, Equatable, Sendable {
  case invalidURL
  case unauthorized
  case authorizationPending
  case slowDown
  case expiredToken
  case serverError(statusCode: Int, message: String)
  case decodingError(String)

  public var errorDescription: String? {
    switch self {
    case .invalidURL:
      return "无效的服务端地址"
    case .unauthorized:
      return "登录状态已失效，请重新登录"
    case .authorizationPending:
      return "等待浏览器确认登录…"
    case .slowDown:
      return "轮询过快，稍后重试"
    case .expiredToken:
      return "登录二维码或链接已过期，请重试"
    case .serverError(_, let message):
      return message
    case .decodingError(let message):
      return "数据解析失败：\(message)"
    }
  }
}

public struct TypoAPIClient: Sendable {
  public static let defaultBaseURL = URL(string: "https://typo.yuler.cc")!

  public let baseURL: URL
  private let session: URLSession

  public init(baseURL: URL = TypoAPIClient.defaultBaseURL, session: URLSession = .shared) {
    self.baseURL = baseURL
    self.session = session
  }

  public static func makeDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let container = try decoder.singleValueContainer()
      let raw = try container.decode(String.self)

      let fractional = ISO8601DateFormatter()
      fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      if let date = fractional.date(from: raw) {
        return date
      }

      let plain = ISO8601DateFormatter()
      plain.formatOptions = [.withInternetDateTime]
      if let date = plain.date(from: raw) {
        return date
      }

      throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO8601 date: \(raw)")
    }
    return decoder
  }

  // MARK: - Auth

  public func startDeviceAuthorization() async throws -> DeviceAuthorizationResponse {
    try await send(method: "POST", path: "/api/v1/device/authorization", token: nil, body: nil)
  }

  public func pollDeviceToken(deviceCode: String) async throws -> DeviceTokenResponse {
    let payload = try JSONSerialization.data(withJSONObject: ["device_code": deviceCode])
    return try await send(method: "POST", path: "/api/v1/device/token", token: nil, body: payload)
  }

  public func fetchSession(token: String) async throws -> SessionIdentity {
    try await send(method: "GET", path: "/api/v1/session", token: token, body: nil)
  }

  // MARK: - Review Cards

  public func fetchDailyDeck(token: String, limit: Int = 5) async throws -> DailyDeckResponse {
    try await send(
      method: "GET",
      path: "/api/v1/review_cards/daily",
      queryItems: [URLQueryItem(name: "limit", value: String(limit))],
      token: token,
      body: nil
    )
  }

  public func fetchCards(
    token: String,
    status: CardStatus? = nil,
    category: CardCategory? = nil,
    page: Int = 1
  ) async throws -> [ReviewCard] {
    var query = [URLQueryItem(name: "page", value: String(page))]
    if let status {
      query.append(URLQueryItem(name: "status", value: status.rawValue))
    }
    if let category {
      query.append(URLQueryItem(name: "category", value: category.rawValue))
    }
    return try await send(method: "GET", path: "/api/v1/review_cards", queryItems: query, token: token, body: nil)
  }

  public func reviewCard(token: String, id: String, decision: ReviewDecision) async throws -> ReviewCard {
    let payload = try JSONSerialization.data(withJSONObject: ["decision": decision.rawValue])
    return try await send(method: "POST", path: "/api/v1/review_cards/\(id)/review", token: token, body: payload)
  }

  public func createCard(
    token: String,
    category: CardCategory,
    front: String,
    back: String,
    explanation: String? = nil,
    widgetSnippet: String? = nil
  ) async throws -> ReviewCard {
    var dict: [String: Any] = [
      "category": category.rawValue,
      "front": front,
      "back": back,
    ]
    if let explanation, !explanation.isEmpty { dict["explanation"] = explanation }
    if let widgetSnippet, !widgetSnippet.isEmpty { dict["widget_snippet"] = widgetSnippet }

    let payload = try JSONSerialization.data(withJSONObject: dict)
    return try await send(method: "POST", path: "/api/v1/review_cards", token: token, body: payload)
  }

  public func distillPending(token: String, batchSize: Int = 40) async throws -> BatchDistillResponse {
    let payload = try JSONSerialization.data(withJSONObject: ["batch_size": batchSize])
    return try await send(method: "POST", path: "/api/v1/review_cards/distill", token: token, body: payload)
  }

  public func refineAndDistill(token: String, text: String, promptKey: String = "/default") async throws -> RefineDistillResponse {
    let payload = try JSONSerialization.data(withJSONObject: [
      "text": text,
      "prompt_key": promptKey,
    ])
    return try await send(method: "POST", path: "/api/v1/review_cards/distill", token: token, body: payload)
  }

  public func deleteCard(token: String, id: String) async throws {
    let request = try buildRequest(method: "DELETE", path: "/api/v1/review_cards/\(id)", queryItems: [], token: token, body: nil)
    let (data, response) = try await session.data(for: request)
    try validateResponse(data: data, response: response)
  }

  // MARK: - Internal HTTP

  private func send<T: Decodable>(
    method: String,
    path: String,
    queryItems: [URLQueryItem] = [],
    token: String?,
    body: Data?
  ) async throws -> T {
    let request = try buildRequest(method: method, path: path, queryItems: queryItems, token: token, body: body)
    let (data, response) = try await session.data(for: request)
    try validateResponse(data: data, response: response)

    do {
      return try Self.makeDecoder().decode(T.self, from: data)
    } catch {
      throw TypoAPIError.decodingError(error.localizedDescription)
    }
  }

  private func buildRequest(
    method: String,
    path: String,
    queryItems: [URLQueryItem],
    token: String?,
    body: Data?
  ) throws -> URLRequest {
    guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
      throw TypoAPIError.invalidURL
    }
    components.path = path
    if !queryItems.isEmpty {
      components.queryItems = queryItems
    }
    guard let url = components.url else {
      throw TypoAPIError.invalidURL
    }

    var request = URLRequest(url: url)
    request.httpMethod = method
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    request.setValue("Typo iOS/0.0.0", forHTTPHeaderField: "User-Agent")
    if let token {
      request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    }
    if let body {
      request.httpBody = body
      request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    return request
  }

  private func validateResponse(data: Data, response: URLResponse) throws {
    guard let http = response as? HTTPURLResponse else {
      throw TypoAPIError.serverError(statusCode: 0, message: "无法解析服务端响应")
    }
    guard (200 ..< 300).contains(http.statusCode) else {
      let errorMessage = parseErrorMessage(from: data)
      if http.statusCode == 401 {
        if errorMessage == "expired_token" {
          throw TypoAPIError.expiredToken
        }
        throw TypoAPIError.unauthorized
      }
      if errorMessage == "authorization_pending" {
        throw TypoAPIError.authorizationPending
      }
      if errorMessage == "slow_down" {
        throw TypoAPIError.slowDown
      }
      throw TypoAPIError.serverError(
        statusCode: http.statusCode,
        message: errorMessage ?? "请求失败（HTTP \(http.statusCode)）"
      )
    }
  }

  private func parseErrorMessage(from data: Data) -> String? {
    guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return nil
    }
    return object["error"] as? String
  }
}

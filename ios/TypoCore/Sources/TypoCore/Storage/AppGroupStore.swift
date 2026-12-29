import Foundation
#if canImport(Security)
import Security
#endif

public struct WidgetDeckSnapshot: Codable, Equatable, Sendable {
  public let cards: [ReviewCard]
  public let activeCount: Int
  public let updatedAt: Date

  public init(cards: [ReviewCard], activeCount: Int, updatedAt: Date = Date()) {
    self.cards = cards
    self.activeCount = activeCount
    self.updatedAt = updatedAt
  }
}

public final class AppGroupStore: @unchecked Sendable {
  public static let suiteName = "group.cc.yuler.typo"
  private static let snapshotKey = "daily_deck_snapshot_v1"
  private static let apiBaseURLKey = "api_base_url_v1"

  private let defaults: UserDefaults

  public init(userDefaults: UserDefaults? = nil) {
    self.defaults = userDefaults ?? UserDefaults(suiteName: Self.suiteName) ?? .standard
  }

  public func saveSnapshot(_ snapshot: WidgetDeckSnapshot) {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    guard let data = try? encoder.encode(snapshot) else { return }
    defaults.set(data, forKey: Self.snapshotKey)
  }

  public func loadSnapshot() -> WidgetDeckSnapshot? {
    guard let data = defaults.data(forKey: Self.snapshotKey) else { return nil }
    return try? TypoAPIClient.makeDecoder().decode(WidgetDeckSnapshot.self, from: data)
  }

  public func clearSnapshot() {
    defaults.removeObject(forKey: Self.snapshotKey)
  }

  public func saveBaseURL(_ url: URL) {
    defaults.set(url.absoluteString, forKey: Self.apiBaseURLKey)
  }

  public func loadBaseURL() -> URL {
    guard let raw = defaults.string(forKey: Self.apiBaseURLKey), let url = URL(string: raw) else {
      return TypoAPIClient.defaultBaseURL
    }
    return url
  }
}

public enum KeychainTokenStore {
  private static let service = "cc.yuler.typo.ios"
  private static let account = "api_token"

  public static func save(token: String) {
    #if canImport(Security)
    let data = Data(token.utf8)
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
    SecItemDelete(query as CFDictionary)

    var item = query
    item[kSecValueData as String] = data
    item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
    SecItemAdd(item as CFDictionary, nil)
    #endif
  }

  public static func load() -> String? {
    #if canImport(Security)
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var result: AnyObject?
    let status = SecItemCopyMatching(query as CFDictionary, &result)
    guard status == errSecSuccess, let data = result as? Data else { return nil }
    return String(data: data, encoding: .utf8)
    #else
    return nil
    #endif
  }

  public static func clear() {
    #if canImport(Security)
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
    SecItemDelete(query as CFDictionary)
    #endif
  }
}

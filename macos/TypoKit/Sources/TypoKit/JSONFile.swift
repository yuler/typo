import Foundation

/// A Codable value persisted as one JSON file, written atomically.
public struct JSONFile<Value: Codable>: Sendable {
  public let url: URL

  public init(_ url: URL) {
    self.url = url
  }

  /// The stored value, or nil when the file is missing or unreadable.
  public func load() -> Value? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try? decoder.decode(Value.self, from: data)
  }

  public func save(_ value: Value) throws {
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(value).write(to: url, options: .atomic)
  }
}

extension HistoryQuery {
  /// How many refinements a signed-out user keeps on this Mac.
  public static let localLimit = 200

  /// Puts `entry` first and drops the oldest entries beyond `limit`.
  public static func prepend(_ entry: HistoryEntry, to entries: [HistoryEntry], limit: Int = localLimit) -> [HistoryEntry] {
    Array(([entry] + entries).prefix(limit))
  }
}

import Foundation

/// One refinement: the original selection and what typo returned.
/// Matches `api/v1/completions/_completion.json.jbuilder`.
public struct HistoryEntry: Codable, Identifiable, Hashable, Sendable {
  public var id: String
  public var input: String
  public var output: String?
  public var prompt: String?
  /// The slash trigger used, or `/default`.
  public var promptKey: String
  public var provider: String?
  public var model: String?
  public var durationMs: Int?
  public var status: String
  public var createdAt: Date

  public init(
    id: String = UUID().uuidString,
    input: String,
    output: String?,
    prompt: String? = nil,
    promptKey: String = HistoryEntry.defaultKey,
    provider: String? = nil,
    model: String? = nil,
    durationMs: Int? = nil,
    status: String = "success",
    createdAt: Date = Date()
  ) {
    self.id = id
    self.input = input
    self.output = output
    self.prompt = prompt
    self.promptKey = promptKey
    self.provider = provider
    self.model = model
    self.durationMs = durationMs
    self.status = status
    self.createdAt = createdAt
  }

  enum CodingKeys: String, CodingKey {
    case id, input, output, prompt, provider, model, status
    case promptKey = "prompt_key"
    case durationMs = "duration_ms"
    case createdAt = "created_at"
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(String.self, forKey: .id)
    input = try c.decodeIfPresent(String.self, forKey: .input) ?? ""
    output = try c.decodeIfPresent(String.self, forKey: .output)
    prompt = try c.decodeIfPresent(String.self, forKey: .prompt)
    promptKey = try c.decodeIfPresent(String.self, forKey: .promptKey) ?? Self.defaultKey
    provider = try c.decodeIfPresent(String.self, forKey: .provider)
    model = try c.decodeIfPresent(String.self, forKey: .model)
    durationMs = try c.decodeIfPresent(Int.self, forKey: .durationMs)
    status = try c.decodeIfPresent(String.self, forKey: .status) ?? "success"
    createdAt = try c.decode(Date.self, forKey: .createdAt)
  }

  public static let defaultKey = "/default"

  public var isDefaultPrompt: Bool { promptKey == Self.defaultKey }

  /// Human-readable provider/model label, e.g. "DeepSeek · deepseek-chat".
  public var providerLabel: String? {
    let providerName: String? = switch provider {
    case "typo": "Typo Cloud"
    case "deepseek": "DeepSeek"
    case "bailian": "Alibaba Bailian"
    case "ollama": "Ollama"
    case "custom": "Custom"
    case let other?: other.isEmpty ? nil : other
    case nil: nil
    }
    let cleanModel = model?.trimmingCharacters(in: .whitespacesAndNewlines)
    let parts = [providerName, cleanModel?.isEmpty == false ? cleanModel : nil].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  /// "1.2s", or nil when the server did not record a duration.
  public var durationLabel: String? {
    guard let durationMs else { return nil }
    return String(format: "%.1fs", Double(durationMs) / 1000)
  }
}

/// The time filter in the History toolbar.
public enum HistoryRange: String, CaseIterable, Identifiable, Sendable {
  case all, today, week, month

  public var id: String { rawValue }

  /// The earliest date included, or nil for `.all`.
  public func start(now: Date, calendar: Calendar) -> Date? {
    switch self {
    case .all: nil
    case .today: calendar.startOfDay(for: now)
    case .week: calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now))
    case .month: calendar.date(byAdding: .day, value: -29, to: calendar.startOfDay(for: now))
    }
  }
}

/// Entries that share a calendar day, newest first.
public struct HistoryDay: Identifiable, Hashable, Sendable {
  public enum Label: Hashable, Sendable {
    case today, yesterday
    case date(Date)
  }

  public var id: Date { day }
  public var day: Date
  public var label: Label
  public var entries: [HistoryEntry]
}

public enum HistoryQuery {
  /// Keeps entries inside `range` whose input, output or prompt key contains `search`.
  public static func filter(
    _ entries: [HistoryEntry],
    range: HistoryRange,
    search: String,
    now: Date = Date(),
    calendar: Calendar = .current
  ) -> [HistoryEntry] {
    let start = range.start(now: now, calendar: calendar)
    let needle = search.trimmingCharacters(in: .whitespacesAndNewlines)
    return entries.filter { entry in
      if let start, entry.createdAt < start { return false }
      guard !needle.isEmpty else { return true }
      return entry.input.localizedCaseInsensitiveContains(needle)
        || (entry.output ?? "").localizedCaseInsensitiveContains(needle)
        || entry.promptKey.localizedCaseInsensitiveContains(needle)
    }
  }

  /// Groups entries by day, newest day and newest entry first.
  public static func group(_ entries: [HistoryEntry], now: Date = Date(), calendar: Calendar = .current) -> [HistoryDay] {
    let today = calendar.startOfDay(for: now)
    let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
    let byDay = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.createdAt) }
    return byDay.keys.sorted(by: >).map { day in
      let label: HistoryDay.Label = day == today ? .today : day == yesterday ? .yesterday : .date(day)
      return HistoryDay(day: day, label: label, entries: byDay[day]!.sorted { $0.createdAt > $1.createdAt })
    }
  }

  /// How many entries were created on the same calendar day as `now`.
  public static func countToday(_ entries: [HistoryEntry], now: Date = Date(), calendar: Calendar = .current) -> Int {
    entries.filter { calendar.isDate($0.createdAt, inSameDayAs: now) }.count
  }
}

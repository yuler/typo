import Foundation
import Testing
@testable import TypoKit

struct HistoryQueryTests {
  var calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    return calendar
  }()

  /// Tue 2026-12-08 14:02 in Shanghai.
  var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 14, minute: 2))! }

  func entry(_ id: String, daysAgo: Int, hour: Int = 10, input: String = "hello", key: String = "/default") -> HistoryEntry {
    let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now))!
    let date = calendar.date(byAdding: .hour, value: hour, to: day)!
    return HistoryEntry(id: id, input: input, output: "out", promptKey: key, createdAt: date)
  }

  @Test func rangeFilters() {
    let entries = [entry("a", daysAgo: 0), entry("b", daysAgo: 1), entry("c", daysAgo: 6), entry("d", daysAgo: 7), entry("e", daysAgo: 40)]
    func ids(_ range: HistoryRange) -> [String] {
      HistoryQuery.filter(entries, range: range, search: "", now: now, calendar: calendar).map(\.id)
    }
    #expect(ids(.all) == ["a", "b", "c", "d", "e"])
    #expect(ids(.today) == ["a"])
    #expect(ids(.week) == ["a", "b", "c"])
    #expect(ids(.month) == ["a", "b", "c", "d"])
  }

  @Test func searchMatchesInputOutputAndKey() {
    let entries = [entry("a", daysAgo: 0, input: "Good Morning"), entry("b", daysAgo: 0, key: "/zh"), entry("c", daysAgo: 0)]
    #expect(HistoryQuery.filter(entries, range: .all, search: "morning", now: now, calendar: calendar).map(\.id) == ["a"])
    #expect(HistoryQuery.filter(entries, range: .all, search: "/zh", now: now, calendar: calendar).map(\.id) == ["b"])
    #expect(HistoryQuery.filter(entries, range: .all, search: "OUT", now: now, calendar: calendar).count == 3)
  }

  @Test func groupsByDayNewestFirst() {
    let entries = [entry("old", daysAgo: 3), entry("t1", daysAgo: 0, hour: 9), entry("y", daysAgo: 1), entry("t2", daysAgo: 0, hour: 13)]
    let days = HistoryQuery.group(entries, now: now, calendar: calendar)
    #expect(days.map(\.label) == [.today, .yesterday, .date(days[2].day)])
    #expect(days[0].entries.map(\.id) == ["t2", "t1"])
    #expect(HistoryQuery.countToday(entries, now: now, calendar: calendar) == 2)
  }

  @Test func prependCapsLength() {
    let entries = (0..<5).map { entry("\($0)", daysAgo: 0) }
    let result = HistoryQuery.prepend(entry("new", daysAgo: 0), to: entries, limit: 3)
    #expect(result.map(\.id) == ["new", "0", "1"])
  }

  @Test func decodesServerJSON() throws {
    let json = """
    [{"id":"0193","input":"teh cat","output":"The cat.","prompt":"Fix","prompt_key":"/fix","duration_ms":1234,"status":"success","created_at":"2026-12-08T06:02:00.123Z"},
     {"id":"0194","input":"x","output":null,"prompt":null,"prompt_key":"/default","duration_ms":null,"status":"pending","created_at":"2026-12-08T06:03:00Z"}]
    """
    let entries = try TypoAPI.decoder.decode([HistoryEntry].self, from: Data(json.utf8))
    #expect(entries.count == 2)
    #expect(entries[0].promptKey == "/fix")
    #expect(entries[0].durationLabel == "1.2s")
    #expect(entries[1].output == nil)
    #expect(entries[1].isDefaultPrompt)
  }
}

struct SemanticVersionTests {
  @Test func parsing() {
    #expect(SemanticVersion("1.6.0") == SemanticVersion(1, 6, 0))
    #expect(SemanticVersion("v2.1") == SemanticVersion(2, 1, 0))
    #expect(SemanticVersion("1.2.3-beta.1") == SemanticVersion(1, 2, 3))
    #expect(SemanticVersion("1.x") == nil)
    #expect(SemanticVersion("") == nil)
  }

  @Test func ordering() {
    #expect(SemanticVersion(1, 10, 0) > SemanticVersion(1, 9, 9))
    #expect(SemanticVersion(0, 1, 0) < SemanticVersion(1, 6, 0))
  }
}

struct APIErrorTests {
  @Test func mapsStatusCodes() {
    #expect(TypoAPI.error(status: 401, data: Data()) == .unauthorized)
    #expect(TypoAPI.error(status: 426, data: Data(#"{"error":"Upgrade required","minimum_version":"1.6.0"}"#.utf8)) == .upgradeRequired(minimum: "1.6.0"))
    #expect(TypoAPI.error(status: 429, data: Data(#"{"error":"Slow down"}"#.utf8)) == .rateLimited("Slow down"))
    #expect(TypoAPI.error(status: 422, data: Data(#"{"errors":["a","b"]}"#.utf8)) == .server(status: 422, message: "a\nb"))
  }
}

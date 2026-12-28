import Foundation
import Testing
@testable import TypoKit

struct FlashcardTests {
  static let cardJSON = """
  {"id":"0195","language":"en","category":"grammar","front":"He go to school.","back":"He goes to school.","explanation":"Third person singular takes -s.","widget_snippet":null,"fingerprint":"abc","occurrences_count":3,"status":"active","reviews_count":1,"last_reviewed_at":"2026-12-08T06:02:00.123Z","source_completion_ids":["0193"],"created_at":"2026-12-01T00:00:00Z","updated_at":"2026-12-08T06:02:00Z"}
  """

  @Test func decodesDailyDeck() throws {
    let json = """
    {"cards":[\(Self.cardJSON),
      {"id":"0196","language":"ja","category":"vocabulary","front":"ありがとう","back":"Thank you","explanation":null,"occurrences_count":1,"status":"active","reviews_count":0,"last_reviewed_at":null,"source_completion_ids":[],"created_at":"2026-12-01T00:00:00Z","updated_at":"2026-12-01T00:00:00Z"},
      {"id":"0197","language":"en","category":"spelling","front":"teh","back":"the","status":"active"}],
     "meta":{"active_count":12,"mastered_count":4,"reviewed_today_count":2,"pending_completions_count":7}}
    """
    let deck = try CLIJSON.decoder.decode(FlashcardDeck.self, from: Data(json.utf8))
    #expect(deck.cards.count == 3)
    #expect(deck.cards[0].occurrencesCount == 3)
    #expect(deck.cards[0].explanation == "Third person singular takes -s.")
    #expect(deck.cards[1].explanation == nil)
    #expect(deck.cards[2].reviewsCount == 0)
    #expect(deck.languages == ["en", "ja"])
    #expect(deck.meta == FlashcardDeckMeta(activeCount: 12, masteredCount: 4, reviewedTodayCount: 2, pendingCompletionsCount: 7))
  }

  @Test func decodesEmptyDeckWithoutMeta() throws {
    let deck = try CLIJSON.decoder.decode(FlashcardDeck.self, from: Data(#"{"cards":[]}"#.utf8))
    #expect(deck.cards.isEmpty)
    #expect(deck.languages.isEmpty)
    #expect(deck.meta == FlashcardDeckMeta())
  }

  @Test func reviewPassesDecisionAndDecodesCard() async throws {
    let reviewed = Self.cardJSON.replacingOccurrences(of: #""status":"active""#, with: #""status":"mastered""#)
    let runner = FakeRunner(results: [
      ProcessResult(exitCode: 0, stdout: Data((reviewed + "\n").utf8), stderr: Data()),
    ])
    let engine = CliEngine(runner: runner, executableURL: URL(fileURLWithPath: "/usr/bin/true"))
    let card = try await engine.flashcardsReview(id: "0195", decision: .master)
    #expect(card.isMastered)
    #expect(runner.runArguments == [["flashcards", "review", "0195", "master", "--json"]])
  }

  @Test func dailyPassesLanguageFilter() async throws {
    let runner = FakeRunner(results: [
      ProcessResult(exitCode: 0, stdout: Data(#"{"cards":[],"meta":{"pending_completions_count":2}}"#.utf8), stderr: Data()),
    ])
    let engine = CliEngine(runner: runner, executableURL: URL(fileURLWithPath: "/usr/bin/true"))
    let deck = try await engine.flashcardsDaily(language: "ja")
    #expect(deck.meta.pendingCompletionsCount == 2)
    #expect(runner.runArguments == [["flashcards", "daily", "--language", "ja", "--json"]])
  }
}

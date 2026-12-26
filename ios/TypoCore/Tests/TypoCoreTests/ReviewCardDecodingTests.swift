import Foundation
import XCTest
@testable import TypoCore

final class ReviewCardDecodingTests: XCTestCase {
  func testDecodesDailyDeckResponseWithFractionalISO8601Dates() throws {
    let json = """
    {
      "cards": [
        {
          "id": "card-1",
          "category": "grammar",
          "front": "Thanks for ___ reply.",
          "back": "Thanks for your reply.",
          "explanation": "Use possessive your before a noun.",
          "widget_snippet": "✗ thanks for you reply → ✓ your reply",
          "fingerprint": "grammar:thanks_for_your",
          "occurrences_count": 2,
          "status": "active",
          "reviews_count": 1,
          "last_reviewed_at": "2026-12-24T08:52:26.623Z",
          "source_completion_ids": ["c-1", "c-2"],
          "created_at": "2026-12-24T08:00:00.000Z",
          "updated_at": "2026-12-24T08:52:26.623Z"
        }
      ],
      "meta": {
        "active_count": 5,
        "mastered_count": 12,
        "reviewed_today_count": 3,
        "pending_completions_count": 18
      }
    }
    """

    let data = Data(json.utf8)
    let response = try TypoAPIClient.makeDecoder().decode(DailyDeckResponse.self, from: data)

    XCTAssertEqual(response.cards.count, 1)
    let card = try XCTUnwrap(response.cards.first)
    XCTAssertEqual(card.id, "card-1")
    XCTAssertEqual(card.category, .grammar)
    XCTAssertEqual(card.occurrencesCount, 2)
    XCTAssertEqual(card.status, .active)
    XCTAssertEqual(card.displaySnippet, "✗ thanks for you reply → ✓ your reply")
    XCTAssertNotNil(card.lastReviewedAt)
    XCTAssertEqual(response.meta.activeCount, 5)
    XCTAssertEqual(response.meta.pendingCompletionsCount, 18)
  }

  func testDisplaySnippetFallsBackWhenWidgetSnippetEmpty() {
    let card = ReviewCard(
      id: "c-2",
      category: .vocabulary,
      front: "stitched",
      back: "用针线缝制的",
      widgetSnippet: "   "
    )
    XCTAssertEqual(card.displaySnippet, "stitched → 用针线缝制的")
  }
}

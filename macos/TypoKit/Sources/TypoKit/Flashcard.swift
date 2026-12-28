import Foundation

/// One review card distilled from past refinements (`typo flashcards … --json`).
/// Decodes only what the review window needs; unknown keys are ignored.
public struct Flashcard: Decodable, Identifiable, Hashable, Sendable {
  public var id: String
  public var language: String
  /// `grammar`, `expression`, `spelling` or `vocabulary`.
  public var category: String
  public var front: String
  public var back: String
  public var explanation: String?
  public var occurrencesCount: Int
  /// `active`, `mastered` or `dismissed`.
  public var status: String
  public var reviewsCount: Int

  public init(
    id: String,
    language: String,
    category: String,
    front: String,
    back: String,
    explanation: String? = nil,
    occurrencesCount: Int = 1,
    status: String = "active",
    reviewsCount: Int = 0
  ) {
    self.id = id
    self.language = language
    self.category = category
    self.front = front
    self.back = back
    self.explanation = explanation
    self.occurrencesCount = occurrencesCount
    self.status = status
    self.reviewsCount = reviewsCount
  }

  enum CodingKeys: String, CodingKey {
    case id, language, category, front, back, explanation, status
    case occurrencesCount = "occurrences_count"
    case reviewsCount = "reviews_count"
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decode(String.self, forKey: .id)
    language = try c.decodeIfPresent(String.self, forKey: .language) ?? ""
    category = try c.decodeIfPresent(String.self, forKey: .category) ?? ""
    front = try c.decodeIfPresent(String.self, forKey: .front) ?? ""
    back = try c.decodeIfPresent(String.self, forKey: .back) ?? ""
    explanation = try c.decodeIfPresent(String.self, forKey: .explanation)
    occurrencesCount = try c.decodeIfPresent(Int.self, forKey: .occurrencesCount) ?? 1
    status = try c.decodeIfPresent(String.self, forKey: .status) ?? "active"
    reviewsCount = try c.decodeIfPresent(Int.self, forKey: .reviewsCount) ?? 0
  }

  public var isMastered: Bool { status == "mastered" }
}

/// What the user decided about a card: `typo flashcards review <id> <decision>`.
public enum FlashcardDecision: String, CaseIterable, Sendable {
  case master, again, dismiss
}

/// Counts that come with the daily deck.
public struct FlashcardDeckMeta: Decodable, Equatable, Sendable {
  public var activeCount: Int
  public var masteredCount: Int
  public var reviewedTodayCount: Int
  public var pendingCompletionsCount: Int

  public init(activeCount: Int = 0, masteredCount: Int = 0, reviewedTodayCount: Int = 0, pendingCompletionsCount: Int = 0) {
    self.activeCount = activeCount
    self.masteredCount = masteredCount
    self.reviewedTodayCount = reviewedTodayCount
    self.pendingCompletionsCount = pendingCompletionsCount
  }

  enum CodingKeys: String, CodingKey {
    case activeCount = "active_count"
    case masteredCount = "mastered_count"
    case reviewedTodayCount = "reviewed_today_count"
    case pendingCompletionsCount = "pending_completions_count"
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    activeCount = try c.decodeIfPresent(Int.self, forKey: .activeCount) ?? 0
    masteredCount = try c.decodeIfPresent(Int.self, forKey: .masteredCount) ?? 0
    reviewedTodayCount = try c.decodeIfPresent(Int.self, forKey: .reviewedTodayCount) ?? 0
    pendingCompletionsCount = try c.decodeIfPresent(Int.self, forKey: .pendingCompletionsCount) ?? 0
  }
}

/// Today's cards from `typo flashcards daily`.
public struct FlashcardDeck: Decodable, Equatable, Sendable {
  public var cards: [Flashcard]
  public var meta: FlashcardDeckMeta

  public init(cards: [Flashcard] = [], meta: FlashcardDeckMeta = FlashcardDeckMeta()) {
    self.cards = cards
    self.meta = meta
  }

  enum CodingKeys: String, CodingKey {
    case cards, meta
  }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    cards = try c.decodeIfPresent([Flashcard].self, forKey: .cards) ?? []
    meta = try c.decodeIfPresent(FlashcardDeckMeta.self, forKey: .meta) ?? FlashcardDeckMeta()
  }

  /// Distinct card languages in first-seen order, e.g. `["en", "ja"]`.
  public var languages: [String] {
    var seen: [String] = []
    for card in cards where !card.language.isEmpty && !seen.contains(card.language) {
      seen.append(card.language)
    }
    return seen
  }
}

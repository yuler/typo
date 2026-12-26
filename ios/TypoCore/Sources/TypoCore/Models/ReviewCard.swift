import Foundation

public enum CardCategory: String, Codable, CaseIterable, Sendable, Identifiable {
  case grammar
  case expression
  case spelling
  case vocabulary

  public var id: String { rawValue }

  public var displayName: String {
    switch self {
    case .grammar: return "语法搭配"
    case .expression: return "地道表达"
    case .spelling: return "高频拼写"
    case .vocabulary: return "生词积累"
    }
  }

  public var shortLabel: String {
    switch self {
    case .grammar: return "语法"
    case .expression: return "表达"
    case .spelling: return "拼写"
    case .vocabulary: return "生词"
    }
  }
}

public enum CardStatus: String, Codable, CaseIterable, Sendable {
  case active
  case mastered
  case dismissed

  public var displayName: String {
    switch self {
    case .active: return "待复习"
    case .mastered: return "已记住"
    case .dismissed: return "已忽略"
    }
  }
}

public enum ReviewDecision: String, Codable, Sendable {
  case master
  case again
  case dismiss
}

public struct ReviewCard: Codable, Identifiable, Equatable, Hashable, Sendable {
  public let id: String
  public let category: CardCategory
  public let front: String
  public let back: String
  public let explanation: String?
  public let widgetSnippet: String?
  public let fingerprint: String
  public let occurrencesCount: Int
  public let status: CardStatus
  public let reviewsCount: Int
  public let lastReviewedAt: Date?
  public let sourceCompletionIds: [String]
  public let createdAt: Date?
  public let updatedAt: Date?

  public var displaySnippet: String {
    if let widgetSnippet, !widgetSnippet.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return widgetSnippet
    }
    return "\(front) → \(back)"
  }

  public init(
    id: String,
    category: CardCategory,
    front: String,
    back: String,
    explanation: String? = nil,
    widgetSnippet: String? = nil,
    fingerprint: String = "",
    occurrencesCount: Int = 1,
    status: CardStatus = .active,
    reviewsCount: Int = 0,
    lastReviewedAt: Date? = nil,
    sourceCompletionIds: [String] = [],
    createdAt: Date? = nil,
    updatedAt: Date? = nil
  ) {
    self.id = id
    self.category = category
    self.front = front
    self.back = back
    self.explanation = explanation
    self.widgetSnippet = widgetSnippet
    self.fingerprint = fingerprint
    self.occurrencesCount = occurrencesCount
    self.status = status
    self.reviewsCount = reviewsCount
    self.lastReviewedAt = lastReviewedAt
    self.sourceCompletionIds = sourceCompletionIds
    self.createdAt = createdAt
    self.updatedAt = updatedAt
  }

  enum CodingKeys: String, CodingKey {
    case id
    case category
    case front
    case back
    case explanation
    case widgetSnippet = "widget_snippet"
    case fingerprint
    case occurrencesCount = "occurrences_count"
    case status
    case reviewsCount = "reviews_count"
    case lastReviewedAt = "last_reviewed_at"
    case sourceCompletionIds = "source_completion_ids"
    case createdAt = "created_at"
    case updatedAt = "updated_at"
  }
}

public struct DailyDeckMeta: Codable, Equatable, Sendable {
  public let activeCount: Int
  public let masteredCount: Int
  public let reviewedTodayCount: Int
  public let pendingCompletionsCount: Int

  public init(
    activeCount: Int = 0,
    masteredCount: Int = 0,
    reviewedTodayCount: Int = 0,
    pendingCompletionsCount: Int = 0
  ) {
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
}

public struct DailyDeckResponse: Codable, Equatable, Sendable {
  public let cards: [ReviewCard]
  public let meta: DailyDeckMeta

  public init(cards: [ReviewCard], meta: DailyDeckMeta) {
    self.cards = cards
    self.meta = meta
  }
}

public struct BatchDistillResponse: Codable, Equatable, Sendable {
  public let processedCompletions: Int
  public let skippedCompletions: Int
  public let cards: [ReviewCard]

  public init(processedCompletions: Int, skippedCompletions: Int, cards: [ReviewCard]) {
    self.processedCompletions = processedCompletions
    self.skippedCompletions = skippedCompletions
    self.cards = cards
  }

  enum CodingKeys: String, CodingKey {
    case processedCompletions = "processed_completions"
    case skippedCompletions = "skipped_completions"
    case cards
  }
}

public struct RefineDistillResponse: Codable, Equatable, Sendable {
  public let refinedText: String
  public let completionId: String
  public let cards: [ReviewCard]

  public init(refinedText: String, completionId: String, cards: [ReviewCard]) {
    self.refinedText = refinedText
    self.completionId = completionId
    self.cards = cards
  }

  enum CodingKeys: String, CodingKey {
    case refinedText = "refined_text"
    case completionId = "completion_id"
    case cards
  }
}

public struct SessionIdentity: Codable, Equatable, Sendable {
  public let name: String?
  public let email: String
  public let avatarUrl: String?

  public init(name: String? = nil, email: String, avatarUrl: String? = nil) {
    self.name = name
    self.email = email
    self.avatarUrl = avatarUrl
  }

  enum CodingKeys: String, CodingKey {
    case name
    case email
    case avatarUrl = "avatar_url"
  }
}

public struct DeviceAuthorizationResponse: Codable, Equatable, Sendable {
  public let deviceCode: String
  public let userCode: String
  public let verificationUri: String
  public let expiresIn: Int
  public let interval: Int

  enum CodingKeys: String, CodingKey {
    case deviceCode = "device_code"
    case userCode = "user_code"
    case verificationUri = "verification_uri"
    case expiresIn = "expires_in"
    case interval
  }
}

public struct DeviceTokenResponse: Codable, Equatable, Sendable {
  public let accessToken: String

  enum CodingKeys: String, CodingKey {
    case accessToken = "access_token"
  }
}

public enum SampleCards {
  public static let starter: [ReviewCard] = [
    ReviewCard(
      id: "sample-1",
      category: .grammar,
      front: "Thanks for ___ reply.",
      back: "Thanks for your reply.",
      explanation: "名词前需用形容词性物主代词 your，避免受口语习惯影响写成 you。",
      widgetSnippet: "✗ thanks for you reply → ✓ your reply",
      fingerprint: "grammar:thanks_for_your",
      occurrencesCount: 2
    ),
    ReviewCard(
      id: "sample-2",
      category: .spelling,
      front: "Thanks for your [replay / reply].",
      back: "reply（回复）≠ replay（重播）",
      explanation: "两者都是合法英文词，拼写检查不会标红，最容易误发。",
      widgetSnippet: "reply（回复）≠ replay（重播）",
      fingerprint: "spelling:reply_vs_replay",
      occurrencesCount: 1
    ),
    ReviewCard(
      id: "sample-3",
      category: .expression,
      front: "I will use it ___ future.",
      back: "in the future",
      explanation: "表示「将来/以后」固定搭配用 in the future，不用 for future。",
      widgetSnippet: "✗ for future → ✓ in the future",
      fingerprint: "expression:in_the_future",
      occurrencesCount: 1
    ),
  ]
}

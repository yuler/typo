import Foundation
import Observation
import TypoKit

/// Today's review deck via `typo flashcards daily`, reviewed one card at a time. Empty when signed out.
@MainActor
@Observable
final class FlashcardStore {
  private(set) var cards: [Flashcard] = []
  private(set) var meta = FlashcardDeckMeta()
  /// Position of the card on screen; equals `cards.count` once the deck is finished.
  private(set) var index = 0
  /// Languages of the unfiltered deck; the filter shows when there are two or more.
  private(set) var languages: [String] = []
  /// Active language filter, nil for all.
  private(set) var language: String?
  private(set) var isLoading = false
  private(set) var isReviewing = false
  private(set) var hasLoaded = false
  private(set) var error: String?
  /// Bumped on every loaded deck so the window can reset per-card state.
  private(set) var deckVersion = 0

  @ObservationIgnored private let cli: CliEngine
  @ObservationIgnored private let account: Account
  @ObservationIgnored private var loadToken = 0
  @ObservationIgnored private var loadedOn: Date?

  var current: Flashcard? { cards.indices.contains(index) ? cards[index] : nil }
  var isFinished: Bool { !cards.isEmpty && index >= cards.count }

  init(cli: CliEngine, account: Account) {
    self.cli = cli
    self.account = account
  }

  /// Reload unless a review is under way today: the deck re-serves cards answered "again".
  func reloadIfStale() async {
    guard !isLoading, !isReviewing else { return }
    if let loadedOn, index > 0, Calendar.current.isDateInToday(loadedOn) { return }
    await reload()
  }

  func reload() async {
    loadToken += 1
    let token = loadToken
    guard account.isSignedIn else {
      isLoading = false
      loadedOn = nil
      cards = []
      meta = FlashcardDeckMeta()
      index = 0
      languages = []
      language = nil
      error = nil
      hasLoaded = true
      return
    }
    let filter = language
    isLoading = true
    defer {
      if token == loadToken {
        isLoading = false
        hasLoaded = true
      }
    }
    do {
      let deck = try await cli.flashcardsDaily(language: filter)
      guard token == loadToken else { return }
      cards = deck.cards
      meta = deck.meta
      index = 0
      deckVersion += 1
      loadedOn = Date()
      if filter == nil {
        languages = deck.languages
      }
      error = nil
    }
    catch let error as CliError where error.isUnauthorized {
      guard token == loadToken else { return }
      account.handleUnauthorized()
      fail(error)
    }
    catch {
      guard token == loadToken else { return }
      fail(error)
    }
  }

  func select(language: String?) async {
    guard language != self.language, !isReviewing else { return }
    self.language = language
    await reload()
  }

  func review(_ decision: FlashcardDecision) async {
    guard account.isSignedIn, let card = current, !isReviewing, !isLoading else { return }
    let version = deckVersion
    isReviewing = true
    defer { isReviewing = false }
    do {
      let updated = try await cli.flashcardsReview(id: card.id, decision: decision)
      guard version == deckVersion, current?.id == card.id else { return }
      if updated.isMastered, !card.isMastered {
        meta.masteredCount += 1
      }
      meta.reviewedTodayCount += 1
      index += 1
      error = nil
    }
    catch let error as CliError where error.isUnauthorized {
      account.handleUnauthorized()
      fail(error)
    }
    catch {
      fail(error)
    }
  }

  private func fail(_ error: Error) {
    Log.error("Flashcards failed: \(error)")
    self.error = ErrorText.describe(error)
  }
}

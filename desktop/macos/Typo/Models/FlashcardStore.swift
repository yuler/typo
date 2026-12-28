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

  @ObservationIgnored private let cli: CliEngine
  @ObservationIgnored private let account: Account

  var current: Flashcard? { cards.indices.contains(index) ? cards[index] : nil }
  var isFinished: Bool { !cards.isEmpty && index >= cards.count }

  init(cli: CliEngine, account: Account) {
    self.cli = cli
    self.account = account
  }

  func reload() async {
    guard account.isSignedIn else {
      cards = []
      meta = FlashcardDeckMeta()
      index = 0
      languages = []
      language = nil
      error = nil
      hasLoaded = true
      return
    }
    isLoading = true
    defer {
      isLoading = false
      hasLoaded = true
    }
    do {
      let deck = try await cli.flashcardsDaily(language: language)
      cards = deck.cards
      meta = deck.meta
      index = 0
      if language == nil {
        languages = deck.languages
      }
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

  func select(language: String?) async {
    guard language != self.language else { return }
    self.language = language
    await reload()
  }

  func review(_ decision: FlashcardDecision) async {
    guard account.isSignedIn, let card = current, !isReviewing else { return }
    isReviewing = true
    defer { isReviewing = false }
    do {
      let updated = try await cli.flashcardsReview(id: card.id, decision: decision)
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

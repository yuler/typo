import Foundation
import SwiftUI
import TypoCore
#if canImport(WidgetKit)
import WidgetKit
#endif

@MainActor
final class AppStore: ObservableObject {
  @Published var isAuthenticated = false
  @Published var isSigningIn = false
  @Published var session: SessionIdentity?
  @Published var apiBaseURLString: String

  @Published var dailyCards: [ReviewCard] = []
  @Published var dailyMeta = DailyDeckMeta()
  @Published var libraryCards: [ReviewCard] = []

  @Published var isLoadingDeck = false
  @Published var isLoadingLibrary = false
  @Published var isDistilling = false
  @Published var errorMessage: String?
  @Published var statusBanner: String?

  @Published var reminderEnabled: Bool {
    didSet {
      UserDefaults.standard.set(reminderEnabled, forKey: "typo_reminder_enabled")
      Task { await syncReminderSchedule() }
    }
  }

  @Published var reminderHour: Int {
    didSet {
      UserDefaults.standard.set(reminderHour, forKey: "typo_reminder_hour")
      Task { await syncReminderSchedule() }
    }
  }

  @Published var reminderMinute: Int {
    didSet {
      UserDefaults.standard.set(reminderMinute, forKey: "typo_reminder_minute")
      Task { await syncReminderSchedule() }
    }
  }

  private let groupStore = AppGroupStore()
  private var token: String?

  init() {
    let savedURL = groupStore.loadBaseURL()
    self.apiBaseURLString = savedURL.absoluteString
    self.reminderEnabled = UserDefaults.standard.bool(forKey: "typo_reminder_enabled")
    let savedHour = UserDefaults.standard.object(forKey: "typo_reminder_hour") as? Int
    let savedMinute = UserDefaults.standard.object(forKey: "typo_reminder_minute") as? Int
    self.reminderHour = savedHour ?? 9
    self.reminderMinute = savedMinute ?? 0
  }

  var apiClient: TypoAPIClient {
    let url = URL(string: apiBaseURLString.trimmingCharacters(in: .whitespacesAndNewlines)) ?? TypoAPIClient.defaultBaseURL
    return TypoAPIClient(baseURL: url)
  }

  var personalAccessTokenCreateURL: URL {
    let base = URL(string: apiBaseURLString.trimmingCharacters(in: .whitespacesAndNewlines)) ?? TypoAPIClient.defaultBaseURL
    return base.appending(path: "my/access_tokens/new")
  }

  func bootstrap() async {
    if let savedToken = KeychainTokenStore.load(), !savedToken.isEmpty {
      self.token = savedToken
      self.isAuthenticated = true
      if let snapshot = groupStore.loadSnapshot() {
        self.dailyCards = snapshot.cards
        self.dailyMeta = DailyDeckMeta(activeCount: snapshot.activeCount)
      }
      await refreshSessionAndDeck()
    }
  }

  func updateBaseURL(_ raw: String) {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let url = URL(string: trimmed), url.scheme != nil else { return }
    apiBaseURLString = trimmed
    groupStore.saveBaseURL(url)
  }

  func completeSignIn(token: String) async {
    let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }

    isSigningIn = true
    errorMessage = nil
    defer { isSigningIn = false }

    do {
      let verifiedSession = try await apiClient.fetchSession(token: trimmed)
      KeychainTokenStore.save(token: trimmed)
      self.token = trimmed
      self.session = verifiedSession
      self.isAuthenticated = true
      await refreshDailyDeck()
    } catch {
      self.errorMessage = error.localizedDescription
    }
  }

  func signOut() {
    KeychainTokenStore.clear()
    groupStore.clearSnapshot()
    NotificationScheduler.cancelDailyReminder()
    token = nil
    session = nil
    isAuthenticated = false
    dailyCards = []
    dailyMeta = DailyDeckMeta()
    libraryCards = []
    reloadWidgets()
  }

  func refreshSessionAndDeck() async {
    guard let token else { return }
    do {
      session = try await apiClient.fetchSession(token: token)
      await refreshDailyDeck()
    } catch let error as TypoAPIError where error == .unauthorized {
      signOut()
      errorMessage = error.errorDescription
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func refreshDailyDeck() async {
    guard let token else { return }

    isLoadingDeck = true
    defer { isLoadingDeck = false }

    do {
      let response = try await apiClient.fetchDailyDeck(token: token, limit: 5)
      dailyCards = response.cards
      dailyMeta = response.meta
      errorMessage = nil
      persistWidgetSnapshot(cards: response.cards, activeCount: response.meta.activeCount)
      await syncReminderSchedule()
    } catch let error as TypoAPIError where error == .unauthorized {
      signOut()
      errorMessage = error.errorDescription
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func submitReview(card: ReviewCard, decision: ReviewDecision) async {
    guard let token else { return }
    do {
      _ = try await apiClient.reviewCard(token: token, id: card.id, decision: decision)
      dailyCards.removeAll { $0.id == card.id }
      await refreshDailyDeck()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func loadLibrary(status: CardStatus, category: CardCategory?) async {
    guard let token else { return }
    isLoadingLibrary = true
    defer { isLoadingLibrary = false }

    do {
      libraryCards = try await apiClient.fetchCards(token: token, status: status, category: category)
      errorMessage = nil
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func deleteCard(_ card: ReviewCard) async {
    guard let token else { return }
    do {
      try await apiClient.deleteCard(token: token, id: card.id)
      libraryCards.removeAll { $0.id == card.id }
      dailyCards.removeAll { $0.id == card.id }
      await refreshDailyDeck()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func distillPendingHistory() async {
    guard let token else { return }
    isDistilling = true
    defer { isDistilling = false }

    do {
      let result = try await apiClient.distillPending(token: token, batchSize: 40)
      statusBanner = "已扫描 \(result.processedCompletions) 条记录，提炼出 \(result.cards.count) 张卡片"
      await refreshDailyDeck()
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func refineAndDistill(text: String, promptKey: String = "/default") async throws -> RefineDistillResponse {
    guard let token else { throw TypoAPIError.unauthorized }
    let response = try await apiClient.refineAndDistill(token: token, text: text, promptKey: promptKey)
    if !response.cards.isEmpty {
      await refreshDailyDeck()
    }
    return response
  }

  func syncReminderSchedule() async {
    if reminderEnabled {
      let granted = await NotificationScheduler.requestAuthorization()
      if granted {
        await NotificationScheduler.scheduleDailyReminder(
          hour: reminderHour,
          minute: reminderMinute,
          activeCount: max(dailyMeta.activeCount, dailyCards.count)
        )
      }
    } else {
      NotificationScheduler.cancelDailyReminder()
    }
  }

  private func persistWidgetSnapshot(cards: [ReviewCard], activeCount: Int) {
    let snapshot = WidgetDeckSnapshot(cards: cards, activeCount: activeCount, updatedAt: Date())
    groupStore.saveSnapshot(snapshot)
    reloadWidgets()
  }

  private func reloadWidgets() {
    #if canImport(WidgetKit)
    WidgetCenter.shared.reloadAllTimelines()
    #endif
  }
}

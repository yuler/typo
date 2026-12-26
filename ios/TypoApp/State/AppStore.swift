import Foundation
import SwiftUI
import TypoCore
#if canImport(WidgetKit)
import WidgetKit
#endif

@MainActor
final class AppStore: ObservableObject {
  @Published var isAuthenticated = false
  @Published var isDemoMode = false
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

  func bootstrap() async {
    if let savedToken = KeychainTokenStore.load(), !savedToken.isEmpty {
      self.token = savedToken
      self.isAuthenticated = true
      await refreshSessionAndDeck()
    } else if let snapshot = groupStore.loadSnapshot() {
      self.dailyCards = snapshot.cards
      self.dailyMeta = DailyDeckMeta(activeCount: snapshot.activeCount)
    }
  }

  func updateBaseURL(_ raw: String) {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let url = URL(string: trimmed), url.scheme != nil else { return }
    apiBaseURLString = trimmed
    groupStore.saveBaseURL(url)
  }

  func enterDemoMode() {
    isDemoMode = true
    isAuthenticated = false
    dailyCards = SampleCards.starter
    dailyMeta = DailyDeckMeta(activeCount: SampleCards.starter.count)
    libraryCards = SampleCards.starter
    persistWidgetSnapshot(cards: dailyCards, activeCount: dailyCards.count)
  }

  func completeSignIn(token: String) async {
    KeychainTokenStore.save(token: token)
    self.token = token
    self.isDemoMode = false
    self.isAuthenticated = true
    self.errorMessage = nil
    await refreshSessionAndDeck()
  }

  func signOut() {
    KeychainTokenStore.clear()
    groupStore.clearSnapshot()
    NotificationScheduler.cancelDailyReminder()
    token = nil
    session = nil
    isAuthenticated = false
    isDemoMode = false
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
    if isDemoMode { return }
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
    if isDemoMode {
      dailyCards.removeAll { $0.id == card.id }
      dailyMeta = DailyDeckMeta(
        activeCount: dailyCards.count,
        masteredCount: decision == .master ? dailyMeta.masteredCount + 1 : dailyMeta.masteredCount,
        reviewedTodayCount: dailyMeta.reviewedTodayCount + 1
      )
      persistWidgetSnapshot(cards: dailyCards, activeCount: dailyCards.count)
      return
    }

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
    if isDemoMode {
      libraryCards = SampleCards.starter.filter { card in
        card.status == status && (category == nil || card.category == category)
      }
      return
    }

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
    if isDemoMode {
      libraryCards.removeAll { $0.id == card.id }
      dailyCards.removeAll { $0.id == card.id }
      return
    }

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
    if isDemoMode {
      return RefineDistillResponse(
        refinedText: text.trimmingCharacters(in: .whitespacesAndNewlines),
        completionId: "demo-completion",
        cards: Array(SampleCards.starter.prefix(1))
      )
    }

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

import Foundation
import Observation
import TypoKit

/// Past refinements. Signed in, pages come from `GET /api/v1/completions`; signed out, the last
/// `HistoryQuery.localLimit` entries are kept on this Mac.
@MainActor
@Observable
final class HistoryStore {
  private(set) var entries: [HistoryEntry] = []
  private(set) var hasMore = false
  private(set) var isLoading = false
  private(set) var error: String?
  /// All-time count from `/api/v1/stats` when signed in.
  private(set) var totalCount = 0

  /// The entry History shows; set by the menu bar before opening the window.
  var selectedID: HistoryEntry.ID?

  @ObservationIgnored private let api: TypoAPI
  @ObservationIgnored private let account: Account
  @ObservationIgnored private let localFile = JSONFile<[HistoryEntry]>(AppEnvironment.supportDirectory.appendingPathComponent("history.json"))
  @ObservationIgnored private var nextPage = 1

  var todayCount: Int { HistoryQuery.countToday(entries) }

  init(api: TypoAPI, account: Account) {
    self.api = api
    self.account = account
    loadLocal()
  }

  /// Reloads from the first page (or the local file).
  func reload() async {
    guard let token = account.token else {
      loadLocal()
      return
    }
    nextPage = 1
    await loadPage(token: token, replacing: true)
    if let stats = try? await api.stats(token: token) {
      totalCount = stats.completions
    }
  }

  func loadMore() async {
    guard let token = account.token, hasMore, !isLoading else { return }
    await loadPage(token: token, replacing: false)
  }

  /// Records a refinement made on this Mac. Signed in, the server stores it too; it shows here right away.
  func record(_ entry: HistoryEntry) {
    entries = HistoryQuery.prepend(entry, to: entries, limit: account.isSignedIn ? .max : HistoryQuery.localLimit)
    totalCount += 1
    if !account.isSignedIn { saveLocal() }
  }

  func delete(_ entry: HistoryEntry) async {
    if let token = account.token {
      do {
        try await api.deleteCompletion(id: entry.id, token: token)
      }
      catch APIError.server(status: 404, _) {
        // Not persisted on the server yet, or already gone.
      }
      catch {
        fail(error)
        return
      }
    }
    entries.removeAll { $0.id == entry.id }
    totalCount = max(0, totalCount - 1)
    if selectedID == entry.id { selectedID = entries.first?.id }
    if !account.isSignedIn { saveLocal() }
  }

  private func loadPage(token: String, replacing: Bool) async {
    isLoading = true
    defer { isLoading = false }
    do {
      let page = try await api.completions(page: nextPage, token: token)
      entries = replacing ? page : entries + page.filter { new in !entries.contains { $0.id == new.id } }
      hasMore = !page.isEmpty
      nextPage += 1
      error = nil
    }
    catch {
      fail(error)
    }
  }

  private func loadLocal() {
    entries = localFile.load() ?? []
    totalCount = entries.count
    hasMore = false
  }

  private func saveLocal() {
    do {
      try localFile.save(entries)
    }
    catch {
      Log.error("Saving history failed: \(error.localizedDescription)")
    }
  }

  private func fail(_ error: Error) {
    Log.error("History failed: \(error)")
    if case APIError.unauthorized = error { account.handleUnauthorized() }
    self.error = ErrorText.describe(error)
  }
}

import Foundation
import Observation
import TypoKit

/// Past refinements via `typo history`. Empty when signed out (CLI has no local history).
@MainActor
@Observable
final class HistoryStore {
  private(set) var entries: [HistoryEntry] = []
  private(set) var hasMore = false
  private(set) var isLoading = false
  private(set) var error: String?
  private(set) var totalCount = 0

  var selectedID: HistoryEntry.ID?

  @ObservationIgnored private let cli: CliEngine
  @ObservationIgnored private let account: Account
  @ObservationIgnored private var nextPage = 1

  var todayCount: Int { HistoryQuery.countToday(entries) }

  init(cli: CliEngine, account: Account) {
    self.cli = cli
    self.account = account
  }

  func reload() async {
    guard account.isSignedIn else {
      entries = []
      totalCount = 0
      hasMore = false
      error = nil
      return
    }
    nextPage = 1
    await loadPage(replacing: true)
  }

  func loadMore() async {
    guard account.isSignedIn, hasMore, !isLoading else { return }
    await loadPage(replacing: false)
  }

  func delete(_ entry: HistoryEntry) async {
    guard account.isSignedIn else { return }
    do {
      try await cli.historyDelete(id: entry.id)
      entries.removeAll { $0.id == entry.id }
      totalCount = max(0, totalCount - 1)
      if selectedID == entry.id { selectedID = entries.first?.id }
    }
    catch let error as CliError where error.isUnauthorized {
      account.handleUnauthorized()
      fail(error)
    }
    catch {
      fail(error)
    }
  }

  private func loadPage(replacing: Bool) async {
    isLoading = true
    defer { isLoading = false }
    do {
      let page = try await cli.historyList(page: nextPage)
      entries = replacing
        ? page.completions
        : entries + page.completions.filter { new in !entries.contains { $0.id == new.id } }
      hasMore = page.nextPage != nil
      if let total = page.totalCount {
        totalCount = total
      }
      else if replacing {
        totalCount = entries.count
      }
      if let next = page.nextPage {
        nextPage = Int(next)
      }
      else {
        hasMore = false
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

  private func fail(_ error: Error) {
    Log.error("History failed: \(error)")
    self.error = ErrorText.describe(error)
  }
}

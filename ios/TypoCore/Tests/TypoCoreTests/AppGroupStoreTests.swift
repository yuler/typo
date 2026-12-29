import Foundation
import XCTest
@testable import TypoCore

final class AppGroupStoreTests: XCTestCase {
  func testSavesAndLoadsWidgetDeckSnapshot() {
    let suite = "cc.yuler.typo.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    let store = AppGroupStore(userDefaults: defaults)
    let snapshot = WidgetDeckSnapshot(cards: SampleCards.starter, activeCount: 3)

    store.saveSnapshot(snapshot)
    let loaded = store.loadSnapshot()

    XCTAssertEqual(loaded?.cards.count, 3)
    XCTAssertEqual(loaded?.activeCount, 3)
    XCTAssertEqual(loaded?.cards.first?.id, "sample-1")

    store.clearSnapshot()
    XCTAssertNil(store.loadSnapshot())
  }
}

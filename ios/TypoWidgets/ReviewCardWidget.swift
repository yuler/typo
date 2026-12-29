import SwiftUI
import TypoCore
import WidgetKit

struct ReviewCardEntry: TimelineEntry {
  let date: Date
  let card: ReviewCard?
  let activeCount: Int
}

struct ReviewCardProvider: TimelineProvider {
  private let groupStore = AppGroupStore()

  func placeholder(in context: Context) -> ReviewCardEntry {
    ReviewCardEntry(date: Date(), card: SampleCards.starter.first, activeCount: SampleCards.starter.count)
  }

  func getSnapshot(in context: Context, completion: @escaping (ReviewCardEntry) -> Void) {
    let snapshot = groupStore.loadSnapshot()
    let card = snapshot?.cards.first ?? SampleCards.starter.first
    let count = snapshot?.activeCount ?? SampleCards.starter.count
    completion(ReviewCardEntry(date: Date(), card: card, activeCount: count))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<ReviewCardEntry>) -> Void) {
    let now = Date()
    let snapshot = groupStore.loadSnapshot()
    let cards = snapshot?.cards ?? []
    let activeCount = snapshot?.activeCount ?? 0

    let entries: [ReviewCardEntry]
    if cards.isEmpty {
      entries = [ReviewCardEntry(date: now, card: nil, activeCount: 0)]
    } else {
      entries = cards.enumerated().map { index, card in
        let entryDate = Calendar.current.date(byAdding: .hour, value: index, to: now) ?? now
        return ReviewCardEntry(date: entryDate, card: card, activeCount: activeCount)
      }
    }

    let refreshDate = Calendar.current.date(byAdding: .hour, value: max(cards.count, 1), to: now) ?? now.addingTimeInterval(3600)
    completion(Timeline(entries: entries, policy: .after(refreshDate)))
  }
}

struct ReviewCardWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: ReviewCardEntry

  var body: some View {
    Group {
      switch family {
      case .accessoryInline:
        inlineView
      case .accessoryRectangular:
        rectangularLockScreenView
      case .systemSmall:
        smallHomeView
      default:
        mediumHomeView
      }
    }
    .containerBackground(.fill.tertiary, for: .widget)
  }

  private var inlineView: some View {
    if let card = entry.card {
      Text(card.displaySnippet)
    } else {
      Text("Typo · 今日复盘已完成")
    }
  }

  private var rectangularLockScreenView: some View {
    VStack(alignment: .leading, spacing: 2) {
      if let card = entry.card {
        HStack(spacing: 4) {
          Text(card.category.shortLabel)
            .font(.caption2.weight(.bold))
          if card.occurrencesCount > 1 {
            Text("×\(card.occurrencesCount)")
              .font(.caption2.monospacedDigit())
          }
        }
        .foregroundStyle(.secondary)

        Text(card.displaySnippet)
          .font(.caption.weight(.semibold))
          .lineLimit(2)
      } else {
        Text("Typo")
          .font(.caption2.weight(.bold))
          .foregroundStyle(.secondary)
        Text("今日复盘已完成")
          .font(.caption.weight(.medium))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var smallHomeView: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(entry.card?.category.shortLabel ?? "Typo")
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.secondary)
        Spacer()
        if let count = entry.card?.occurrencesCount, count > 1 {
          Text("×\(count)")
            .font(.caption2.monospacedDigit().weight(.bold))
            .foregroundStyle(.red)
        }
      }

      if let card = entry.card {
        Text(card.front)
          .font(.caption.weight(.medium))
          .foregroundStyle(.secondary)
          .lineLimit(2)
        Text(card.back)
          .font(.subheadline.weight(.bold))
          .lineLimit(3)
      } else {
        Spacer()
        Text("今日复盘已完成")
          .font(.subheadline.weight(.semibold))
      }

      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private var mediumHomeView: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text(entry.card?.category.displayName ?? "Typo 今日复盘")
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)
        Spacer()
        if entry.activeCount > 0 {
          Text("待复习 \(entry.activeCount)")
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
      }

      if let card = entry.card {
        Text(card.front)
          .font(.subheadline.weight(.medium))
          .foregroundStyle(.secondary)
          .lineLimit(2)

        Text(card.back)
          .font(.headline.weight(.bold))
          .lineLimit(2)

        if let explanation = card.explanation, !explanation.isEmpty {
          Text(explanation)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(2)
        }
      } else {
        Spacer()
        Text("今日复盘已完成，保持好状态。")
          .font(.subheadline.weight(.medium))
      }

      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

struct ReviewCardWidget: Widget {
  let kind = "ReviewCardWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: ReviewCardProvider()) { entry in
      ReviewCardWidgetView(entry: entry)
    }
    .configurationDisplayName("Typo 错题卡")
    .description("在锁屏或桌面被动轮播你最近的真实英文错题与地道表达。")
    .supportedFamilies([.accessoryInline, .accessoryRectangular, .systemSmall, .systemMedium])
  }
}

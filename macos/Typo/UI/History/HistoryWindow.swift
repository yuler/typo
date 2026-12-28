import SwiftUI
import TypoKit

/// A reading window: the selected refinement side by side with its original, and a filmstrip of the rest.
struct HistoryWindow: View {
  @Environment(AppModel.self) private var model
  @State private var search = ""
  @State private var range: HistoryRange = .all
  @State private var confirmingDelete: HistoryEntry?

  private var history: HistoryStore { model.history }

  private var filtered: [HistoryEntry] {
    HistoryQuery.filter(history.entries, range: range, search: search)
  }

  var body: some View {
    let filtered = filtered
    let selected = filtered.first { $0.id == history.selectedID } ?? filtered.first

    VStack(spacing: 0) {
      if let error = history.error {
        ErrorBanner(message: error) { Task { await history.reload() } }
      }
      if history.entries.isEmpty {
        if history.isLoading {
          ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        else {
          ContentUnavailableView {
            Label("No history yet", systemImage: "clock.arrow.circlepath")
          } description: {
            Text("Select text in any app and press ⇧⌘X. Refinements show up here.")
          }
        }
      }
      else if let selected {
        MetaBar(entry: selected, onDelete: { confirmingDelete = selected })
        Divider()
        CompareView(entry: selected)
        Filmstrip(days: HistoryQuery.group(filtered), selectedID: selected.id, hasMore: history.hasMore) { id in
          history.selectedID = id
        } loadMore: {
          Task { await history.loadMore() }
        }
      }
      else {
        ContentUnavailableView.search(text: search)
      }
    }
    .frame(minWidth: 720, minHeight: 460)
    .toolbar {
      ToolbarItem(placement: .principal) {
        SearchField(text: $search)
      }
      ToolbarItem(placement: .primaryAction) {
        Picker("Range", selection: $range) {
          Text("All").tag(HistoryRange.all)
          Text("Today").tag(HistoryRange.today)
          Text("Week").tag(HistoryRange.week)
          Text("Month").tag(HistoryRange.month)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
      }
    }
    .confirmationDialog("Delete this refinement?", isPresented: Binding(get: { confirmingDelete != nil }, set: { if !$0 { confirmingDelete = nil } }), presenting: confirmingDelete) { entry in
      Button("Delete", role: .destructive) { Task { await history.delete(entry) } }
    } message: { _ in
      Text("It is removed from this Mac and from Typo Cloud.")
    }
    .task { await history.reload() }
  }
}

// MARK: Toolbar

private struct SearchField: View {
  @Binding var text: String

  var body: some View {
    HStack(spacing: 6) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
      TextField("Search", text: $text)
        .textFieldStyle(.plain)
      if !text.isEmpty {
        Button { text = "" } label: { Image(systemName: "xmark.circle.fill") }
          .buttonStyle(.plain)
          .foregroundStyle(.tertiary)
      }
    }
    .font(.system(size: 12.5))
    .padding(.horizontal, 8)
    .frame(width: 260, height: 26)
    .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
  }
}

// MARK: Detail

private struct MetaBar: View {
  let entry: HistoryEntry
  let onDelete: () -> Void
  @State private var copied = false

  var body: some View {
    HStack(spacing: 10) {
      PromptKeyTag(key: entry.promptKey)
      Text(verbatim: [DayText.label(for: entry.createdAt), entry.providerLabel, entry.durationLabel].compactMap { $0 }.joined(separator: " · "))
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
      Spacer()
      Button {
        TextBridge.copyToClipboard(entry.output ?? "")
        copied = true
        Task {
          try? await Task.sleep(for: .seconds(1.2))
          copied = false
        }
      } label: {
        Label(copied ? LocalizedStringKey("Copied") : LocalizedStringKey("Copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
          .frame(minWidth: 60)
      }
      .buttonStyle(.borderedProminent)
      .disabled(entry.output == nil)
      Button(role: .destructive, action: onDelete) {
        Label("Delete", systemImage: "trash").frame(minWidth: 60)
      }
    }
    .controlSize(.small)
    .padding(.horizontal, 24)
    .padding(.vertical, 12)
  }
}

private struct CompareView: View {
  let entry: HistoryEntry

  var body: some View {
    let diff = TextDiff.compare(entry.input, entry.output ?? "")
    HStack(spacing: 0) {
      Side(caption: "Original", text: Self.attributed(diff.original))
      Divider()
      Side(caption: "Polished", text: Self.attributed(diff.refined))
        .background(Color.accentColor.opacity(0.05))
    }
    .frame(maxHeight: .infinity)
  }

  private struct Side: View {
    let caption: LocalizedStringKey
    let text: AttributedString

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: 8) {
          Caption(caption)
          Text(text)
            .font(.system(size: 13.5))
            .lineSpacing(4)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  static func attributed(_ segments: [TextDiff.Segment]) -> AttributedString {
    var result = AttributedString()
    for segment in segments {
      var part = AttributedString(segment.text)
      switch segment.kind {
      case .same:
        break
      case .removed:
        part.foregroundColor = Color.secondary
        part.strikethroughStyle = Text.LineStyle.single
        part.backgroundColor = Color.red.opacity(0.1)
      case .inserted:
        part.backgroundColor = Color.accentColor.opacity(0.2)
      }
      result += part
    }
    return result
  }
}

// MARK: Filmstrip

private struct Filmstrip: View {
  let days: [HistoryDay]
  let selectedID: HistoryEntry.ID
  let hasMore: Bool
  let select: (HistoryEntry.ID) -> Void
  let loadMore: () -> Void

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView(.horizontal, showsIndicators: false) {
        LazyHStack(spacing: 8) {
          ForEach(days) { day in
            Text(verbatim: DayText.caption(for: day.label))
              .font(.system(size: 9.5, weight: .semibold))
              .kerning(0.6)
              .foregroundStyle(.secondary)
              .fixedSize()
              .rotationEffect(.degrees(-90))
              .frame(width: 14)
            ForEach(day.entries) { entry in
              FilmCard(entry: entry, isSelected: entry.id == selectedID)
                .id(entry.id)
                .onTapGesture { select(entry.id) }
            }
          }
          if hasMore {
            Button(action: loadMore) {
              Text("← older")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 104, height: 70)
            }
            .buttonStyle(.plain)
            .onAppear(perform: loadMore)
          }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
      }
      .frame(height: 92)
      .background(.bar)
      .overlay(alignment: .top) { Divider() }
      .onChange(of: selectedID) { _, id in
        withAnimation(.snappy) { proxy.scrollTo(id, anchor: .center) }
      }
    }
  }
}

private struct FilmCard: View {
  let entry: HistoryEntry
  let isSelected: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        PromptKeyTag(key: entry.promptKey)
        Spacer(minLength: 0)
        Text(verbatim: entry.createdAt.shortTime)
          .font(.system(size: 9.5))
          .monospacedDigit()
          .foregroundStyle(.secondary)
      }
      Text(verbatim: (entry.output ?? entry.input).replacingOccurrences(of: "\n", with: " "))
        .font(.system(size: 10.5))
        .lineLimit(2)
        .foregroundStyle(.primary.opacity(0.85))
      Spacer(minLength: 0)
    }
    .padding(8)
    .frame(width: 104, height: 70, alignment: .topLeading)
    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .strokeBorder(isSelected ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: isSelected ? 1.5 : 0.5)
    )
    .contentShape(Rectangle())
  }
}

// MARK: Shared

enum DayText {
  /// "Today 14:51", "Yesterday 09:02" or "Dec 3, 14:51".
  static func label(for date: Date) -> String {
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return String(localized: "Today \(date.shortTime)") }
    if calendar.isDateInYesterday(date) { return String(localized: "Yesterday \(date.shortTime)") }
    return date.formatted(.dateTime.month(.abbreviated).day().hour().minute())
  }

  /// "TODAY", "YESTERDAY" or "DEC 3".
  static func caption(for label: HistoryDay.Label) -> String {
    switch label {
    case .today: String(localized: "Today").uppercased()
    case .yesterday: String(localized: "Yesterday").uppercased()
    case let .date(day): day.formatted(.dateTime.month(.abbreviated).day()).uppercased()
    }
  }
}

struct ErrorBanner: View {
  let message: String
  let retry: () -> Void

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
      Text(verbatim: message).font(.system(size: 12))
      Spacer()
      Button("Retry", action: retry).controlSize(.small)
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 8)
    .background(Color.orange.opacity(0.1))
  }
}

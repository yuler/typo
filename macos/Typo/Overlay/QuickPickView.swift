import SwiftUI
import TypoKit

/// The floating prompt menu shown next to the selection.
struct QuickPickView: View {
  let state: QuickPickState
  let controller: QuickPickController

  @FocusState private var queryFocused: Bool

  var body: some View {
    VStack(spacing: 0) {
      if state.placement == .above { Spacer(minLength: 0) }
      card
      if state.placement == .below { Spacer(minLength: 0) }
    }
    .padding(12)
    .frame(width: QuickPickController.panelSize.width, height: QuickPickController.panelSize.height)
  }

  private static let rowHeight: CGFloat = 31
  private static let rowSpacing: CGFloat = 2
  private static let maxListHeight: CGFloat = 268

  private var card: some View {
    let cardShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    return VStack(spacing: 0) {
      header
      Divider().opacity(0.45)
      switch state.stage {
      case .picking:
        list
      case let .running(label):
        running(label)
      case let .result(text):
        result(text)
      case let .failed(message):
        failure(message)
      }
    }
    .frame(maxWidth: .infinity)
    .liquidGlassSurface(in: cardShape)
    .overlay(cardShape.strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
    .animation(.snappy(duration: 0.2), value: state.stage)
  }

  private var header: some View {
    HStack(spacing: 8) {
      Text(verbatim: "›")
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(Color.accentColor)
      TextField("Type a prompt or /key…", text: Bindable(state).query)
        .textFieldStyle(.plain)
        .font(.system(size: 13))
        .focused($queryFocused)
        .disabled(state.stage != .picking)
      if let app = state.sourceAppName {
        TagView(text: String(localized: "\(app) · \(state.lineCount) lines"), style: .plain)
      }
    }
    .padding(.horizontal, 12)
    .frame(height: 38)
    .onAppear { focusQuery() }
    .onChange(of: state.openCount) { _, _ in focusQuery() }
    .onChange(of: state.stage) { _, stage in
      if stage == .picking { focusQuery() }
    }
  }

  private func focusQuery() {
    DispatchQueue.main.async {
      queryFocused = true
    }
  }

  private var list: some View {
    let rows = state.rows
    let contentHeight = rows.isEmpty
      ? 44
      : CGFloat(rows.count) * Self.rowHeight + CGFloat(max(rows.count - 1, 0)) * Self.rowSpacing

    return VStack(spacing: 0) {
      if rows.isEmpty {
        Text("No matching prompts")
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity)
          .frame(height: 44)
      }
      else {
        ScrollViewReader { proxy in
          ScrollView(.vertical, showsIndicators: contentHeight > Self.maxListHeight) {
            LazyVStack(spacing: Self.rowSpacing) {
              ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                QuickPickRow(row: row, isSelected: index == state.selection)
                  .frame(height: Self.rowHeight)
                  .id(row.id)
                  .contentShape(Rectangle())
                  .onHover { hovering in if hovering { state.selection = index } }
                  .onTapGesture { controller.run(row) }
              }
            }
          }
          .frame(height: min(contentHeight, Self.maxListHeight))
          .onChange(of: state.selection) { _, newSelection in
            guard rows.indices.contains(newSelection) else { return }
            withAnimation(.snappy(duration: 0.14)) {
              proxy.scrollTo(rows[newSelection].id)
            }
          }
        }
      }
      footer(String(localized: "↑↓ choose · ↵ run · esc close"))
    }
    .padding(6)
  }

  private func running(_ label: String) -> some View {
    HStack(spacing: 10) {
      Spinner(size: 13)
      Text("Running \(label)…")
        .font(.system(size: 12, weight: .medium))
      Spacer()
    }
    .padding(.horizontal, 14)
    .frame(height: 52)
  }

  private func result(_ text: String) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      ScrollView {
        Text(text)
          .font(.system(size: 13))
          .lineSpacing(3)
          .textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(14)
      }
      .frame(maxHeight: 240)
      .fixedSize(horizontal: false, vertical: true)
      .background(Color.accentColor.opacity(0.06))
      Divider().opacity(0.6)
      HStack(spacing: 14) {
        hint("↵", String(localized: "replace"), primary: true) { controller.accept() }
        hint("⌘C", String(localized: "copy")) { controller.copyResult() }
        hint("Esc", String(localized: "discard")) { controller.close() }
        Spacer()
      }
      .padding(.horizontal, 12)
      .frame(height: 34)
    }
  }

  private func failure(_ message: String) -> some View {
    VStack(spacing: 0) {
      HStack(alignment: .top, spacing: 10) {
        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        Text(message)
          .font(.system(size: 12))
          .fixedSize(horizontal: false, vertical: true)
        Spacer()
      }
      .padding(14)
      footer(String(localized: "esc back to prompts"))
    }
  }

  private func hint(_ key: String, _ label: String, primary: Bool = false, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 4) {
        Text(verbatim: key).font(.system(size: 11, weight: .semibold, design: .rounded))
        Text(label).font(.system(size: 11))
      }
      .foregroundStyle(primary ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
    }
    .buttonStyle(.plain)
  }

  private func footer(_ text: String) -> some View {
    Text(text)
      .font(.system(size: 10.5))
      .foregroundStyle(.tertiary)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 10)
      .padding(.top, 6)
      .padding(.bottom, 2)
  }
}

private struct QuickPickRow: View {
  let row: QuickPickState.Row
  let isSelected: Bool

  var body: some View {
    HStack(spacing: 8) {
      leading
      Text(summary)
        .font(.system(size: 12, weight: isCustom ? .medium : .regular))
        .foregroundStyle(isCustom ? .primary : .secondary)
        .lineLimit(1)
        .truncationMode(.tail)
      Spacer(minLength: 4)
      if let aliases {
        Text(verbatim: aliases)
          .font(.system(size: 10.5, design: .monospaced))
          .foregroundStyle(.tertiary)
          .lineLimit(1)
      }
      if isSelected {
        Text(verbatim: "↵")
          .font(.system(size: 11, weight: .semibold))
          .foregroundStyle(.secondary)
      }
    }
    .padding(.horizontal, 8)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .fill(isSelected ? Color.accentColor.opacity(0.16) : .clear)
    )
  }

  private var isCustom: Bool {
    if case .custom = row { return true }
    return false
  }

  @ViewBuilder
  private var leading: some View {
    switch row {
    case .defaultPrompt:
      TagView(text: "default", style: .plain)
    case let .slash(prompt):
      TagView(text: prompt.key)
    case .custom:
      TagView(text: "›", style: .plain)
    }
  }

  private var summary: String {
    switch row {
    case .defaultPrompt: String(localized: "Default prompt")
    case let .slash(prompt): prompt.summary
    case let .custom(text): String(localized: "Run “\(text)” as a prompt")
    }
  }

  private var aliases: String? {
    guard case let .slash(prompt) = row, !prompt.aliases.isEmpty else { return nil }
    return prompt.aliases.joined(separator: ", ")
  }
}

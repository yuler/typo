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

  private var card: some View {
    VStack(spacing: 0) {
      header
      Divider().opacity(0.6)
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
    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.separator.opacity(0.6), lineWidth: 0.5))
    .shadow(color: .black.opacity(0.22), radius: 24, y: 12)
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
    .frame(height: 40)
    .onAppear { queryFocused = true }
    .onChange(of: state.stage) { _, stage in
      if stage == .picking { queryFocused = true }
    }
  }

  private var list: some View {
    VStack(spacing: 2) {
      let rows = state.rows
      if rows.isEmpty {
        Text("No matching prompts")
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, minHeight: 44)
      }
      ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
        QuickPickRow(row: row, isSelected: index == state.selection)
          .contentShape(Rectangle())
          .onHover { hovering in if hovering { state.selection = index } }
          .onTapGesture { controller.run(row) }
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
        hint("Tab", String(localized: "accept"), primary: true) { controller.accept() }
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
    HStack(spacing: 10) {
      leading
      VStack(alignment: .leading, spacing: 1) {
        Text(title).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
        if let subtitle {
          Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
        }
      }
      Spacer(minLength: 0)
      if isSelected {
        Text(verbatim: "↵").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
      }
    }
    .padding(.horizontal, 8)
    .padding(.vertical, 6)
    .background(
      RoundedRectangle(cornerRadius: 8, style: .continuous)
        .fill(isSelected ? Color.accentColor.opacity(0.16) : .clear)
    )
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

  private var title: String {
    switch row {
    case .defaultPrompt: String(localized: "Default prompt")
    case let .slash(prompt): prompt.aliases.isEmpty ? prompt.key : "\(prompt.key)  \(prompt.aliases.joined(separator: ", "))"
    case let .custom(text): String(localized: "Run “\(text)” as a prompt")
    }
  }

  private var subtitle: String? {
    switch row {
    case .defaultPrompt: String(localized: "Uses a /key in the selection when there is one")
    case let .slash(prompt): prompt.summary
    case .custom: nil
    }
  }
}

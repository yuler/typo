import KeyboardShortcuts
import SwiftUI
import TypoKit

/// A small pill: accent-outlined for prompt keys, neutral for metadata.
struct TagView: View {
  enum Style { case accent, plain, success }

  let text: String
  var style: Style = .accent

  var body: some View {
    Text(verbatim: text)
      .font(.system(size: 10.5, weight: style == .plain ? .medium : .semibold))
      .lineLimit(1)
      .padding(.horizontal, 7)
      .frame(height: 19)
      .foregroundStyle(foreground)
      .background(background, in: Capsule())
      .overlay {
        switch style {
        case .accent:
          Capsule().strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 0.75)
        case .plain:
          Capsule().strokeBorder(.separator, lineWidth: 0.5)
        case .success:
          EmptyView()
        }
      }
      .fixedSize()
  }

  private var foreground: Color {
    switch style {
    case .accent: .accentColor
    case .plain: .primary
    case .success: .green
    }
  }

  private var background: Color {
    switch style {
    case .accent: .clear
    case .plain: Color(nsColor: .quaternarySystemFill)
    case .success: .clear
    }
  }
}

/// A prompt key as a tag, with `/default` shown as "default".
struct PromptKeyTag: View {
  let key: String

  var body: some View {
    TagView(text: key == HistoryEntry.defaultKey ? "default" : key, style: key == HistoryEntry.defaultKey ? .plain : .accent)
  }
}

/// One physical key.
struct Keycap: View {
  let label: String

  var body: some View {
    Text(verbatim: label)
      .font(.system(size: 13, weight: .semibold, design: .rounded))
      .frame(minWidth: 26, minHeight: 26)
      .padding(.horizontal, label.count > 1 ? 6 : 0)
      .background(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(Color(nsColor: .controlBackgroundColor))
          .shadow(color: .black.opacity(0.12), radius: 0, y: 1)
      )
      .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(.separator, lineWidth: 0.5))
  }
}

/// The keys of a recorded shortcut, e.g. ⇧ ⌘ X.
struct ShortcutKeycaps: View {
  let name: KeyboardShortcuts.Name

  var body: some View {
    HStack(spacing: 4) {
      if let shortcut = KeyboardShortcuts.getShortcut(for: name) {
        ForEach(Array(Self.labels(for: shortcut).enumerated()), id: \.offset) { _, label in
          Keycap(label: label)
        }
      }
      else {
        Text("Not set").font(.system(size: 11)).foregroundStyle(.secondary)
      }
    }
  }

  /// Modifiers in the standard macOS order, then the key.
  @MainActor
  static func labels(for shortcut: KeyboardShortcuts.Shortcut) -> [String] {
    var labels: [String] = []
    let modifiers = shortcut.modifiers
    if modifiers.contains(.control) { labels.append("⌃") }
    if modifiers.contains(.option) { labels.append("⌥") }
    if modifiers.contains(.shift) { labels.append("⇧") }
    if modifiers.contains(.command) { labels.append("⌘") }
    let symbols: Set<Character> = ["⌃", "⌥", "⇧", "⌘"]
    let key = String(shortcut.description.filter { !symbols.contains($0) })
    labels.append(key.isEmpty ? "?" : key.uppercased())
    return labels
  }
}

/// The typo mark: a rounded accent square with a "T".
struct AppMark: View {
  var size: CGFloat = 26

  var body: some View {
    RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
      .fill(Color.accentColor.gradient)
      .frame(width: size, height: size)
      .overlay {
        Text(verbatim: "T")
          .font(.system(size: size * 0.55, weight: .bold, design: .rounded))
          .foregroundStyle(.white)
      }
  }
}

/// Small uppercase section caption, like "RECENT".
struct Caption: View {
  let text: LocalizedStringKey

  init(_ text: LocalizedStringKey) {
    self.text = text
  }

  var body: some View {
    Text(text)
      .textCase(.uppercase)
      .font(.system(size: 10, weight: .semibold))
      .kerning(0.6)
      .foregroundStyle(.secondary)
  }
}

extension Date {
  /// "14:58"
  var shortTime: String { formatted(date: .omitted, time: .shortened) }
}

extension View {
  /// Native Liquid Glass on macOS 26+, falling back to ultra-thin material with a subtle specular border on macOS 14–15.
  @ViewBuilder
  func liquidGlassSurface<S: InsettableShape>(in shape: S) -> some View {
    if #available(macOS 26.0, *) {
      self.glassEffect(.regular, in: shape)
    }
    else {
      self
        .background(.ultraThinMaterial, in: shape)
        .overlay(
          shape.strokeBorder(
            LinearGradient(
              colors: [.white.opacity(0.32), .white.opacity(0.08), .black.opacity(0.12)],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            ),
            lineWidth: 0.75
          )
        )
    }
  }
}

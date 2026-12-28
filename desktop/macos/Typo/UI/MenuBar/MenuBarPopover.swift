import KeyboardShortcuts
import SwiftUI
import TypoKit

/// The menu bar popover; typo has no main window, so this is its home screen.
struct MenuBarPopover: View {
  @Environment(AppModel.self) private var model
  let onOpenHistory: () -> Void
  let onOpenFlashcards: () -> Void
  let onOpenSettings: (SettingsTab?) -> Void
  let onDismiss: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      header

      if let available = model.updater.availableVersion {
        appUpdateBanner(version: available)
      }

      if model.preferences.cliAvailable && model.preferences.cliNeedsUpdate {
        cliUpdateBanner
      }

      if model.needsOnboarding {
        OnboardingCard()
      }
      else {
        shortcuts
      }

      stats

      VStack(alignment: .leading, spacing: 4) {
        Caption("Recent")
          .padding(.leading, 2)
        recent
      }

      Divider()
      footer
    }
    .padding(14)
    .frame(width: 330)
    .task {
      model.preferences.refreshLaunchAtLogin()
      await model.refreshCLI()
    }
  }

  // MARK: Sections

  private func appUpdateBanner(version: String) -> some View {
    HStack(spacing: 8) {
      Image(systemName: "arrow.down.circle.fill")
        .foregroundStyle(Color.accentColor)
      VStack(alignment: .leading, spacing: 1) {
        Text("Update available")
          .font(.system(size: 11.5, weight: .semibold))
        Text(verbatim: "v\(AppEnvironment.version) → v\(version)")
          .font(.system(size: 10.5, design: .monospaced))
          .foregroundStyle(.secondary)
      }
      Spacer()
      Button("Update") {
        onDismiss()
        model.updater.checkForUpdates()
      }
      .buttonStyle(.borderedProminent)
      .controlSize(.small)
    }
    .padding(10)
    .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.accentColor.opacity(0.25), lineWidth: 0.5))
  }

  private var cliUpdateBanner: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 8) {
        Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
          .foregroundStyle(.orange)
        VStack(alignment: .leading, spacing: 1) {
          Text("CLI update available")
            .font(.system(size: 11.5, weight: .semibold))
          if let cliVer = model.preferences.cliVersion {
            Text(verbatim: "v\(cliVer) → v\(AppEnvironment.version)")
              .font(.system(size: 10.5, design: .monospaced))
              .foregroundStyle(.secondary)
          }
        }
        Spacer()
        if case let .installing(_, progress) = model.cliInstall {
          if let progress {
            ProgressView(value: progress)
              .frame(width: 64)
          }
          else {
            Spinner(size: 12)
          }
        }
        else {
          Button("Update") {
            Task { await model.installOrUpdateCLI() }
          }
          .buttonStyle(.borderedProminent)
          .controlSize(.small)
        }
      }
      if case let .installing(status, _) = model.cliInstall {
        Text(verbatim: status)
          .font(.system(size: 10.5))
          .foregroundStyle(.secondary)
      }
      else if case let .failed(message) = model.cliInstall {
        Text(verbatim: message)
          .font(.system(size: 10.5))
          .foregroundStyle(.orange)
      }
    }
    .padding(10)
    .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.orange.opacity(0.25), lineWidth: 0.5))
  }

  private var header: some View {
    HStack(spacing: 8) {
      AppMark(size: 26)
      Text(verbatim: "typo").font(.system(size: 13, weight: .bold))
      status
      Spacer()
      ProviderMenu(onOpenSettings: { showSettings(.ai) })
    }
  }

  @ViewBuilder
  private var status: some View {
    if !model.preferences.cliAvailable {
      StatusDot(color: .orange, text: String(localized: "Needs CLI"))
    }
    else if !model.isAccessibilityTrusted {
      StatusDot(color: .orange, text: String(localized: "Needs access"))
    }
    else if model.refiner.isWorking {
      StatusDot(color: .accentColor, text: String(localized: "Working"))
    }
    else {
      StatusDot(color: .green, text: String(localized: "Ready"))
    }
  }

  private var shortcuts: some View {
    HStack {
      ShortcutTile(name: .refine, label: "refine") { showSettings(.shortcuts) }
      ShortcutTile(name: .quickPick, label: "quick pick") { showSettings(.shortcuts) }
    }
    .padding(.vertical, 12)
    .frame(maxWidth: .infinity)
    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.separator, lineWidth: 0.5))
  }

  private var stats: some View {
    HStack(spacing: 0) {
      Stat(value: model.history.totalCount.formatted(), label: "polished")
      Stat(value: model.history.todayCount.formatted(), label: "today")
      Stat(value: "\(model.prompts.slashPrompts.count)/\(SlashPrompt.maxCount)", label: "prompts")
    }
  }

  @ViewBuilder
  private var recent: some View {
    let entries = Array(model.history.entries.prefix(3))
    if entries.isEmpty {
      Text("Select text in any app and press a shortcut.")
        .font(.system(size: 11.5))
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, minHeight: 44)
    }
    else {
      ForEach(entries) { entry in
        Button {
          model.history.selectedID = entry.id
          showHistory()
        } label: {
          HStack(spacing: 8) {
            PromptKeyTag(key: entry.promptKey)
            Text(verbatim: (entry.output ?? entry.input).replacingOccurrences(of: "\n", with: " "))
              .font(.system(size: 12))
              .lineLimit(1)
              .truncationMode(.tail)
            Spacer(minLength: 4)
            Text(verbatim: entry.createdAt.shortTime)
              .font(.system(size: 11))
              .monospacedDigit()
              .foregroundStyle(.secondary)
          }
        }
        .buttonStyle(PopoverRowStyle())
      }
    }
  }

  private var footer: some View {
    HStack(spacing: 0) {
      Button {
        showHistory()
      } label: {
        FooterLabel(title: "History", shortcut: "⌘Y")
      }
      .keyboardShortcut("y", modifiers: .command)

      Button {
        showFlashcards()
      } label: {
        // No ⌘L hint: four labelled buttons with hints overflow the 330pt popover.
        FooterLabel(title: "Flashcards", shortcut: "")
      }
      .keyboardShortcut("l", modifiers: .command)

      Button {
        showSettings()
      } label: {
        FooterLabel(title: "Settings", shortcut: "⌘,")
      }
      .keyboardShortcut(",", modifiers: .command)

      Button {
        NSApp.terminate(nil)
      } label: {
        FooterLabel(title: "Quit", shortcut: "⌘Q")
      }
      .keyboardShortcut("q", modifiers: .command)
    }
    .buttonStyle(PopoverFooterStyle())
  }

  private func showHistory() {
    onDismiss()
    onOpenHistory()
  }

  private func showFlashcards() {
    onDismiss()
    onOpenFlashcards()
  }

  private func showSettings(_ tab: SettingsTab = .general) {
    onDismiss()
    onOpenSettings(tab)
  }
}

// MARK: Pieces

private struct StatusDot: View {
  let color: Color
  let text: String

  var body: some View {
    HStack(spacing: 4) {
      Circle().fill(color).frame(width: 6, height: 6)
      Text(verbatim: text).font(.system(size: 11, weight: .semibold)).foregroundStyle(color)
    }
  }
}

private struct ShortcutTile: View {
  let name: KeyboardShortcuts.Name
  let label: LocalizedStringKey
  let action: () -> Void
  @State private var hovering = false

  var body: some View {
    Button(action: action) {
      VStack(spacing: 6) {
        ShortcutKeycaps(name: name)
        Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .opacity(hovering ? 0.65 : 1)
    .onHover { hovering = $0 }
    .help("Change shortcut")
  }
}

private struct Stat: View {
  let value: String
  let label: LocalizedStringKey

  var body: some View {
    VStack(spacing: 1) {
      Text(verbatim: value)
        .font(.system(size: 17, weight: .bold, design: .rounded))
        .monospacedDigit()
        .contentTransition(.numericText())
      Text(label).font(.system(size: 10)).foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity)
  }
}

/// Quick switcher for the active AI provider.
struct ProviderMenu: View {
  @Environment(AppModel.self) private var model
  let onOpenSettings: () -> Void

  var body: some View {
    Menu {
      ForEach(AIProviderKind.allCases) { kind in
        Button {
          Task { await model.aiConfig.setProvider(kind) }
        } label: {
          if model.aiConfig.provider == kind {
            Label(kind.displayName, systemImage: "checkmark")
          }
          else {
            Text(verbatim: kind.displayName)
          }
        }
      }
      Divider()
      Button("AI settings", action: onOpenSettings)
    } label: {
      Text(verbatim: model.aiConfig.provider.displayName).font(.system(size: 11, weight: .medium))
    }
    .menuStyle(.borderlessButton)
    .menuIndicator(.visible)
    .fixedSize()
    .padding(.horizontal, 8)
    .frame(height: 22)
    .background(Color(nsColor: .quaternarySystemFill), in: Capsule())
    .overlay(Capsule().strokeBorder(.separator, lineWidth: 0.5))
  }
}

private struct FooterLabel: View {
  let title: LocalizedStringKey
  let shortcut: String

  var body: some View {
    HStack(spacing: 4) {
      Text(title)
      if !shortcut.isEmpty {
        Text(verbatim: shortcut)
          .font(.system(size: 10.5, weight: .medium, design: .rounded))
          .foregroundStyle(.tertiary)
      }
    }
    .lineLimit(1)
    .minimumScaleFactor(0.85)
  }
}

/// Full-width rows that highlight on hover, like menu items.
struct PopoverRowStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    HoverHighlight(pressed: configuration.isPressed) { configuration.label }
  }
}

private struct PopoverFooterStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    HoverHighlight(pressed: configuration.isPressed) {
      configuration.label
        .font(.system(size: 12))
        .frame(maxWidth: .infinity)
    }
  }
}

private struct HoverHighlight<Content: View>: View {
  let pressed: Bool
  @ViewBuilder let content: Content
  @State private var hovering = false

  var body: some View {
    content
      .padding(.horizontal, 8)
      .padding(.vertical, 6)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
      .background(
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(Color.primary.opacity(pressed ? 0.12 : hovering ? 0.06 : 0))
      )
      .onHover { hovering = $0 }
  }
}

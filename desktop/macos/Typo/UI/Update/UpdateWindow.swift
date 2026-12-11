import AppKit
import SwiftUI
import TypoKit

/// Native macOS update window that displays merged multi-release changelogs from `typo update --check`
/// and drives Sparkle's download, extraction, and relaunch lifecycle without an embedded WebView.
struct UpdateWindow: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    if let session = model.updater.session {
      content(session)
        .frame(width: 480)
    }
    else {
      EmptyView()
        .frame(width: 480, height: 180)
    }
  }

  @ViewBuilder
  private func content(_ session: UpdateSession) -> some View {
    switch session.phase {
    case .upToDate:
      compactStatusView(
        title: String(localized: "You're up to date."),
        subtitle: String(localized: "Typo v\(session.currentVersion) is the latest version."),
        isError: false
      )
    case let .failed(message):
      compactStatusView(
        title: String(localized: "Update Failed"),
        subtitle: message,
        isError: true
      )
    default:
      VStack(alignment: .leading, spacing: 16) {
        header(session)
        changelogSection(session)
        progressSection(session.phase)
        footer(session)
      }
      .padding(20)
    }
  }

  private func compactStatusView(title: String, subtitle: String, isError: Bool) -> some View {
    VStack(spacing: 14) {
      HStack(alignment: .top, spacing: 14) {
        AppMark(size: 44)
        VStack(alignment: .leading, spacing: 4) {
          Text(verbatim: title)
            .font(.system(size: 14, weight: .semibold))
          Text(verbatim: subtitle)
            .font(.system(size: 12))
            .foregroundStyle(isError ? .orange : .secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
      }
      HStack {
        Spacer()
        Button("OK") {
          model.updater.dismissUpdate()
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)
      }
    }
    .padding(20)
  }

  private func header(_ session: UpdateSession) -> some View {
    HStack(alignment: .center, spacing: 12) {
      AppMark(size: 44)
      VStack(alignment: .leading, spacing: 3) {
        Text(verbatim: headerTitle(for: session.phase))
          .font(.system(size: 15, weight: .semibold))
        HStack(spacing: 6) {
          Text(verbatim: "v\(session.currentVersion) → v\(session.targetVersion)")
            .font(.system(size: 12, design: .monospaced))
            .foregroundStyle(.secondary)
          if case let .loaded(result) = session.changelog, result.releases.count > 1 {
            TagView(text: String(localized: "\(result.releases.count) releases"), style: .plain)
          }
        }
      }
      Spacer(minLength: 0)
    }
  }

  private func headerTitle(for phase: UpdatePhase) -> String {
    switch phase {
    case .available:
      String(localized: "A new version of Typo is available")
    case .downloading:
      String(localized: "Downloading Update…")
    case .extracting:
      String(localized: "Preparing Update…")
    case .readyToInstall:
      String(localized: "Update Ready to Install")
    case .installing:
      String(localized: "Installing Update…")
    case .upToDate:
      String(localized: "You're up to date.")
    case .failed:
      String(localized: "Update Failed")
    }
  }

  @ViewBuilder
  private func changelogSection(_ session: UpdateSession) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Caption("What's New")
        Spacer()
        if let link = changelogExternalURL(session) {
          Button("View on GitHub") {
            NSWorkspace.shared.open(link)
          }
          .buttonStyle(.link)
          .font(.system(size: 11))
        }
      }

      Group {
        switch session.changelog {
        case .loading:
          HStack(spacing: 8) {
            Spinner(size: 13)
            Text("Loading release notes…")
              .font(.system(size: 12))
              .foregroundStyle(.secondary)
          }
          .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)

        case let .loaded(result) where !result.releases.isEmpty:
          ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
              ForEach(result.releases) { release in
                releaseBlock(release)
              }
              if result.truncated, let compareStr = result.compareURL, let compareURL = URL(string: compareStr) {
                Button("View older changes on GitHub…") {
                  NSWorkspace.shared.open(compareURL)
                }
                .buttonStyle(.link)
                .font(.system(size: 11.5))
                .padding(.top, 2)
              }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          .frame(height: 220)

        default:
          VStack(spacing: 8) {
            Text("Release notes are unavailable.")
              .font(.system(size: 12))
              .foregroundStyle(.secondary)
            Button("View Release on GitHub") {
              NSWorkspace.shared.open(session.releaseURL)
            }
            .controlSize(.small)
          }
          .frame(maxWidth: .infinity, minHeight: 140, alignment: .center)
        }
      }
      .background(Color(nsColor: .textBackgroundColor).opacity(0.6), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.separator, lineWidth: 0.5))
    }
  }

  private func releaseBlock(_ release: ReleaseNotesEntry) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(verbatim: release.tag)
          .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
        if let dateText = formatDate(release.publishedAt) {
          Text(verbatim: dateText)
            .font(.system(size: 11))
            .foregroundStyle(.tertiary)
        }
      }

      if release.changes.isEmpty {
        Text("Maintenance release.")
          .font(.system(size: 12))
          .foregroundStyle(.secondary)
      }
      else {
        VStack(alignment: .leading, spacing: 4) {
          ForEach(Array(release.changes.enumerated()), id: \.offset) { _, change in
            HStack(alignment: .top, spacing: 6) {
              Text(verbatim: "•")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
              Text(verbatim: change)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            }
          }
        }
      }
    }
  }

  @ViewBuilder
  private func progressSection(_ phase: UpdatePhase) -> some View {
    switch phase {
    case let .downloading(received, expected):
      VStack(alignment: .leading, spacing: 4) {
        if expected > 0 {
          ProgressView(value: min(Double(received) / Double(expected), 1.0))
        }
        else {
          ProgressView()
            .progressViewStyle(.linear)
        }
        Text(verbatim: downloadSubtitle(received: received, expected: expected))
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
      }

    case let .extracting(progress):
      VStack(alignment: .leading, spacing: 4) {
        if progress > 0 {
          ProgressView(value: progress)
        }
        else {
          ProgressView()
            .progressViewStyle(.linear)
        }
        Text("Extracting update…")
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
      }

    case .installing:
      HStack(spacing: 8) {
        Spinner(size: 12)
        Text("Installing update and relaunching…")
          .font(.system(size: 11.5))
          .foregroundStyle(.secondary)
      }

    default:
      EmptyView()
    }
  }

  @ViewBuilder
  private func footer(_ session: UpdateSession) -> some View {
    HStack(spacing: 8) {
      switch session.phase {
      case let .available(stage):
        Button("Skip This Version") {
          model.updater.skipUpdate()
        }
        Spacer()
        Button("Later") {
          model.updater.dismissUpdate()
        }
        .keyboardShortcut(.cancelAction)
        Button(primaryInstallLabel(stage: stage, informational: session.isInformationalOnly)) {
          model.updater.installUpdate()
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)

      case .downloading:
        Spacer()
        if session.canCancel {
          Button("Cancel") {
            model.updater.cancelUpdate()
          }
          .keyboardShortcut(.cancelAction)
        }

      case .extracting:
        Spacer()

      case .readyToInstall:
        Spacer()
        Button("Later") {
          model.updater.dismissUpdate()
        }
        .keyboardShortcut(.cancelAction)
        Button("Install and Relaunch") {
          model.updater.installUpdate()
        }
        .buttonStyle(.borderedProminent)
        .keyboardShortcut(.defaultAction)

      case let .installing(terminated):
        Spacer()
        if !terminated {
          Button("Quit and Install") {
            model.updater.retryTermination()
          }
        }

      case .upToDate, .failed:
        EmptyView()
      }
    }
  }

  private func primaryInstallLabel(stage: UpdateReadyStage, informational: Bool) -> String {
    if informational {
      return String(localized: "Learn More…")
    }
    switch stage {
    case .notDownloaded:
      return String(localized: "Install Update")
    case .downloaded, .installing:
      return String(localized: "Install and Relaunch")
    }
  }

  private func changelogExternalURL(_ session: UpdateSession) -> URL? {
    if case let .loaded(result) = session.changelog,
       let compareStr = result.compareURL,
       let compareURL = URL(string: compareStr) {
      return compareURL
    }
    return session.releaseURL
  }

  private func downloadSubtitle(received: UInt64, expected: UInt64) -> String {
    let formatter = ByteCountFormatter()
    formatter.countStyle = .file
    let got = formatter.string(fromByteCount: Int64(clamping: received))
    if expected > 0 {
      let total = formatter.string(fromByteCount: Int64(clamping: expected))
      return "\(got) / \(total)"
    }
    return got
  }

  private func formatDate(_ isoString: String?) -> String? {
    guard let isoString else { return nil }
    let parser = ISO8601DateFormatter()
    guard let date = parser.date(from: isoString) else { return nil }
    return date.formatted(date: .abbreviated, time: .omitted)
  }
}

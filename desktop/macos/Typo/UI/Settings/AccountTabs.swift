import SwiftUI
import TypoKit

struct AITab: View {
  @Environment(AppModel.self) private var model
  @State private var provider = "typo"

  var body: some View {
    SettingsForm {
      Section {
        Picker("Provider:", selection: $provider) {
          Text("Typo Cloud").tag("typo")
        }
        .fixedSize()
        LabeledContent("Model:") {
          Text("Chosen by Typo Cloud")
        }
        LabeledContent("Usage:") {
          if model.account.isSignedIn {
            Text("Signed in. Refinements are saved to your account.")
          }
          else {
            Text("Without an account: 5 refinements every 15 minutes.")
          }
        }
      }
      Section {
        LabeledContent {
          Text("Local models (Ollama) and your own API keys (DeepSeek) will come in a later version.")
            .settingsNote()
        } label: {
          EmptyView()
        }
      }
    }
  }
}

struct AccountTab: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    VStack(spacing: 16) {
      if model.account.isSignedIn {
        signedIn(model.account.identity ?? Identity(email: String(localized: "Signed in")))
      }
      else {
        signedOut
      }
    }
    .frame(maxWidth: .infinity)
    .padding(32)
  }

  private func signedIn(_ identity: Identity) -> some View {
    VStack(spacing: 14) {
      Avatar(identity: identity, size: 64)
      VStack(spacing: 2) {
        Text(verbatim: identity.name ?? identity.email).font(.system(size: 15, weight: .semibold))
        if identity.name != nil {
          Text(verbatim: identity.email).foregroundStyle(.secondary)
        }
      }
      Text("Prompts and history sync with Typo Cloud.")
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
      HStack(spacing: 10) {
        Button("Manage on the web") { NSWorkspace.shared.open(AppEnvironment.cloudURL) }
        Button("Sign out") { Task { await model.account.signOut() } }
      }
    }
  }

  private var signedOut: some View {
    VStack(spacing: 14) {
      Image(systemName: "person.crop.circle.badge.plus")
        .font(.system(size: 44, weight: .light))
        .foregroundStyle(Color.accentColor)
      Text("Sign in to Typo Cloud").font(.system(size: 15, weight: .semibold))
      Text("Keep your prompts and history in sync across devices, without the anonymous limit.")
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 360)
      SignInControls()
    }
  }
}

private struct Avatar: View {
  let identity: Identity
  let size: CGFloat

  private var initials: String {
    let source = identity.name ?? identity.email
    let words = source.split(whereSeparator: { $0 == " " || $0 == "@" || $0 == "." })
    return words.prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
  }

  var body: some View {
    Circle()
      .fill(Color.accentColor.gradient)
      .frame(width: size, height: size)
      .overlay {
        Text(verbatim: initials)
          .font(.system(size: size * 0.36, weight: .semibold, design: .rounded))
          .foregroundStyle(.white)
      }
  }
}

struct AboutTab: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    @Bindable var updater = model.updater

    VStack(spacing: 10) {
      AppMark(size: 64)
      Text(verbatim: "Typo").font(.system(size: 20, weight: .bold))
      Text("Version \(AppEnvironment.version) (\(AppEnvironment.build))")
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .textSelection(.enabled)
      Text("Refine selected text in any app.")
        .font(.system(size: 12))
        .padding(.top, 2)

      VStack(spacing: 8) {
        HStack(spacing: 8) {
          if let available = updater.availableVersion {
            Button("Update to v\(available)…") {
              updater.checkForUpdates()
            }
            .buttonStyle(.borderedProminent)
          }
          else {
            Button("Check for Updates…") {
              updater.checkForUpdates()
            }
            .disabled(updater.isChecking)
          }
          if updater.isChecking {
            Spinner(size: 12)
          }
        }

        updateStatusText

        Toggle("Automatically check for updates", isOn: $updater.automaticallyChecksForUpdates)
          .toggleStyle(.checkbox)
          .font(.system(size: 11.5))
          .disabled(!updater.isConfigured)
      }
      .padding(.top, 6)

      HStack(spacing: 10) {
        Button("Website") { NSWorkspace.shared.open(AppEnvironment.webURL) }
        Button("GitHub") { NSWorkspace.shared.open(AppEnvironment.repositoryURL) }
      }
      .padding(.top, 6)
      Text(verbatim: "© yuler")
        .font(.system(size: 10.5))
        .foregroundStyle(.tertiary)
        .padding(.top, 8)
    }
    .frame(maxWidth: .infinity)
    .padding(32)
  }

  @ViewBuilder
  private var updateStatusText: some View {
    switch model.updater.status {
    case .idle:
      EmptyView()
    case .checking:
      Text("Checking for updates…")
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    case .upToDate:
      Text("You're up to date.")
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    case let .available(version):
      Text("Typo v\(version) is available.")
        .font(.system(size: 11))
        .foregroundStyle(Color.accentColor)
    case let .unavailable(message):
      Text(verbatim: message)
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    case let .failed(message):
      Text(verbatim: message)
        .font(.system(size: 11))
        .foregroundStyle(.orange)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 360)
    }
  }
}

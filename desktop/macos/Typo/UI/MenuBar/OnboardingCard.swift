import SwiftUI

/// First-run steps: Accessibility, CLI engine, then optional Typo Cloud sign-in.
struct OnboardingCard: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Get started")
        .font(.system(size: 13, weight: .semibold))

      Step(
        number: 1,
        done: model.isAccessibilityTrusted,
        title: "Allow Accessibility access",
        detail: "Needed so the typo CLI can read the selection and paste the result. This app also uses it to place Quick Pick."
      ) {
        Button("Open System Settings") {
          model.requestAccessibility()
          Accessibility.openSystemSettings()
        }
        .controlSize(.small)
      }

      Step(
        number: 2,
        done: model.preferences.cliAvailable,
        title: "Install the typo CLI",
        detail: "The menu bar app is only the UI. Core refine, auth, and storage run in the CLI."
      ) {
        VStack(alignment: .leading, spacing: 6) {
          switch model.cliInstall {
          case let .installing(status, progress):
            HStack(spacing: 8) {
              if let progress {
                ProgressView(value: progress)
                  .frame(maxWidth: 140)
              }
              else {
                Spinner(size: 11)
              }
              Text(verbatim: status)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
          case let .failed(message):
            Text(verbatim: message)
              .font(.system(size: 11))
              .foregroundStyle(.orange)
            HStack(spacing: 8) {
              Button("Install CLI") {
                Task { await model.installOrUpdateCLI() }
              }
              .buttonStyle(.borderedProminent)
              Button("Recheck") {
                Task { await model.refreshCLI() }
              }
            }
          case .idle:
            HStack(spacing: 8) {
              Button("Install CLI") {
                Task { await model.installOrUpdateCLI() }
              }
              .buttonStyle(.borderedProminent)
              Button("Recheck") {
                Task { await model.refreshCLI() }
              }
            }
          }
        }
        .controlSize(.small)
      }

      Step(
        number: 3,
        done: model.account.isSignedIn,
        title: "Sign in to Typo Cloud",
        detail: "Sync prompts and history. Without an account you get 5 refinements every 15 minutes."
      ) {
        SignInControls(compact: true)
      }
    }
    .padding(12)
    .background(Color.accentColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.accentColor.opacity(0.25), lineWidth: 0.5))
  }
}

private struct Step<Actions: View>: View {
  let number: Int
  let done: Bool
  let title: LocalizedStringKey
  let detail: LocalizedStringKey
  @ViewBuilder let actions: Actions

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      ZStack {
        Circle().fill(done ? Color.green : Color.accentColor).frame(width: 18, height: 18)
        if done {
          Image(systemName: "checkmark").font(.system(size: 9, weight: .bold))
        }
        else {
          Text(verbatim: "\(number)").font(.system(size: 10, weight: .bold))
        }
      }
      .foregroundStyle(.white)

      VStack(alignment: .leading, spacing: 4) {
        Text(title).font(.system(size: 12, weight: .semibold))
        if !done {
          Text(detail)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
          actions.padding(.top, 2)
        }
      }
    }
  }
}

/// Sign-in buttons and the device code, shared by onboarding and Settings → Account.
struct SignInControls: View {
  @Environment(AppModel.self) private var model
  var compact = false

  var body: some View {
    switch model.account.signIn {
    case .idle, .starting:
      HStack(spacing: 8) {
        Button("Sign in") { model.account.startSignIn() }
          .buttonStyle(.borderedProminent)
          .disabled(model.account.signIn == .starting || !model.preferences.cliAvailable)
        if compact {
          Button("Not now") { model.preferences.skippedSignIn = true }
        }
      }
      .controlSize(compact ? .small : .regular)
    case let .waiting(userCode, url):
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 8) {
          Text(verbatim: userCode)
            .font(.system(size: compact ? 15 : 22, weight: .bold, design: .monospaced))
            .kerning(2)
            .textSelection(.enabled)
          Spinner(size: 11)
        }
        Text("Confirm this code in your browser.")
          .font(.system(size: 11))
          .foregroundStyle(.secondary)
        HStack(spacing: 8) {
          Button("Open browser again") { NSWorkspace.shared.open(url) }
          Button("Cancel") { model.account.cancelSignIn() }
        }
        .controlSize(compact ? .small : .regular)
      }
    case let .failed(message):
      VStack(alignment: .leading, spacing: 6) {
        Text(verbatim: message)
          .font(.system(size: 11))
          .foregroundStyle(.orange)
        Button("Try again") { model.account.startSignIn() }
          .controlSize(compact ? .small : .regular)
      }
    }
  }
}

import KeyboardShortcuts
import SwiftUI

struct ShortcutsTab: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    SettingsForm {
      Section {
        LabeledContent("Refine:") {
          VStack(alignment: .leading, spacing: 4) {
            KeyboardShortcuts.Recorder(for: .refine)
            Text("Refines the selection in place with the default prompt, or with a /key typed at its start or end.")
              .settingsNote()
          }
        }
        LabeledContent("Quick pick:") {
          VStack(alignment: .leading, spacing: 4) {
            KeyboardShortcuts.Recorder(for: .quickPick)
            Text("Opens a menu next to the selection to choose a prompt or type one.")
              .settingsNote()
          }
        }
      }

      Section {
        LabeledContent("Accessibility:") {
          VStack(alignment: .leading, spacing: 6) {
            if model.isAccessibilityTrusted {
              Label("Allowed", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
            }
            else {
              Label("Not allowed", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
              Button("Open System Settings") {
                model.requestAccessibility()
                Accessibility.openSystemSettings()
              }
            }
            Text("Grant Accessibility to both this app (Quick Pick placement) and the typo CLI binary (selection and paste). typo never reads anything else.")
              .settingsNote()
          }
        }
      }
    }
  }
}

extension Text {
  /// Secondary help text under a control.
  func settingsNote() -> some View {
    font(.system(size: 11))
      .foregroundStyle(.secondary)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: 380, alignment: .leading)
  }
}

import Foundation
import Observation
import TypoKit

/// What Quick Pick shows: the prompt list while picking, then the running state and the result.
@MainActor
@Observable
final class QuickPickState {
  enum Row: Identifiable, Equatable {
    case defaultPrompt
    case slash(SlashPrompt)
    /// The query used as a one-off instruction.
    case custom(String)

    var id: String {
      switch self {
      case .defaultPrompt: "default"
      case let .slash(prompt): prompt.id
      case let .custom(text): "custom:\(text)"
      }
    }
  }

  enum Stage: Equatable {
    case picking
    case running(String)
    case result(String)
    case failed(String)
  }

  /// Whether the panel opens below the selection (content pinned to the top) or above it.
  enum Placement { case below, above }

  var query = "" {
    didSet { selection = 0 }
  }

  var selection = 0
  var stage: Stage = .picking
  var placement: Placement = .below
  private(set) var selectedText = ""
  private(set) var sourceAppName: String?
  private(set) var prompts: [SlashPrompt] = []

  func reset(selectedText: String, sourceAppName: String?, prompts: [SlashPrompt]) {
    self.selectedText = selectedText
    self.sourceAppName = sourceAppName
    self.prompts = prompts
    query = ""
    selection = 0
    stage = .picking
  }

  var lineCount: Int {
    selectedText.split(whereSeparator: \.isNewline).count
  }

  var rows: [Row] {
    let needle = query.trimmingCharacters(in: .whitespaces)
    guard !needle.isEmpty else {
      return [.defaultPrompt] + prompts.map(Row.slash)
    }
    let matches = prompts.filter { prompt in
      prompt.triggers.contains { $0.localizedCaseInsensitiveContains(needle) }
        || prompt.value.localizedCaseInsensitiveContains(needle)
    }
    // An exact trigger runs that prompt; anything else can also run as a typed instruction.
    let exact = prompts.contains { $0.triggers.contains(needle) }
    return matches.map(Row.slash) + (exact || needle.hasPrefix("/") ? [] : [.custom(needle)])
  }

  var selectedRow: Row? {
    let rows = rows
    guard rows.indices.contains(selection) else { return rows.first }
    return rows[selection]
  }

  func move(_ delta: Int) {
    let count = rows.count
    guard count > 0 else { return }
    selection = (selection + delta + count) % count
  }
}

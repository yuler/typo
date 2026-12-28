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
  var isOpen = false
  private(set) var openCount = 0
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
    openCount += 1
  }

  var lineCount: Int {
    selectedText.split(whereSeparator: \.isNewline).count
  }

  var rows: [Row] {
    let needle = query.trimmingCharacters(in: .whitespaces)
    guard !needle.isEmpty else {
      return [.defaultPrompt] + prompts.map(Row.slash)
    }
    let bareNeedle = needle.hasPrefix("/") ? String(needle.dropFirst()) : needle
    let ranked: [(prompt: SlashPrompt, rank: Int)] = prompts.compactMap { prompt in
      guard let rank = Self.matchRank(prompt: prompt, needle: needle, bareNeedle: bareNeedle) else {
        return nil
      }
      return (prompt, rank)
    }
    .sorted { $0.rank < $1.rank }

    let exact = ranked.first?.rank == 0
    return ranked.map { Row.slash($0.prompt) } + (exact || needle.hasPrefix("/") ? [] : [.custom(needle)])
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

  private static func matchRank(prompt: SlashPrompt, needle: String, bareNeedle: String) -> Int? {
    let normalizedTriggers = prompt.triggers.map { $0.lowercased() }
    let bareTriggers = normalizedTriggers.map { $0.hasPrefix("/") ? String($0.dropFirst()) : $0 }
    let lowerNeedle = needle.lowercased()
    let lowerBare = bareNeedle.lowercased()

    if normalizedTriggers.contains(lowerNeedle) || (!lowerBare.isEmpty && bareTriggers.contains(lowerBare)) {
      return 0
    }
    if !lowerBare.isEmpty && bareTriggers.contains(where: { $0.hasPrefix(lowerBare) }) {
      return 1
    }
    if normalizedTriggers.contains(where: { $0.contains(lowerNeedle) })
      || (!lowerBare.isEmpty && bareTriggers.contains(where: { $0.contains(lowerBare) })) {
      return 2
    }
    if prompt.value.localizedCaseInsensitiveContains(needle) {
      return 3
    }
    if !lowerBare.isEmpty && bareTriggers.contains(where: { isSubsequence(lowerBare, of: $0) }) {
      return 4
    }
    return nil
  }

  private static func isSubsequence(_ pattern: String, of text: String) -> Bool {
    var index = pattern.startIndex
    for char in text where index < pattern.endIndex && char == pattern[index] {
      index = pattern.index(after: index)
    }
    return index == pattern.endIndex
  }
}

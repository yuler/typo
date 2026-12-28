import KeyboardShortcuts

extension KeyboardShortcuts.Name {
  /// Refine the selection in place with the default (or a slash) prompt.
  static let refine = Self("refine", default: .init(.x, modifiers: [.command, .shift]))
  /// Open Quick Pick next to the selection.
  static let quickPick = Self("quickPick", default: .init(.slash, modifiers: [.command, .shift]))
}

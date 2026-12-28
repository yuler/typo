import AppKit
import KeyboardShortcuts

/// Typo Dev adds ⌥ to the defaults so it can run next to prod Typo without fighting over hotkeys.
private let defaultModifiers: NSEvent.ModifierFlags = AppEnvironment.isDevVariant
  ? [.command, .shift, .option]
  : [.command, .shift]

extension KeyboardShortcuts.Name {
  /// Refine the selection in place with the default (or a slash) prompt.
  static let refine = Self("refine", default: .init(.x, modifiers: defaultModifiers))
  /// Open Quick Pick next to the selection.
  static let quickPick = Self("quickPick", default: .init(.slash, modifiers: defaultModifiers))
}

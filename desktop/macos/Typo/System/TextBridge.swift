import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Reads the selection from, and writes results back into, whatever app is frontmost.
/// Prefers the Accessibility API and falls back to synthetic ⌘C / ⌘V with the clipboard restored afterwards.
@MainActor
enum TextBridge {
  struct Capture {
    let text: String
    /// typo pressed ⌘A itself because nothing was selected.
    let selectedAll: Bool
  }

  /// Longest selection `restoreSelection` re-selects with arrow keys; one keystroke per character.
  static let maxReselectLength = 500

  /// The selected text in the frontmost app, or nil when nothing could be read.
  static func captureSelection(selectAllIfEmpty: Bool) async -> Capture? {
    await Keystroke.waitForModifierRelease()

    if let text = Accessibility.selectedText(), !text.isEmpty {
      return Capture(text: text, selectedAll: false)
    }

    let pasteboard = NSPasteboard.general
    let snapshot = PasteboardSnapshot(pasteboard)
    defer { snapshot.restore(to: pasteboard) }

    if let text = await copySelection(pasteboard), !text.isEmpty {
      return Capture(text: text, selectedAll: false)
    }
    guard selectAllIfEmpty else { return nil }
    Keystroke.press(kVK_ANSI_A, flags: .maskCommand)
    try? await Task.sleep(for: .milliseconds(80))
    return await copySelection(pasteboard).map { Capture(text: $0, selectedAll: true) }
  }

  /// Selects `capture` again in an app that dropped its selection when Quick Pick took focus (WeChat 4.x).
  /// The caret is left at one end of the lost selection, so extend backward and forward by its length.
  /// Both sides are checked with ⌘C before either is accepted.
  /// Only a single matching side is selected again; if both sides match (adjacent duplicate) or neither
  /// does, returns false. A probe whose ⌘C copied nothing formed no selection, so the plain arrow key that
  /// would collapse it is skipped: with no selection it would move the caret instead. The side that is
  /// finally selected is checked with ⌘C once more. Keys only move the caret, so a miss never edits text.
  static func restoreSelection(_ capture: Capture) async -> Bool {
    let pasteboard = NSPasteboard.general
    let snapshot = PasteboardSnapshot(pasteboard)
    defer { snapshot.restore(to: pasteboard) }

    if await copySelection(pasteboard) == capture.text { return true }
    if capture.selectedAll {
      Keystroke.press(kVK_ANSI_A, flags: .maskCommand)
      try? await Task.sleep(for: .milliseconds(80))
      return await copySelection(pasteboard) == capture.text
    }
    guard capture.text.count <= maxReselectLength else { return false }

    // Probe backward (Shift-Left) and check with Cmd-C. A nil copy means no selection was formed.
    await extendSelection(kVK_LeftArrow, by: capture.text.count)
    let backwardCopy = await copySelection(pasteboard)
    let backwardMatches = backwardCopy == capture.text
    // Collapse the backward probe back to the caret, unless it formed no selection.
    if backwardCopy != nil {
      await collapseSelection(kVK_RightArrow)
    }

    // Probe forward (Shift-Right) and check with Cmd-C.
    await extendSelection(kVK_RightArrow, by: capture.text.count)
    let forwardCopy = await copySelection(pasteboard)
    let forwardMatches = forwardCopy == capture.text

    if backwardMatches, !forwardMatches {
      // Only the backward side matched: collapse the forward probe unless it formed no selection,
      // select backward again, and verify the final selection with Cmd-C.
      if forwardCopy != nil {
        await collapseSelection(kVK_LeftArrow)
      }
      await extendSelection(kVK_LeftArrow, by: capture.text.count)
      return await copySelection(pasteboard) == capture.text
    }
    if forwardMatches, !backwardMatches {
      // Only the forward side matched, and its selection is still in place. Verify it once more.
      return await copySelection(pasteboard) == capture.text
    }
    // Both sides match (e.g. hellohello) or neither does: the original side is unknown, so fall back.
    // Collapse the forward probe unless it formed no selection.
    if forwardCopy != nil {
      await collapseSelection(kVK_LeftArrow)
    }
    return false
  }

  private static func extendSelection(_ key: Int, by count: Int) async {
    for _ in 0..<count {
      Keystroke.press(key, flags: .maskShift)
      try? await Task.sleep(for: .milliseconds(2))
    }
    try? await Task.sleep(for: .milliseconds(60))
  }

  private static func collapseSelection(_ key: Int) async {
    Keystroke.press(key, flags: [])
    try? await Task.sleep(for: .milliseconds(60))
  }

  /// Replaces the current selection with `text` by pasting it.
  /// With `keepOnClipboard`, the result stays on the clipboard instead of the previous contents.
  static func replaceSelection(with text: String, keepOnClipboard: Bool) async {
    await Keystroke.waitForModifierRelease()
    let pasteboard = NSPasteboard.general
    let snapshot = PasteboardSnapshot(pasteboard)
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
    let written = pasteboard.changeCount

    Keystroke.press(kVK_ANSI_V, flags: .maskCommand)

    guard !keepOnClipboard else { return }
    // Slow apps (Electron, browsers) read the clipboard well after the keystroke.
    try? await Task.sleep(for: .milliseconds(500))
    if pasteboard.changeCount == written {
      snapshot.restore(to: pasteboard)
    }
  }

  static func copyToClipboard(_ text: String) {
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
  }

  private static func copySelection(_ pasteboard: NSPasteboard) async -> String? {
    let before = pasteboard.changeCount
    Keystroke.press(kVK_ANSI_C, flags: .maskCommand)
    for _ in 0..<25 {
      try? await Task.sleep(for: .milliseconds(20))
      if pasteboard.changeCount != before {
        return pasteboard.string(forType: .string)
      }
    }
    return nil
  }
}

/// Every item and type on a pasteboard, so rich text, images and files survive a round trip.
struct PasteboardSnapshot {
  private let items: [[NSPasteboard.PasteboardType: Data]]

  init(_ pasteboard: NSPasteboard) {
    items = (pasteboard.pasteboardItems ?? []).map { item in
      var types: [NSPasteboard.PasteboardType: Data] = [:]
      for type in item.types {
        if let data = item.data(forType: type) { types[type] = data }
      }
      return types
    }
  }

  func restore(to pasteboard: NSPasteboard) {
    pasteboard.clearContents()
    let restored = items.map { types in
      let item = NSPasteboardItem()
      for (type, data) in types { item.setData(data, forType: type) }
      return item
    }
    if !restored.isEmpty { pasteboard.writeObjects(restored) }
  }
}

enum Keystroke {
  static func press(_ key: Int, flags: CGEventFlags) {
    let source = CGEventSource(stateID: .combinedSessionState)
    let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(key), keyDown: true)
    let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(key), keyDown: false)
    down?.flags = flags
    up?.flags = flags
    down?.post(tap: .cghidEventTap)
    up?.post(tap: .cghidEventTap)
  }

  /// The user is often still holding ⌘⇧ from the shortcut; a synthetic ⌘C would arrive as ⌘⇧C.
  static func waitForModifierRelease(timeout: Duration = .milliseconds(600)) async {
    let held: NSEvent.ModifierFlags = [.command, .shift, .option, .control]
    let deadline = ContinuousClock.now + timeout
    while !NSEvent.modifierFlags.intersection(held).isEmpty, ContinuousClock.now < deadline {
      try? await Task.sleep(for: .milliseconds(15))
    }
  }
}

import AppKit
import ApplicationServices

/// The Accessibility permission, plus reading the focused text element of other apps.
@MainActor
enum Accessibility {
  static var isTrusted: Bool { AXIsProcessTrusted() }

  /// Shows the system prompt that adds typo to Privacy & Security → Accessibility.
  static func requestTrust() {
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
    _ = AXIsProcessTrustedWithOptions(options)
  }

  static func openSystemSettings() {
    let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    NSWorkspace.shared.open(url)
  }

  static func selectedText() -> String? {
    guard let element = focusedElement() else { return nil }
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &value) == .success else { return nil }
    return value as? String
  }

  /// The selection's rectangle in Cocoa screen coordinates (origin bottom-left), when the app exposes it.
  static func selectionBounds() -> CGRect? {
    guard let element = focusedElement() else { return nil }
    var range: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &range) == .success, let range else { return nil }
    var bounds: CFTypeRef?
    guard AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString, range, &bounds) == .success,
          let bounds, CFGetTypeID(bounds) == AXValueGetTypeID() else { return nil }
    var rect = CGRect.zero
    // swiftlint:disable:next force_cast
    guard AXValueGetValue(bounds as! AXValue, .cgRect, &rect), rect.height > 0 else { return nil }

    // AX rectangles are top-left based on the primary screen.
    guard let primary = NSScreen.screens.first else { return nil }
    rect.origin.y = primary.frame.height - rect.origin.y - rect.height
    return rect
  }

  private static func focusedElement() -> AXUIElement? {
    guard isTrusted else { return nil }
    let system = AXUIElementCreateSystemWide()
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &value) == .success,
          let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    // swiftlint:disable:next force_cast
    return (value as! AXUIElement)
  }
}

import AppKit
import SwiftUI

/// A borderless, transparent panel that floats above other apps without activating typo.
/// SwiftUI draws the visible shape and shadow; transparent areas let clicks through.
final class OverlayPanel: NSPanel {
  private let acceptsKey: Bool

  init<Content: View>(size: CGSize, acceptsKey: Bool, level: NSWindow.Level, @ViewBuilder content: () -> Content) {
    self.acceptsKey = acceptsKey
    super.init(
      contentRect: CGRect(origin: .zero, size: size),
      styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
      backing: .buffered,
      defer: false
    )
    isFloatingPanel = true
    self.level = level
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    backgroundColor = .clear
    isOpaque = false
    hasShadow = false
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    animationBehavior = .none
    ignoresMouseEvents = !acceptsKey

    let hosting = NSHostingView(rootView: content())
    hosting.frame = CGRect(origin: .zero, size: size)
    hosting.autoresizingMask = [.width, .height]
    contentView = hosting
  }

  override var canBecomeKey: Bool { acceptsKey }
  override var canBecomeMain: Bool { false }
}

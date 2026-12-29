import AppKit
import SwiftUI

/// Brief non-activating HUD for hidden developer toggles.
@MainActor
enum PreviewToast {
  private static var panel: OverlayPanel?
  private static var hideTask: Task<Void, Never>?

  static func show(_ message: String) {
    hideTask?.cancel()
    panel?.orderOut(nil)
    panel = nil

    let size = CGSize(width: 260, height: 44)
    let panel = OverlayPanel(size: size, acceptsKey: false, level: .floating) {
      Text(verbatim: message)
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 16)
        .frame(height: 36)
        .liquidGlassSurface(in: Capsule())
        .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    self.panel = panel

    let mouse = NSEvent.mouseLocation
    let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
    let origin = CGPoint(
      x: screen.visibleFrame.midX - size.width / 2,
      y: screen.visibleFrame.midY - size.height / 2
    )
    panel.setFrame(CGRect(origin: origin, size: size), display: true)
    panel.orderFrontRegardless()

    hideTask = Task {
      try? await Task.sleep(for: .milliseconds(1400))
      guard !Task.isCancelled else { return }
      panel.orderOut(nil)
      if self.panel === panel { self.panel = nil }
    }
  }
}

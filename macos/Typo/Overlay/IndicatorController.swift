import AppKit
import Observation
import SwiftUI

/// Where the capsule sits: flush with the top of the screen, around the notch when there is one.
struct IndicatorGeometry: Equatable {
  /// The notch width, or 0 on displays without one.
  var notchWidth: CGFloat
  /// Height of the notch, or of the menu bar on displays without one.
  var topInset: CGFloat

  var hasNotch: Bool { notchWidth > 0 }

  static let fallback = IndicatorGeometry(notchWidth: 0, topInset: 24)

  init(notchWidth: CGFloat, topInset: CGFloat) {
    self.notchWidth = notchWidth
    self.topInset = topInset
  }

  /// Generic centered notch used only when `forceNotchPreview` is on and the display has none.
  static let previewNotch = IndicatorGeometry(notchWidth: 170, topInset: 38)

  static func hasPhysicalNotch(on screen: NSScreen) -> Bool {
    let left = screen.auxiliaryTopLeftArea?.width ?? 0
    let right = screen.auxiliaryTopRightArea?.width ?? 0
    return screen.safeAreaInsets.top > 0 && left > 0 && right > 0
  }

  static var hasAnyNotchedScreen: Bool {
    NSScreen.screens.contains(where: hasPhysicalNotch(on:))
  }

  init(screen: NSScreen, forceNotchPreview: Bool = false) {
    if Self.hasPhysicalNotch(on: screen) {
      let left = screen.auxiliaryTopLeftArea?.width ?? 0
      let right = screen.auxiliaryTopRightArea?.width ?? 0
      notchWidth = screen.frame.width - left - right
      topInset = screen.safeAreaInsets.top
    }
    else if forceNotchPreview {
      notchWidth = Self.previewNotch.notchWidth
      topInset = Self.previewNotch.topInset
    }
    else {
      notchWidth = 0
      topInset = screen.frame.maxY - screen.visibleFrame.maxY
      if topInset <= 0 { topInset = NSStatusBar.system.thickness }
    }
  }
}

@MainActor
@Observable
final class IndicatorLayout {
  var geometry = IndicatorGeometry.fallback
}

/// Keeps the status indicator panel positioned according to `Preferences.indicatorPosition`.
/// The SwiftUI view decides what to draw from `Refiner.phase` and `Preferences`.
@MainActor
final class IndicatorController {
  static let panelSize = CGSize(width: 520, height: 120)
  static let pillHeight: CGFloat = 36

  private let model: AppModel
  private let layout = IndicatorLayout()
  private var panel: OverlayPanel?
  /// Captured once when a run begins in `.cursor` mode so the pill stays put while working.
  private var cursorAnchor: CGRect?
  /// Selection anchor Quick Pick read before its panel took key focus.
  /// When that read found no bounds, this is the mouse position at the same moment.
  /// Kept after the panel closes so a later capsule still uses the original selection.
  private var quickPickCursorAnchor: CGRect?

  init(model: AppModel) {
    self.model = model
  }

  func start() {
    let panel = OverlayPanel(size: Self.panelSize, acceptsKey: false, level: .statusBar) {
      IndicatorView(
        refiner: model.refiner,
        preferences: model.preferences,
        quickPick: model.quickPick.state,
        layout: layout
      )
    }
    self.panel = panel
    reposition()
    panel.orderFrontRegardless()

    NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated {
        self?.model.preferences.refreshScreenNotch()
        self?.reposition()
      }
    }
    observePhase()
    observePreferences()
  }

  private func observePhase() {
    withObservationTracking {
      _ = model.refiner.phase
    } onChange: { [weak self] in
      Task { @MainActor in
        self?.handlePhaseChange()
        self?.observePhase()
      }
    }
  }

  private func observePreferences() {
    withObservationTracking {
      _ = model.preferences.forceNotchPreview
      _ = model.preferences.indicatorPosition
    } onChange: { [weak self] in
      Task { @MainActor in
        self?.cursorAnchor = nil
        self?.reposition()
        self?.observePreferences()
      }
    }
  }

  /// Saves the anchor Quick Pick captured before its panel became key, for `.cursor` mode.
  /// A nil `selectionBounds` falls back to the mouse position now, not to a later focus read.
  func rememberQuickPickCursorAnchor(_ selectionBounds: CGRect?) {
    if let selectionBounds {
      quickPickCursorAnchor = selectionBounds
    }
    else {
      let mouse = NSEvent.mouseLocation
      quickPickCursorAnchor = CGRect(x: mouse.x, y: mouse.y, width: 0, height: 0)
    }
  }

  /// Shortcut refine runs while the source app is focused, so it should capture its own anchor.
  /// Keep the Quick Pick anchor only while that panel is still open and holds focus.
  func dropQuickPickCursorAnchorForShortcutRefine() {
    if !model.quickPick.state.isOpen {
      quickPickCursorAnchor = nil
    }
  }

  private func handlePhaseChange() {
    if model.refiner.phase == .idle {
      cursorAnchor = nil
    }
    else if model.preferences.indicatorPosition == .cursor {
      if let quickPickCursorAnchor {
        // Do not re-read the system focused element: Quick Pick may already be key.
        cursorAnchor = quickPickCursorAnchor
      }
      else if cursorAnchor == nil {
        let mouse = NSEvent.mouseLocation
        cursorAnchor = Accessibility.selectionBounds() ?? CGRect(x: mouse.x, y: mouse.y, width: 0, height: 0)
      }
    }
    reposition()
  }

  /// Positions the panel for the active `IndicatorPosition`.
  private func reposition() {
    guard let panel else { return }
    let size = Self.panelSize
    let position = model.preferences.indicatorPosition

    switch position {
    case .top:
      let mouse = NSEvent.mouseLocation
      guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
      layout.geometry = IndicatorGeometry(screen: screen, forceNotchPreview: model.preferences.forceNotchPreview)
      let origin = CGPoint(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height)
      panel.setFrame(CGRect(origin: origin, size: size), display: true)

    case .bottom:
      let mouse = NSEvent.mouseLocation
      guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
      layout.geometry = IndicatorGeometry(screen: screen, forceNotchPreview: model.preferences.forceNotchPreview)
      let visible = screen.visibleFrame
      let origin = CGPoint(x: visible.midX - size.width / 2, y: visible.minY)
      panel.setFrame(CGRect(origin: origin, size: size), display: true)

    case .cursor:
      let mouse = NSEvent.mouseLocation
      let target = cursorAnchor ?? CGRect(x: mouse.x, y: mouse.y, width: 0, height: 0)
      guard let screen = NSScreen.screens.first(where: { $0.frame.contains(target.origin) }) ?? NSScreen.main else { return }
      layout.geometry = IndicatorGeometry(screen: screen, forceNotchPreview: model.preferences.forceNotchPreview)
      let visible = screen.visibleFrame
      let gap: CGFloat = 10
      let halfPillHeight = Self.pillHeight / 2
      let margin: CGFloat = 8
      let halfClampWidth: CGFloat = min(140, visible.width / 2)

      let minCenterX = visible.minX + halfClampWidth
      let maxCenterX = visible.maxX - halfClampWidth
      let centerX = min(max(target.midX, minCenterX), maxCenterX)

      var centerY = target.maxY + gap + halfPillHeight
      if centerY + halfPillHeight > visible.maxY - margin {
        centerY = target.minY - gap - halfPillHeight
      }
      centerY = min(max(centerY, visible.minY + halfPillHeight + margin), visible.maxY - halfPillHeight - margin)

      let origin = CGPoint(x: centerX - size.width / 2, y: centerY - size.height / 2)
      panel.setFrame(CGRect(origin: origin, size: size), display: true)
    }
  }
}

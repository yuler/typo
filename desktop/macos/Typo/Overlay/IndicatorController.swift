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

  init(screen: NSScreen, forceNotchPreview: Bool = false) {
    let left = screen.auxiliaryTopLeftArea?.width ?? 0
    let right = screen.auxiliaryTopRightArea?.width ?? 0
    if screen.safeAreaInsets.top > 0, left > 0, right > 0 {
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

/// Keeps the status capsule panel at the top center of the screen the user is working on.
/// The SwiftUI view decides what to draw from `Refiner.phase` and `Preferences.indicatorMode`.
@MainActor
final class IndicatorController {
  static let panelSize = CGSize(width: 520, height: 120)

  private let model: AppModel
  private let layout = IndicatorLayout()
  private var panel: OverlayPanel?

  init(model: AppModel) {
    self.model = model
  }

  func start() {
    let panel = OverlayPanel(size: Self.panelSize, acceptsKey: false, level: .statusBar) {
      IndicatorView(refiner: model.refiner, preferences: model.preferences, layout: layout)
    }
    self.panel = panel
    reposition()
    panel.orderFrontRegardless()

    NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.reposition() }
    }
    NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: UserDefaults.standard, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self else { return }
        self.model.preferences.refreshForceNotchPreview()
      }
    }
    observePhase()
    observeForceNotchPreview()
  }

  private func observePhase() {
    withObservationTracking {
      _ = model.refiner.phase
    } onChange: { [weak self] in
      Task { @MainActor in
        self?.reposition()
        self?.observePhase()
      }
    }
  }

  private func observeForceNotchPreview() {
    withObservationTracking {
      _ = model.preferences.forceNotchPreview
    } onChange: { [weak self] in
      Task { @MainActor in
        self?.reposition()
        self?.observeForceNotchPreview()
      }
    }
  }

  /// Moves to the screen under the mouse, which is where the user just selected text.
  private func reposition() {
    guard let panel else { return }
    let mouse = NSEvent.mouseLocation
    guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
    layout.geometry = IndicatorGeometry(screen: screen, forceNotchPreview: model.preferences.forceNotchPreview)
    let size = Self.panelSize
    let origin = CGPoint(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height)
    panel.setFrame(CGRect(origin: origin, size: size), display: true)
  }
}

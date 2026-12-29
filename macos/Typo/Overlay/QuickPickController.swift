import AppKit
import Carbon.HIToolbox
import TypoKit

/// The ⇧⌘/ flow: capture the selection, show the prompt menu next to it, refine, then paste
/// into the app that was frontmost before.
@MainActor
final class QuickPickController {
  static let panelSize = CGSize(width: 400, height: 372)
  private static let weChatBundleID = "com.tencent.xinWeChat"

  let state = QuickPickState()

  private let model: AppModel
  private var panel: OverlayPanel?
  private var keyMonitor: Any?
  private var resignObserver: Any?
  private var sourceApp: NSRunningApplication?
  private var capture: TextBridge.Capture?
  private var runTask: Task<Void, Never>?

  init(model: AppModel) {
    self.model = model
  }

  var isOpen: Bool { panel?.isVisible == true }

  func toggle() async {
    if isOpen {
      close()
      return
    }
    await open()
  }

  private func open() async {
    // Read before any early failure and before the panel is shown, while the source app is focused.
    let anchor = Accessibility.selectionBounds()
    if !model.refiner.isWorking {
      model.indicator.rememberQuickPickCursorAnchor(anchor)
    }

    guard model.preferences.cliAvailable else {
      model.refiner.fail(RefineError.needsCLI)
      return
    }
    guard Accessibility.isTrusted else {
      Accessibility.requestTrust()
      model.refiner.fail(RefineError.needsAccessibility)
      return
    }
    guard !model.refiner.isWorking else { return }

    sourceApp = NSWorkspace.shared.frontmostApplication
    guard let capture = await TextBridge.captureSelection(selectAllIfEmpty: model.preferences.autoSelectAll),
          !capture.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      model.refiner.fail(RefineError.noSelection)
      return
    }

    self.capture = capture
    state.reset(selectedText: capture.text, sourceAppName: sourceApp?.localizedName, prompts: model.prompts.slashPrompts)
    show(anchor: anchor)
  }

  // MARK: Actions

  func run(_ row: QuickPickState.Row) {
    let text = state.selectedText
    let request: (text: String, prompt: String, command: String?)
    switch row {
    case .defaultPrompt:
      // The selection may still carry its own /key.
      let resolved = model.prompts.resolve(text)
      request = (resolved.text, resolved.prompt, resolved.command)
    case let .slash(prompt):
      request = (text, prompt.value, prompt.key)
    case let .custom(instruction):
      request = (text, instruction, nil)
    }

    state.stage = .running(request.command ?? String(localized: "Polishing"))
    runTask?.cancel()
    runTask = Task { [weak self] in
      guard let self else { return }
      do {
        let output = try await model.refiner.complete(text: request.text, prompt: request.prompt, command: request.command)
        guard !Task.isCancelled else { return }
        state.stage = .result(output)
      }
      catch {
        guard !Task.isCancelled else { return }
        state.stage = .failed(ErrorText.describe(error))
      }
    }
  }

  /// Replaces the selection in the source app with the result via `typo paste`.
  func accept() {
    guard case let .result(output) = state.stage else { return }
    let app = sourceApp
    let capture = capture
    close()
    Task {
      app?.activate()
      try? await Task.sleep(for: .milliseconds(120))
      // WeChat 4.x clears its selection when the panel takes focus; pasting now would insert, not replace.
      if app?.bundleIdentifier == Self.weChatBundleID, let capture,
         await !TextBridge.restoreSelection(capture) {
        TextBridge.copyToClipboard(output)
        model.refiner.notify(String(localized: "Selection lost · result copied, press ⌘V"))
        return
      }
      do {
        try await model.refiner.pasteResult(output)
      }
      catch {
        model.refiner.fail(error)
      }
    }
  }

  func copyResult() {
    guard case let .result(output) = state.stage else { return }
    TextBridge.copyToClipboard(output)
    close()
    model.refiner.notify(String(localized: "Copied to clipboard"))
  }

  func close() {
    runTask?.cancel()
    runTask = nil
    if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
    keyMonitor = nil
    if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
    resignObserver = nil
    state.isOpen = false
    panel?.orderOut(nil)
  }

  // MARK: Panel

  private func show(anchor: CGRect?) {
    let panel: OverlayPanel
    if let existing = self.panel {
      panel = existing
    }
    else {
      panel = OverlayPanel(size: Self.panelSize, acceptsKey: true, level: .popUpMenu) {
        QuickPickView(state: self.state, controller: self)
      }
      self.panel = panel
    }
    panel.setFrame(frame(near: anchor), display: true)
    state.isOpen = true
    panel.makeKeyAndOrderFront(nil)

    keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard let self else { return event }
      let handled = MainActor.assumeIsolated { self.handle(event) }
      return handled ? nil : event
    }
    resignObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.close() }
    }
  }

  /// Below the selection when it fits, otherwise above; next to the mouse when the app hides its selection bounds.
  private func frame(near anchor: CGRect?) -> CGRect {
    let size = Self.panelSize
    let mouse = NSEvent.mouseLocation
    let target = anchor ?? CGRect(x: mouse.x, y: mouse.y, width: 0, height: 0)
    let screen = NSScreen.screens.first { $0.frame.contains(target.origin) } ?? NSScreen.main ?? NSScreen.screens[0]
    let visible = screen.visibleFrame
    let gap: CGFloat = 6

    var origin = CGPoint(x: target.minX - 12, y: target.minY - gap - size.height)
    state.placement = .below
    if origin.y < visible.minY {
      origin.y = target.maxY + gap
      state.placement = .above
    }
    origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
    origin.y = min(max(origin.y, visible.minY), visible.maxY - size.height)
    return CGRect(origin: origin, size: size)
  }

  /// Returns true when the key was handled and should not reach the text field.
  private func handle(_ event: NSEvent) -> Bool {
    let command = event.modifierFlags.contains(.command)
    switch Int(event.keyCode) {
    case kVK_Escape:
      // A failed run goes back to the list so another prompt can be tried; everything else discards.
      if case .failed = state.stage {
        state.stage = .picking
      }
      else {
        close()
      }
      return true
    case kVK_UpArrow where state.stage == .picking:
      state.move(-1)
      return true
    case kVK_DownArrow where state.stage == .picking:
      state.move(1)
      return true
    case kVK_Return, kVK_ANSI_KeypadEnter:
      if state.stage == .picking,
         let textView = panel?.firstResponder as? NSTextView,
         textView.hasMarkedText() {
        return false
      }
      switch state.stage {
      case .picking:
        if let row = state.selectedRow { run(row) }
      case .result:
        accept()
      case .running, .failed:
        break
      }
      return true
    case kVK_Tab:
      if case .result = state.stage { accept() }
      return true
    case kVK_ANSI_C where command:
      if case .result = state.stage {
        copyResult()
        return true
      }
      return false
    default:
      return false
    }
  }
}

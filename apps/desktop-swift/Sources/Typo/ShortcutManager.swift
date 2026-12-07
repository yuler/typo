import AppKit
import Carbon

/// In-process global hotkeys. Requires Accessibility permission on macOS.
final class ShortcutManager {
    var onSelection: (() -> Void)?
    var onQuickPick: (() -> Void)?

    private var monitor: Any?
    private var selectionKey = "x"
    private var quickPickKey = " "
    private var selectionNeedsShift = true
    private var quickPickNeedsShift = true

    func bind(selection: String, quickPick: String) {
        unbind()
        parse(selection, key: &selectionKey, shift: &selectionNeedsShift)
        parse(quickPick, key: &quickPickKey, shift: &quickPickNeedsShift)
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handle(event)
        }
        // Also local monitor so it works when Typo is focused.
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handle(event)
            return event
        }
    }

    func unbind() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    private func parse(_ accel: String, key: inout String, shift: inout Bool) {
        let parts = accel.lowercased().split(separator: "+").map(String.init)
        shift = parts.contains("shift")
        key = parts.last ?? "x"
        if key == "space" { key = " " }
    }

    private func handle(_ event: NSEvent) {
        let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        // CommandOrControl on Mac => Command
        let command = mods.contains(.command)
        let shift = mods.contains(.shift)
        guard command else { return }
        let chars = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if chars == selectionKey, shift == selectionNeedsShift {
            onSelection?()
        } else if (chars == quickPickKey || (quickPickKey == " " && event.keyCode == 49)),
                  shift == quickPickNeedsShift {
            onQuickPick?()
        }
    }
}

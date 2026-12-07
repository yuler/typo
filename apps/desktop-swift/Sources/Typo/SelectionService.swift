import AppKit
import Carbon

enum SelectionService {
    /// Capture the current selection via Cmd+C (Mac path; not Linux ydotool).
    static func capture() -> String {
        let board = NSPasteboard.general
        let previous = board.string(forType: .string)
        let sentinel = "\u{FEFF}\u{200B}typo-sel\u{200B}"
        board.clearContents()
        board.setString(sentinel, forType: .string)
        Thread.sleep(forTimeInterval: 0.04)
        postKeyChord(keyCode: UInt16(kVK_ANSI_C), flags: .maskCommand)
        Thread.sleep(forTimeInterval: 0.1)
        let text = board.string(forType: .string) ?? ""
        if !text.isEmpty && text != sentinel {
            if let previous, !previous.isEmpty {
                board.clearContents()
                board.setString(previous, forType: .string)
            }
            return text
        }
        if let previous, !previous.isEmpty {
            board.clearContents()
            board.setString(previous, forType: .string)
        }
        return ""
    }

    static func postKeyChord(keyCode: UInt16, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        down?.flags = flags
        up?.flags = flags
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}

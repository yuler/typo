import AppKit
import Carbon

enum PasteService {
    @discardableResult
    static func paste(_ text: String) -> Bool {
        let board = NSPasteboard.general
        let previous = board.string(forType: .string)
        board.clearContents()
        board.setString(text, forType: .string)
        Thread.sleep(forTimeInterval: 0.05)
        SelectionService.postKeyChord(keyCode: UInt16(kVK_ANSI_V), flags: .maskCommand)
        Thread.sleep(forTimeInterval: 0.05)
        if let previous, !previous.isEmpty {
            board.clearContents()
            board.setString(previous, forType: .string)
        }
        return true
    }
}

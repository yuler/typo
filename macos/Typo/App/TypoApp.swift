import AppKit
import SwiftUI

@main
struct TypoApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

  var body: some Scene {
    Settings {
      SettingsView()
        .environment(delegate.model)
    }
    .commands {
      AppWindowCommands(
        onOpenHistory: { delegate.statusBar?.openHistory() },
        onOpenFlashcards: { delegate.statusBar?.openFlashcards() }
      )
    }
  }
}

private struct AppWindowCommands: Commands {
  let onOpenHistory: () -> Void
  let onOpenFlashcards: () -> Void

  var body: some Commands {
    CommandGroup(after: .appSettings) {
      Button("History") {
        onOpenHistory()
      }
      .keyboardShortcut("y", modifiers: .command)
      Button("Flashcards") {
        onOpenFlashcards()
      }
      .keyboardShortcut("l", modifiers: .command)
    }
  }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  let model = AppModel()
  private(set) var statusBar: StatusBarController?

  func applicationDidFinishLaunching(_ notification: Notification) {
    statusBar = StatusBarController(model: model)
    model.start()
  }
}

/// The menu bar glyph: an outlined "T" tile, filled while a refinement runs.
struct MenuBarIcon: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    Image(nsImage: Self.image(active: model.refiner.isWorking))
  }

  static func image(active: Bool) -> NSImage {
    let size = NSSize(width: 18, height: 16)
    let image = NSImage(size: size, flipped: false) { rect in
      let tile = NSBezierPath(roundedRect: rect.insetBy(dx: 1.5, dy: 1), xRadius: 4, yRadius: 4)
      NSColor.black.setStroke()
      NSColor.black.setFill()
      tile.lineWidth = 1.5
      if active { tile.fill() } else { tile.stroke() }

      let font = NSFont.systemFont(ofSize: 10.5, weight: .bold)
      let text = NSAttributedString(string: "T", attributes: [.font: font, .foregroundColor: NSColor.black])
      let textSize = text.size()
      let textRect = NSRect(x: rect.midX - textSize.width / 2, y: rect.midY - textSize.height / 2, width: textSize.width, height: textSize.height)
      if active {
        // Punch the letter out of the filled tile.
        NSGraphicsContext.current?.compositingOperation = .destinationOut
      }
      text.draw(in: textRect)

      if AppEnvironment.isDevVariant {
        // Typo Dev: a dot badge on the top-right corner, cut out from the tile so it reads in both states.
        let center = NSPoint(x: rect.maxX - 3, y: rect.maxY - 3)
        func circle(_ radius: CGFloat) -> NSBezierPath {
          NSBezierPath(ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }
        NSGraphicsContext.current?.compositingOperation = .destinationOut
        circle(4).fill()
        NSGraphicsContext.current?.compositingOperation = .sourceOver
        circle(2.5).fill()
      }
      return true
    }
    image.isTemplate = true
    return image
  }
}

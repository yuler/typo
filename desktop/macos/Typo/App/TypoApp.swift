import AppKit
import SwiftUI

enum WindowID {
  static let history = "history"
}

@main
struct TypoApp: App {
  @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

  var body: some Scene {
    MenuBarExtra {
      MenuBarPopover()
        .environment(delegate.model)
    } label: {
      MenuBarIcon()
        .environment(delegate.model)
    }
    .menuBarExtraStyle(.window)

    Window("History", id: WindowID.history) {
      HistoryWindow()
        .environment(delegate.model)
    }
    .defaultSize(width: 880, height: 560)
    .windowResizability(.contentMinSize)
    .windowToolbarStyle(.unified)
    .commands {
      AppWindowCommands()
    }

    Settings {
      SettingsView()
        .environment(delegate.model)
    }
  }
}

private struct AppWindowCommands: Commands {
  @Environment(\.openWindow) private var openWindow

  var body: some Commands {
    CommandGroup(after: .appSettings) {
      Button("History") {
        openWindow(id: WindowID.history)
        NSApp.activate()
      }
      .keyboardShortcut("y", modifiers: .command)
    }
  }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
  let model = AppModel()

  func applicationDidFinishLaunching(_ notification: Notification) {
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
      return true
    }
    image.isTemplate = true
    return image
  }
}

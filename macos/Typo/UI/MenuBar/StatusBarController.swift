import AppKit
import Observation
import SwiftUI

/// Manages the macOS menu bar `NSStatusItem` with left-click popover and right-click `NSMenu`,
/// plus on-demand History, Flashcards and fallback Settings windows.
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate, NSWindowDelegate {
  private let model: AppModel
  private let statusItem: NSStatusItem
  private let popover: NSPopover
  private var historyWindow: NSWindow?
  private var flashcardsWindow: NSWindow?
  private var fallbackSettingsWindow: NSWindow?
  private var updateWindow: NSWindow?

  init(model: AppModel) {
    self.model = model
    self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    self.popover = NSPopover()
    super.init()

    configurePopover()
    configureStatusButton()
    observeIconState()

    model.updater.onPresentWindow = { [weak self] in
      self?.openUpdateWindow()
    }
    model.updater.onDismissWindow = { [weak self] in
      self?.closeUpdateWindow()
    }
  }

  // MARK: - Setup

  private func configurePopover() {
    popover.behavior = .transient
    popover.animates = true
    let rootView = MenuBarPopover(
      onOpenHistory: { [weak self] in self?.openHistory() },
      onOpenFlashcards: { [weak self] in self?.openFlashcards() },
      onOpenSettings: { [weak self] tab in self?.openSettings(tab: tab) },
      onDismiss: { [weak self] in self?.closePopover() }
    )
    .environment(model)
    popover.contentViewController = NSHostingController(rootView: rootView)
  }

  private func configureStatusButton() {
    guard let button = statusItem.button else { return }
    button.image = MenuBarIcon.image(active: model.refiner.isWorking)
    button.toolTip = AppEnvironment.appName
    button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    button.target = self
    button.action = #selector(handleStatusBarClick(_:))
  }

  private func observeIconState() {
    withObservationTracking {
      _ = model.refiner.isWorking
    } onChange: { [weak self] in
      Task { @MainActor [weak self] in
        guard let self else { return }
        self.statusItem.button?.image = MenuBarIcon.image(active: self.model.refiner.isWorking)
        self.observeIconState()
      }
    }
  }

  // MARK: - Click handling

  @objc private func handleStatusBarClick(_ sender: Any?) {
    guard let event = NSApp.currentEvent else {
      togglePopover()
      return
    }
    let isRightClick = event.type == .rightMouseUp
      || (event.type == .leftMouseUp && event.modifierFlags.contains(.control))

    if isRightClick {
      closePopover()
      showContextMenu()
    }
    else {
      togglePopover()
    }
  }

  func togglePopover() {
    if popover.isShown {
      closePopover()
    }
    else {
      showPopover()
    }
  }

  func showPopover() {
    guard let button = statusItem.button else { return }
    if !popover.isShown {
      popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
    popover.contentViewController?.view.window?.makeKey()
    NSApp.activate()
  }

  func closePopover() {
    if popover.isShown {
      popover.performClose(nil)
    }
  }

  // MARK: - Right-click NSMenu

  private func showContextMenu() {
    model.preferences.refreshLaunchAtLogin()
    let menu = buildContextMenu()
    menu.delegate = self
    statusItem.menu = menu
    statusItem.button?.performClick(nil)
  }

  func menuDidClose(_ menu: NSMenu) {
    // Clear the attached menu so left-click returns to toggling the popover.
    statusItem.menu = nil
  }

  private func buildContextMenu() -> NSMenu {
    let menu = NSMenu()

    let openItem = NSMenuItem(
      title: String(localized: "Open Typo"),
      action: #selector(menuOpenPopover),
      keyEquivalent: ""
    )
    openItem.target = self
    menu.addItem(openItem)

    let historyItem = NSMenuItem(
      title: String(localized: "History"),
      action: #selector(menuOpenHistory),
      keyEquivalent: "y"
    )
    historyItem.target = self
    menu.addItem(historyItem)

    let flashcardsItem = NSMenuItem(
      title: String(localized: "Flashcards"),
      action: #selector(menuOpenFlashcards),
      keyEquivalent: "l"
    )
    flashcardsItem.target = self
    menu.addItem(flashcardsItem)

    let settingsItem = NSMenuItem(
      title: String(localized: "Settings…"),
      action: #selector(menuOpenSettings),
      keyEquivalent: ","
    )
    settingsItem.target = self
    menu.addItem(settingsItem)

    menu.addItem(.separator())

    let indicatorItem = NSMenuItem(
      title: String(localized: "Indicator"),
      action: nil,
      keyEquivalent: ""
    )
    indicatorItem.submenu = buildIndicatorSubmenu()
    menu.addItem(indicatorItem)

    let launchItem = NSMenuItem(
      title: String(localized: "Launch at login"),
      action: #selector(menuToggleLaunchAtLogin),
      keyEquivalent: ""
    )
    launchItem.target = self
    launchItem.state = model.preferences.launchAtLogin ? .on : .off
    menu.addItem(launchItem)

    menu.addItem(.separator())

    let updateTitle: String = if let available = model.updater.availableVersion {
      String(localized: "Update to v\(available)…")
    }
    else {
      String(localized: "Check for Updates…")
    }
    let updateItem = NSMenuItem(
      title: updateTitle,
      action: #selector(menuCheckForUpdates),
      keyEquivalent: ""
    )
    updateItem.target = self
    menu.addItem(updateItem)

    let logsItem = NSMenuItem(
      title: String(localized: "Open log folder"),
      action: #selector(menuOpenLogFolder),
      keyEquivalent: ""
    )
    logsItem.target = self
    menu.addItem(logsItem)

    menu.addItem(.separator())

    let aboutItem = NSMenuItem(
      title: String(localized: "About Typo (v\(AppEnvironment.version))"),
      action: #selector(menuOpenAbout),
      keyEquivalent: ""
    )
    aboutItem.target = self
    menu.addItem(aboutItem)

    let quitItem = NSMenuItem(
      title: String(localized: "Quit Typo"),
      action: #selector(menuQuit),
      keyEquivalent: "q"
    )
    quitItem.target = self
    menu.addItem(quitItem)

    return menu
  }

  private func buildIndicatorSubmenu() -> NSMenu {
    let submenu = NSMenu()
    submenu.autoenablesItems = false
    let canPin = model.preferences.canPinIndicator
    let activeMode = model.preferences.effectiveIndicatorMode
    let modes: [(IndicatorMode, String)] = [
      (.pinned, String(localized: "Pinned · always visible")),
      (.auto, String(localized: "Auto · while working")),
      (.silent, String(localized: "Silent · menu bar only")),
    ]
    for (mode, title) in modes {
      let item = NSMenuItem(title: title, action: #selector(menuSelectIndicatorMode(_:)), keyEquivalent: "")
      item.target = self
      item.representedObject = mode.rawValue
      item.state = activeMode == mode ? .on : .off
      if mode == .pinned, !canPin {
        item.isEnabled = false
        item.toolTip = String(localized: "Pinned is only available at the top on notched displays.")
      }
      submenu.addItem(item)
    }

    submenu.addItem(.separator())

    let positions: [(IndicatorPosition, String)] = [
      (.top, String(localized: "Top")),
      (.bottom, String(localized: "Bottom")),
      (.cursor, String(localized: "Near cursor")),
    ]
    let positionEnabled = model.preferences.indicatorMode != .silent
    for (position, title) in positions {
      let item = NSMenuItem(title: title, action: #selector(menuSelectIndicatorPosition(_:)), keyEquivalent: "")
      item.target = self
      item.representedObject = position.rawValue
      item.state = model.preferences.indicatorPosition == position ? .on : .off
      item.isEnabled = positionEnabled
      submenu.addItem(item)
    }

    return submenu
  }

  // MARK: - Menu Actions

  @objc private func menuOpenPopover() {
    showPopover()
  }

  @objc private func menuOpenHistory() {
    openHistory()
  }

  @objc private func menuOpenFlashcards() {
    openFlashcards()
  }

  @objc private func menuOpenSettings() {
    openSettings(tab: .general)
  }

  @objc private func menuOpenAbout() {
    openSettings(tab: .about)
  }

  @objc private func menuSelectIndicatorMode(_ sender: NSMenuItem) {
    guard let raw = sender.representedObject as? String,
          let mode = IndicatorMode(rawValue: raw) else { return }
    if mode == .pinned, !model.preferences.canPinIndicator { return }
    model.preferences.indicatorMode = mode
  }

  @objc private func menuSelectIndicatorPosition(_ sender: NSMenuItem) {
    guard let raw = sender.representedObject as? String,
          let position = IndicatorPosition(rawValue: raw) else { return }
    model.preferences.indicatorPosition = position
  }

  @objc private func menuToggleLaunchAtLogin() {
    model.preferences.launchAtLogin.toggle()
  }

  @objc private func menuCheckForUpdates() {
    model.updater.checkForUpdates()
  }

  @objc private func menuOpenLogFolder() {
    try? FileManager.default.createDirectory(at: AppEnvironment.logsDirectory, withIntermediateDirectories: true)
    NSWorkspace.shared.open(AppEnvironment.logsDirectory)
  }

  @objc private func menuQuit() {
    NSApp.terminate(nil)
  }

  // MARK: - Windows

  func openHistory() {
    closePopover()
    let window = historyWindow ?? makeHistoryWindow()
    historyWindow = window
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()
  }

  func openFlashcards() {
    closePopover()
    if let existing = flashcardsWindow, !existing.isVisible {
      Task { await model.flashcards.reloadIfStale() }
    }
    let window = flashcardsWindow ?? makeFlashcardsWindow()
    flashcardsWindow = window
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()
  }

  func openSettings(tab: SettingsTab? = nil) {
    closePopover()
    if let tab {
      model.settingsTab = tab
    }
    NSApp.activate()
    // On macOS 14+, SwiftUI binds its Settings scene to the app menu's ⌘, item
    // rather than responding to the legacy `showSettingsWindow:` selector.
    if !triggerNativeSettingsMenuItem() {
      let window = fallbackSettingsWindow ?? makeFallbackSettingsWindow()
      fallbackSettingsWindow = window
      window.makeKeyAndOrderFront(nil)
    }
    NSApp.activate()
  }

  private func triggerNativeSettingsMenuItem() -> Bool {
    guard let appMenu = NSApp.mainMenu?.items.first?.submenu,
          let index = appMenu.items.firstIndex(where: {
            $0.keyEquivalent == "," && $0.keyEquivalentModifierMask.contains(.command)
          })
    else { return false }
    appMenu.performActionForItem(at: index)
    return true
  }

  private func makeHistoryWindow() -> NSWindow {
    let controller = NSHostingController(rootView: HistoryWindow().environment(model))
    let window = NSWindow(contentViewController: controller)
    window.title = String(localized: "History")
    window.toolbarStyle = .unified
    window.setContentSize(NSSize(width: 880, height: 560))
    window.contentMinSize = NSSize(width: 720, height: 460)
    window.center()
    window.isReleasedWhenClosed = false
    return window
  }

  private func makeFlashcardsWindow() -> NSWindow {
    let controller = NSHostingController(rootView: FlashcardsWindow().environment(model))
    let window = NSWindow(contentViewController: controller)
    window.title = String(localized: "Flashcards")
    window.toolbarStyle = .unified
    window.setContentSize(NSSize(width: 520, height: 420))
    window.contentMinSize = NSSize(width: 460, height: 380)
    window.center()
    window.isReleasedWhenClosed = false
    return window
  }

  private func makeFallbackSettingsWindow() -> NSWindow {
    let controller = NSHostingController(rootView: SettingsView().environment(model))
    let window = NSWindow(contentViewController: controller)
    window.title = String(localized: "Settings")
    window.styleMask = [.titled, .closable]
    window.center()
    window.isReleasedWhenClosed = false
    return window
  }

  func openUpdateWindow() {
    closePopover()
    let window = updateWindow ?? makeUpdateWindow()
    updateWindow = window
    window.makeKeyAndOrderFront(nil)
    NSApp.activate()
  }

  func closeUpdateWindow() {
    updateWindow?.orderOut(nil)
  }

  private func makeUpdateWindow() -> NSWindow {
    let controller = NSHostingController(rootView: UpdateWindow().environment(model))
    let window = NSWindow(contentViewController: controller)
    window.title = String(localized: "Software Update")
    window.styleMask = [.titled, .closable]
    window.center()
    window.isReleasedWhenClosed = false
    window.delegate = self
    return window
  }

  func windowWillClose(_ notification: Notification) {
    if let closed = notification.object as? NSWindow, closed === updateWindow {
      model.updater.handleWindowClosed()
    }
  }
}

import ServiceManagement

/// Registers typo as a login item through `SMAppService`, which also shows it in System Settings → General → Login Items.
@MainActor
enum LaunchAtLogin {
  static var isEnabled: Bool {
    SMAppService.mainApp.status == .enabled
  }

  static func set(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
      }
      else {
        try SMAppService.mainApp.unregister()
      }
    }
    catch {
      Log.error("Launch at login: \(error.localizedDescription)")
    }
  }
}

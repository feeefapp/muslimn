import Cocoa
import ServiceManagement

/// "Open at login", through the system's own login item list (System Settings > General > Login
/// Items). Nothing is installed besides the entry the system keeps for this app, and turning it off
/// removes the entry.
enum LoginItem {
  /// What Dart sees: `on`, `off`, `approval` (registered, but the person has to allow it in System
  /// Settings first) or `unavailable` (macOS before 13).
  static func status() -> String {
    guard #available(macOS 13.0, *) else { return "unavailable" }
    switch SMAppService.mainApp.status {
    case .enabled: return "on"
    case .requiresApproval: return "approval"
    case .notRegistered, .notFound: return "off"
    @unknown default: return "off"
    }
  }

  static func set(_ on: Bool) throws {
    guard #available(macOS 13.0, *) else { return }
    let service = SMAppService.mainApp
    if on {
      if service.status != .enabled { try service.register() }
    } else if service.status != .notRegistered {
      try service.unregister()
    }
  }

  static func openSettings() {
    if #available(macOS 13.0, *) { SMAppService.openSystemSettingsLoginItems() }
  }

  /// Whether the system opened the app because the person logged in (and not because they clicked
  /// it). Only valid while the launch Apple event is being handled, so ask from the launch
  /// callbacks. Debug builds also say yes when `MUSLIMN_LOGIN_LAUNCH=1`, to try the hidden start
  /// without logging out.
  static var launchedAtLogin: Bool {
    #if DEBUG
      if ProcessInfo.processInfo.environment["MUSLIMN_LOGIN_LAUNCH"] == "1" { return true }
    #endif
    guard let event = NSAppleEventManager.shared().currentAppleEvent,
      event.eventID == AEEventID(kAEOpenApplication),
      let flag = event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))
    else { return false }
    return flag.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
  }
}

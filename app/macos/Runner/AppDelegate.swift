import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  /// The menu bar item. It outlives the main window, so closing the window does not quit the app
  /// while the item is on the menu bar.
  private(set) var menuBar: MenuBarController?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    // No `super` call: FlutterAppDelegate does not implement this callback.
    menuBar = MenuBarController()
    // Opened by logging in: start quietly in the menu bar, without the window. Without the item
    // (it is switched off) the window opens as usual, there would be nothing else to see.
    if LoginItem.launchedAtLogin, MenuBarController.wanted {
      for window in NSApp.windows where window is MainFlutterWindow { window.orderOut(nil) }
    }
    #if DEBUG
      // `MUSLIMN_MENUBAR_OPEN=1` opens the popover a moment after launch, to capture it.
      if ProcessInfo.processInfo.environment["MUSLIMN_MENUBAR_OPEN"] == "1" {
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
          self?.menuBar?.show()
        }
      }
    #endif
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return !(menuBar?.isVisible ?? false)
  }

  /// A click on the Dock icon with no window open brings the window back.
  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    if !flag { MenuBarController.openMainWindow() }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}

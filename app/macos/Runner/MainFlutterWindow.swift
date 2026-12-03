import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // A quiet title bar: no title text, the window's own colour behind the traffic lights, a sensible
    // minimum, and the last size and place remembered.
    self.titleVisibility = .hidden
    self.titlebarAppearsTransparent = true
    self.minSize = NSSize(width: 760, height: 540)
    if !self.setFrameUsingName("MuslimnMainWindow") {
      self.setContentSize(NSSize(width: 1100, height: 760))
      self.center()
    }
    self.setFrameAutosaveName("MuslimnMainWindow")

    RegisterGeneratedPlugins(registry: flutterViewController)

    // The window tells the menu bar item when a setting changed (`MenuBarSync` in Dart), and
    // turns "Open at login" on and off (`LoginItem` in Dart).
    let mac = FlutterMethodChannel(
      name: "muslimn/mac", binaryMessenger: flutterViewController.engine.binaryMessenger)
    mac.setMethodCallHandler { call, result in
      switch call.method {
      case "settingsChanged":
        (NSApp.delegate as? AppDelegate)?.menuBar?.reload()
        result(nil)
      case "setChrome":
        // {color: 0xAARRGGBB, dark: Bool}: the window's colour follows the app's theme, so the title
        // bar is the same sheet as the page.
        if let args = call.arguments as? [String: Any], let argb = args["color"] as? Int {
          let dark = args["dark"] as? Bool ?? false
          self.backgroundColor = NSColor(
            red: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
            blue: CGFloat(argb & 0xFF) / 255, alpha: 1)
          self.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        }
        result(nil)
      case "loginItem":
        result(LoginItem.status())
      case "setLoginItem":
        do {
          try LoginItem.set(call.arguments as? Bool ?? false)
          result(LoginItem.status())
        } catch {
          result(
            FlutterError(code: "login_item", message: error.localizedDescription, details: nil))
        }
      case "openLoginItems":
        LoginItem.openSettings()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
  }
}

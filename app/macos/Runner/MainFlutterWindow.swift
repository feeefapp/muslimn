import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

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

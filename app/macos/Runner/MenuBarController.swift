import Cocoa
import FlutterMacOS
import shared_preferences_foundation

/// A borderless, transparent window for the menu bar panel. Flutter draws all of it, the rounded
/// corners and the arrow included, so the arrow is the panel's own edge and not the grey system
/// popover arrow. It can become key (a click inside works, a click anywhere else closes it) without
/// making the app the active one.
private final class PanelWindow: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}

/// The menu bar item and its panel.
///
/// The panel is a second Flutter engine running `menuBarMain` (lib/main.dart) in this same
/// process, so it draws with the app's own widgets, theme and prayer core. That engine also decides
/// what the item says: it sends `apply` once a minute and whenever the settings change, and keeps
/// running when the main window is closed, so the countdown never stops.
///
/// Channel `muslimn/menubar` (Dart <-> here):
///   Dart -> native  apply {visible, title, tooltip, hideDock, appearance}, openApp, quit
///   native -> Dart  opened {anchorX}, closed, reload
final class MenuBarController: NSObject {
  private static let panelWidth: CGFloat = 384
  private static let panelHeight: CGFloat = 640
  /// The strip above the panel that holds the arrow. Keep in step with `PanelOutline.anchorHeight`
  /// (lib/src/menubar/anchor.dart).
  private static let anchorHeight: CGFloat = 10
  /// The gap between the menu bar and the arrow's tip.
  private static let gap: CGFloat = 1
  /// Space kept between the panel and the screen's edges.
  private static let margin: CGFloat = 8

  private let engine: FlutterEngine
  private let viewController: FlutterViewController
  private let channel: FlutterMethodChannel
  private let window: PanelWindow
  private var statusItem: NSStatusItem?
  private var activity: NSObjectProtocol?
  private var outsideClick: Any?
  private var escapeKey: Any?
  private var closedAt = Date.distantPast

  /// The menu bar setting as saved (default on), read where Dart's shared_preferences keeps it:
  /// the window is up, and may be hidden, before Dart has run.
  static var wanted: Bool {
    UserDefaults.standard.object(forKey: "flutter.menuBar") as? Bool ?? true
  }

  /// Whether the item is on the menu bar. The app keeps running without its window only then.
  /// Starts from the saved setting, until Dart says how it really is.
  private(set) var isVisible = MenuBarController.wanted

  /// Whether the panel is on screen.
  var isShown: Bool { window.isVisible }

  override init() {
    engine = FlutterEngine(name: "muslimn.menubar", project: nil, allowHeadlessExecution: true)
    viewController = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    channel = FlutterMethodChannel(
      name: "muslimn/menubar", binaryMessenger: engine.binaryMessenger)
    window = PanelWindow(
      contentRect: NSRect(
        x: 0, y: 0, width: Self.panelWidth, height: Self.panelHeight + Self.anchorHeight),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: true)
    super.init()

    // Only what the panel reads. The main engine registers every plugin; registering the
    // notification plugin twice would move the notification centre's delegate to this engine.
    SharedPreferencesPlugin.register(
      with: engine.registrar(forPlugin: "SharedPreferencesPlugin"))

    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }

    // Transparent all the way down: window, Flutter view and the app's own root (MuslimnApp's
    // `transparent`), so the corners and the strip round the arrow show what is behind.
    viewController.backgroundColor = .clear
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = true
    window.level = .popUpMenu
    window.isReleasedWhenClosed = false
    window.hidesOnDeactivate = false
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    window.animationBehavior = .none
    // The view must exist before Dart's `runApp`, which needs a view to render into even though
    // the panel is closed.
    window.contentViewController = viewController
    window.setContentSize(
      NSSize(width: Self.panelWidth, height: Self.panelHeight + Self.anchorHeight))
    NotificationCenter.default.addObserver(
      self, selector: #selector(panelLostFocus), name: NSWindow.didResignKeyNotification,
      object: window)

    guard engine.run(withEntrypoint: "menuBarMain") else {
      return
    }

    // A countdown must not stall in App Nap, and must catch up the moment the Mac wakes.
    activity = ProcessInfo.processInfo.beginActivity(
      options: [.userInitiatedAllowingIdleSystemSleep],
      reason: "Prayer countdown in the menu bar")
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(reload), name: NSWorkspace.didWakeNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(reload), name: NSApplication.didChangeScreenParametersNotification,
      object: nil)
  }

  /// Asks Dart to read the settings again and send a fresh `apply`.
  @objc func reload() {
    channel.invokeMethod("reload", arguments: nil)
  }

  /// Opens the panel under the menu bar item. Debug builds also do this, without a click, when
  /// `MUSLIMN_MENUBAR_OPEN` is set, so the panel can be captured.
  func show() {
    guard let button = statusItem?.button, let buttonWindow = button.window, !isShown else {
      return
    }
    let screen = buttonWindow.screen ?? NSScreen.main
    let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    // The icon, in screen coordinates.
    let icon = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))

    // Fit the screen: the panel scrolls when it is shorter than its content.
    let height = min(Self.panelHeight, visible.height - Self.anchorHeight - Self.margin)
    let size = NSSize(width: Self.panelWidth, height: height + Self.anchorHeight)
    let left = min(
      max(icon.midX - size.width / 2, visible.minX + Self.margin),
      visible.maxX - size.width - Self.margin)
    window.setFrame(
      NSRect(x: left, y: icon.minY - Self.gap - size.height, width: size.width, height: size.height),
      display: false)

    window.alphaValue = 0
    window.makeKeyAndOrderFront(nil)
    NSAnimationContext.runAnimationGroup { context in
      context.duration = 0.12
      window.animator().alphaValue = 1
    }
    watchForDismissal()
    channel.invokeMethod("opened", arguments: ["anchorX": icon.midX - left])
  }

  func hide() {
    guard isShown else { return }
    window.orderOut(nil)
    stopWatching()
    closedAt = Date()
    channel.invokeMethod("closed", arguments: nil)
  }

  @objc private func panelLostFocus() {
    hide()
  }

  /// A click in another app, or Escape, closes the panel.
  private func watchForDismissal() {
    stopWatching()
    outsideClick = NSEvent.addGlobalMonitorForEvents(
      matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
    ) { [weak self] _ in
      self?.hide()
    }
    escapeKey = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      if event.keyCode == 53 {  // Escape
        self?.hide()
        return nil
      }
      return event
    }
  }

  private func stopWatching() {
    if let monitor = outsideClick { NSEvent.removeMonitor(monitor) }
    if let monitor = escapeKey { NSEvent.removeMonitor(monitor) }
    outsideClick = nil
    escapeKey = nil
  }

  // MARK: Dart -> native

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "apply":
      if let args = call.arguments as? [String: Any] { apply(args) }
      result(nil)
    case "openApp":
      hide()
      Self.openMainWindow()
      result(nil)
    case "quit":
      NSApp.terminate(nil)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func apply(_ args: [String: Any]) {
    let visible = args["visible"] as? Bool ?? true
    let title = args["title"] as? String ?? ""
    let tooltip = args["tooltip"] as? String ?? ""
    let hideDock = (args["hideDock"] as? Bool ?? false) && visible
    isVisible = visible

    switch args["appearance"] as? String {
    case "light": window.appearance = NSAppearance(named: .aqua)
    case "dark": window.appearance = NSAppearance(named: .darkAqua)
    default: window.appearance = nil
    }

    if visible {
      let item = statusItem ?? makeStatusItem()
      guard let button = item.button else { return }
      // A space after the icon, so the text does not touch it.
      button.title = title.isEmpty ? "" : " \(title)"
      button.imagePosition = title.isEmpty ? .imageOnly : .imageLeft
      button.toolTip = tooltip.isEmpty ? nil : tooltip
    } else if let item = statusItem {
      hide()
      NSStatusBar.system.removeStatusItem(item)
      statusItem = nil
    }

    // Without the Dock icon the menu bar item is the only way back in, so it needs the item.
    let policy: NSApplication.ActivationPolicy = hideDock ? .accessory : .regular
    if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
  }

  private func makeStatusItem() -> NSStatusItem {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    if let button = item.button {
      let image = NSImage(named: "MenuBarIcon")
      image?.isTemplate = true
      button.image = image
      button.target = self
      button.action = #selector(togglePanel)
    }
    statusItem = item
    return item
  }

  @objc private func togglePanel() {
    if isShown {
      hide()
    } else if Date().timeIntervalSince(closedAt) > 0.2 {
      // A click on the item while the panel is open first closes it (the panel loses focus), then
      // arrives here; without the delay it would open again at once.
      show()
    }
  }

  /// Brings the main window forward, from the Dock, the panel or a closed window.
  static func openMainWindow() {
    NSApp.activate(ignoringOtherApps: true)
    for window in NSApp.windows where window is MainFlutterWindow {
      if window.isMiniaturized { window.deminiaturize(nil) }
      window.makeKeyAndOrderFront(nil)
    }
  }
}

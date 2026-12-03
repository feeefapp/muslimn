# macOS menu bar

On a Mac, مسلمٌ also lives in the menu bar: an icon (the مٌ mark) with the next prayer and the time left
beside it ("Fajr in 8 h 59 min"), and a click opens a panel with the day's times. It is the same Flutter app
and the same code: the panel is drawn with the app's own widgets, theme, language and prayer core.

![The panel in English and light, and in Arabic and dark](screenshots/22-real-macos-menubar-en-light.png)

## What it shows

| Piece | What |
|---|---|
| Icon | The مٌ glyph as a template image: the system tints it for light and dark bars (`Assets.xcassets/MenuBarIcon`, drawn by `design/app-icon/make_app_icon.py`). |
| Text | The next prayer and the time left, in the app language and the person's numerals. Rounded up to the next minute, updated once a minute and after the Mac wakes. Tooltip: the prayer and its time. |
| Panel | The Today photo for the phase of the day, the two dates and the place, the next-prayer card (the same `NextPrayerCard` as the Today tab), the six times in tighter rows, **Open مسلمٌ** and **Quit**. 384 x 640 pt (plus a 10 pt strip for the arrow), scrolls if the screen is shorter. The arrow is part of the panel's own outline, so the photo runs up into it. Esc, or a click anywhere else, closes it. |
| No place yet | Icon only, and the panel asks to choose a city in the app. |

Settings, in the **Mac** section (macOS only): show in the menu bar (on by default), the next prayer beside the
icon (on), hide the Dock icon (off; only while the menu bar item is on, so there is always a way back in), and
**Open at login** (off; see below).

## How it works

```
 main window engine (main)              menu bar engine (menuBarMain)
 Settings --"settingsChanged"--> native --"reload"--> MenuBarHost
                                   |                    | apply {visible, title, tooltip,
                                   | NSStatusItem       |        hideDock, appearance}
                                   | NSPanel    <-------+ opened {anchorX} / closed
                                   +-- hosts a FlutterViewController of the second engine
```

- `app/macos/Runner/MenuBarController.swift` owns the `NSStatusItem` and a borderless, transparent `NSPanel`
  whose content is a `FlutterViewController` of a **second Flutter engine** (`FlutterEngine.run(withEntrypoint: "menuBarMain")`)
  in the same process. The engine is created at launch and keeps running when the main window is closed, so
  the countdown never stops. It registers only `shared_preferences`; the notification plugin stays with the
  main engine so the reminders' delegate is not moved.
- `lib/src/menubar/host.dart` (Dart, in that engine) reads the settings again each minute and on `reload`,
  computes the title with `menuBarTitle` (no widgets: that engine has no window until the panel opens, so
  it cannot rely on frames) and sends `apply` to the native side. `Bootstrap.runPanel` builds its services:
  the core, places and settings; no pack install, no reminders.
- The two engines share the saved settings through `SharedPreferences`. The main window tells the native side
  after a change (`MenuBarSync`, 250 ms after the write), which forwards `reload`; the panel also refreshes
  each time it opens.
- `AppDelegate.swift` keeps the app running without its window while the item is visible, brings the window
  back from the Dock or the panel's **Open**, and hides the Dock icon with `NSApp.setActivationPolicy(.accessory)`.
  The process is kept out of App Nap so the countdown does not stall.

## The arrow

The system `NSPopover` draws its own grey arrow, which clashed with the photo, so the panel is not a popover.
It is a borderless `NSPanel` with a clear background (`FlutterViewController.backgroundColor = .clear`,
`MuslimnApp(transparent: true)`), and Flutter draws the whole shape: `lib/src/menubar/anchor.dart` clips the
panel to a rounded rectangle with an arrow on its top edge, and strokes a hairline round it. The native side
places the window under the icon (kept inside the screen, 8 pt from its edges) and sends the icon's x position
with `opened {anchorX}`, so the arrow still points at the icon when the window is pushed away from the edge.
It closes on Esc, on a click in another app (a global event monitor) and when it loses focus; it does not
activate the app (`.nonactivatingPanel`), so the app you were using stays frontmost.

## Open at login

`LoginItem.swift` wraps `SMAppService.mainApp` (macOS 13 and later; the row is hidden before that), so the app
shows up in System Settings, General, Login Items, and turning the switch off removes the entry. The window
channel `muslimn/mac` carries `loginItem` (state), `setLoginItem` and `openLoginItems`; Dart's `LoginItem`
(`lib/src/menubar/login_item.dart`) is the other end. States: `on`, `off`, `approval` (registered, but macOS
waits for the person to allow it; Settings then says so and links to Login Items) and `unavailable`. The
system owns the answer, so Settings reads it each time it opens and when the window comes back to the front.

When macOS opens the app because the person logged in (the launch Apple event carries `keyAELaunchedAsLogInItem`)
and the menu bar item is on, the main window is not shown: the app starts quietly in the menu bar, and the
Dock icon or **Open مسلمٌ** brings the window. With the item off the window opens as usual. The saved setting
is read natively (`flutter.menuBar` in `UserDefaults`), because the window exists before Dart runs.

## Debugging

`MUSLIMN_MENUBAR_OPEN=1 build/macos/Build/Products/Debug/muslimn.app/Contents/MacOS/muslimn` (debug builds only) opens
the panel six seconds after launch, so it can be captured by window id (`screencapture -l <id>`).
`MUSLIMN_LOGIN_LAUNCH=1` makes the app behave as if the system had opened it at login (hidden window).

## Not done

- A real logout and login: registering, reading the state across restarts and unregistering were run against
  the system on a Mac, and the hidden start was run with `MUSLIMN_LOGIN_LAUNCH=1`, but whether macOS really sends
  `keyAELaunchedAsLogInItem` for `SMAppService` launches was not seen. If it does not, the window opens at
  login (nothing breaks). A debug build in a build folder is also not what the person gets from `/Applications`.
- Switching the place from the panel; it is chosen in the app.
- Verified on macOS 26 with the debug build, the real bridge and Impeller. Not seen: a release build, and
  Macs with a notch or several displays beyond the screen-height fit.

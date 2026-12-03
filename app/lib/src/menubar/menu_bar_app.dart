import 'package:flutter/widgets.dart';

import '../app/app.dart';
import 'host.dart';
import 'panel.dart';

/// The root of the menu bar engine: the app's own theme and language around [MenuBarPanel].
class MenuBarApp extends StatelessWidget {
  const MenuBarApp({required this.host, super.key});

  final MenuBarHost host;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: host.opened,
      // A new key each time the popover opens rebuilds the panel at the current minute.
      builder: (context, opened, _) => KeyedSubtree(
        key: ValueKey(opened),
        child: MuslimnApp(
          services: host.services,
          transparent: true,
          home: ValueListenableBuilder<double?>(
            valueListenable: host.anchorX,
            builder: (context, anchorX, _) => MenuBarPanel(
              onOpenApp: host.openApp,
              onQuit: host.quit,
              anchorX: anchorX,
            ),
          ),
        ),
      ),
    );
  }
}

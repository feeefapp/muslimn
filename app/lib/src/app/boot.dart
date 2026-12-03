import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../ui/emblem.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'app.dart';
import 'services.dart';

/// The first thing on screen. Opening the core and installing the Quran pack takes a moment on the
/// first launch, so a quiet splash is drawn at once and the app takes its place when the services
/// are ready. A failure to start is shown, not left as a blank window.
class MuslimnBoot extends StatefulWidget {
  const MuslimnBoot({required this.start, super.key});

  /// Builds the services; usually `Bootstrap.run`.
  final Future<Services> Function() start;

  @override
  State<MuslimnBoot> createState() => _MuslimnBootState();
}

class _MuslimnBootState extends State<MuslimnBoot> {
  Services? _services;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.start().then(
      (services) {
        if (mounted) setState(() => _services = services);
      },
      onError: (Object error) {
        if (mounted) setState(() => _error = error);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = _services;
    if (services != null) return MuslimnApp(services: services);
    return _Splash(error: _error);
  }
}

/// The app's name on the ground colour, in the device's language and brightness.
class _Splash extends StatelessWidget {
  const _Splash({this.error});

  final Object? error;

  @override
  Widget build(BuildContext context) {
    final dispatcher = View.of(context).platformDispatcher;
    final locale = dispatcher.locale;
    final l10n = lookupL10n(
      L10n.supportedLocales.firstWhere(
        (l) => l.languageCode == locale.languageCode,
        orElse: () => const Locale('en'),
      ),
    );
    final language = MuslimnLang.of(locale);
    return MediaQuery.fromView(
      view: View.of(context),
      child: Directionality(
        textDirection: language.isArabic
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: MuslimnKit(
          brightness: dispatcher.platformBrightness,
          language: language,
          arabicIndicDigits: false,
          child: Builder(
            builder: (context) {
              final c = context.colors;
              final type = context.type;
              return ColoredBox(
                color: c.ground,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const Align(
                      alignment: Alignment.topCenter,
                      child: MuslimnGlow(height: 560),
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 12,
                          children: [
                            const MuslimnEmblem(size: 168),
                            const SizedBox(height: 8),
                            Text(
                              l10n.appName,
                              textDirection: TextDirection.rtl,
                              style: type.display.copyWith(
                                fontSize: 52,
                                letterSpacing: 0,
                              ),
                            ),
                            if (error != null)
                              Text(
                                '$error',
                                textAlign: TextAlign.center,
                                style: type.bodySmall.copyWith(color: c.muted),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

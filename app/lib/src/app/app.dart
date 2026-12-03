import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../l10n/app_localizations.dart';
import '../data/settings.dart';
import '../features/onboarding/onboarding.dart';
import '../features/shell/shell.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'services.dart';

/// The app root: localization, theme, and the choice between onboarding and the main shell.
class MuslimnApp extends StatelessWidget {
  /// The widest the app's content gets, in logical pixels.
  static const double maxContentWidth = 560;

  const MuslimnApp({
    required this.services,
    this.home,
    this.transparent = false,
    super.key,
  });

  final Services services;

  /// Replaces the first screen. Tests and screenshots use it to open a screen directly.
  final Widget? home;

  /// Paints no ground colour, so a window of any shape can show what is behind it (the macOS menu
  /// bar panel, whose corners and arrow are transparent).
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    final settings = services.settings;
    return ServicesScope(
      services: services,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final seed = settings.language;
          return WidgetsApp(
            title: 'Muslimn',
            debugShowCheckedModeBanner: false,
            color: MuslimnKit.config.primary!,
            locale: seed == null ? null : Locale(seed),
            supportedLocales: L10n.supportedLocales,
            localizationsDelegates: const [
              L10n.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            // `home` needs a route builder. The kit animates its own pages and sheets, so the
            // root route itself does not.
            pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
              settings: settings,
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              pageBuilder: (context, _, _) => builder(context),
            ),
            builder: (context, child) {
              final brightness = switch (settings.theme) {
                ThemeChoice.light => Brightness.light,
                ThemeChoice.dark => Brightness.dark,
                ThemeChoice.system => MediaQuery.platformBrightnessOf(context),
              };
              // On a desktop window or a tablet the app keeps phone proportions, centred,
              // instead of stretching rows across the screen.
              return MuslimnKit(
                brightness: brightness,
                language: MuslimnLang.of(Localizations.localeOf(context)),
                arabicIndicDigits: settings.arabicIndicDigits,
                child: Builder(
                  builder: (context) {
                    final content = Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: maxContentWidth,
                        ),
                        child: child ?? const SizedBox.shrink(),
                      ),
                    );
                    return transparent
                        ? content
                        : ColoredBox(
                            color: context.colors.ground,
                            child: content,
                          );
                  },
                ),
              );
            },
            home: home ?? const _Root(),
          );
        },
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final settings = context.services.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) =>
          settings.onboarded ? const MuslimnShell() : const OnboardingFlow(),
    );
  }
}

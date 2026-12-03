import 'package:muslimn_design/muslimn_design.dart';
import 'package:feeef_ui/feeef_ui.dart' as ui;
import 'package:flutter/widgets.dart';

/// The two scripts' type rules differ (see `design/tokens.json`), so the theme keys them by
/// language instead of inheriting Latin values for Arabic.
enum MuslimnLang {
  ar,
  fr,
  en;

  static MuslimnLang of(Locale locale) => switch (locale.languageCode) {
    'ar' => ar,
    'fr' => fr,
    _ => en,
  };

  bool get isArabic => this == ar;
}

/// Colour roles Muslimn's screens read, taken from the feeef_ui kit's tokens so the app and the kit
/// can never disagree. The kit tints its neutrals toward the primary, so green runs through light
/// and dark.
@immutable
class MuslimnColors {
  const MuslimnColors(this._tokens, this.brightness);

  final ui.ColorTokens _tokens;
  final Brightness brightness;

  bool get isDark => brightness == Brightness.dark;
  Color get ground => _tokens.ground;
  Color get surface => _tokens.surface;
  Color get soft => _tokens.surfaceSoft;
  Color get line => _tokens.line;
  Color get ink => _tokens.ink;
  Color get muted => _tokens.muted;
  Color get primary => _tokens.primary;
  Color get onPrimary => _tokens.onPrimary;
  Color get focus => _tokens.focus;
  Color get success => _tokens.success;
  Color get warn => _tokens.warning;
  Color get danger => _tokens.danger;
  Color get shadow => _tokens.glassShadowColor;

  @override
  bool operator ==(Object other) =>
      other is MuslimnColors &&
      other.brightness == brightness &&
      other._tokens.ink == _tokens.ink &&
      other._tokens.primary == _tokens.primary &&
      other._tokens.ground == _tokens.ground;

  @override
  int get hashCode => Object.hash(brightness, _tokens.ink, _tokens.primary);
}

/// Text roles from the token scale. One weight per role: 200 for display, 300 for reading,
/// 500 for labels. Arabic gets its own, taller sizes and line heights.
@immutable
class MuslimnType {
  MuslimnType._(this.lang, Color ink, Color muted)
    : display = _style(lang, 44, 1.4, 40, 1.15, FontWeight.w200, ink),
      headline = _style(lang, 30, 1.45, 28, 1.2, FontWeight.w200, ink),
      title = _style(lang, 22, 1.5, 20, 1.3, FontWeight.w300, ink),
      body = _style(lang, 17, 1.75, 16, 1.5, FontWeight.w300, ink),
      bodySmall = _style(lang, 15, 1.7, 14, 1.5, FontWeight.w300, ink),
      label = _style(lang, 14, 1.5, 13, 1.3, FontWeight.w500, ink),
      caption = _style(lang, 13, 1.6, 12, 1.4, FontWeight.w300, muted);

  factory MuslimnType.forLang(MuslimnLang lang, MuslimnColors colors) =>
      MuslimnType._(lang, colors.ink, colors.muted);

  final MuslimnLang lang;
  final TextStyle display;
  final TextStyle headline;
  final TextStyle title;
  final TextStyle body;
  final TextStyle bodySmall;
  final TextStyle label;
  final TextStyle caption;

  static TextStyle _style(
    MuslimnLang lang,
    double arSize,
    double arHeight,
    double latinSize,
    double latinHeight,
    FontWeight weight,
    Color color,
  ) {
    final arabic = lang.isArabic;
    return TextStyle(
      fontFamily: MuslimnFonts.ui,
      package: MuslimnFonts.package,
      fontWeight: weight,
      fontSize: arabic ? arSize : latinSize,
      height: arabic ? arHeight : latinHeight,
      // Never track Arabic: it breaks the joins.
      letterSpacing: arabic ? 0 : latinSize * 0.01,
      color: color,
    );
  }

  /// Quran text at the reader's [step] (0..3 → 24, 28, 34, 40). Regular weight only, and a
  /// line height of at least 2.0 so marks above and below never touch the next line.
  TextStyle quran(int step, Color color) {
    const sizes = [24.0, 28.0, 34.0, 40.0];
    const heights = [2.0, 2.1, 2.2, 2.3];
    final i = step.clamp(0, 3);
    return TextStyle(
      fontFamily: MuslimnFonts.quran,
      package: MuslimnFonts.package,
      fontWeight: FontWeight.w400,
      fontSize: sizes[i],
      height: heights[i],
      // Never track Arabic, whatever the surrounding text style does in fr and en.
      letterSpacing: 0,
      color: color,
    );
  }
}

/// Everything a widget needs to look like Muslimn: palette, type, language and numerals.
@immutable
class MuslimnThemeData {
  MuslimnThemeData({
    required this.colors,
    required this.lang,
    required this.arabicIndicDigits,
  }) : type = MuslimnType.forLang(lang, colors);

  final MuslimnColors colors;
  final MuslimnLang lang;

  /// Whether digits render as Arabic-Indic (٠-٩). Applies to Arabic only.
  final bool arabicIndicDigits;
  final MuslimnType type;

  /// Localizes the digits of [text] if the numeral setting asks for it.
  String digits(String text) =>
      lang.isArabic && arabicIndicDigits ? arabicIndicDigitsOf(text) : text;

  String number(num value) => digits(value.toString());

  @override
  bool operator ==(Object other) =>
      other is MuslimnThemeData &&
      other.colors == colors &&
      other.lang == lang &&
      other.arabicIndicDigits == arabicIndicDigits;

  @override
  int get hashCode => Object.hash(colors, lang, arabicIndicDigits);
}

class MuslimnTheme extends InheritedWidget {
  const MuslimnTheme({required this.data, required super.child, super.key});

  final MuslimnThemeData data;

  static MuslimnThemeData of(BuildContext context) {
    final theme = context.dependOnInheritedWidgetOfExactType<MuslimnTheme>();
    assert(theme != null, 'No MuslimnTheme above this context');
    return theme!.data;
  }

  @override
  bool updateShouldNotify(MuslimnTheme old) => data != old.data;
}

extension MuslimnContext on BuildContext {
  MuslimnThemeData get muslimn => MuslimnTheme.of(this);
  MuslimnColors get colors => MuslimnTheme.of(this).colors;
  MuslimnType get type => MuslimnTheme.of(this).type;
}

/// The shell's one spacing unit and shared radii. Gaps between window, bar, panel and sidebar
/// are all [gap], so nothing floats at a different distance from the edge.
abstract final class Metrics {
  static const double gap = 8;
  static const double tool = 44;
  static const double control = 36;
  static const double row = 54;
  static const double rowDense = 46;
  static const double panelRadius = 24;
  static const double smallRadius = 12;
  static const double iconDense = 16;
  static const double icon = 20;
  static const double iconBar = 24;
}

/// [text] with 0-9 written as ٠-٩. For text built outside the widget tree (notifications).
String arabicIndicDigitsOf(String text) {
  const indic = '٠١٢٣٤٥٦٧٨٩';
  final out = StringBuffer();
  for (final unit in text.runes) {
    final d = unit - 0x30;
    out.writeCharCode(d >= 0 && d <= 9 ? indic.codeUnitAt(d) : unit);
  }
  return out.toString();
}

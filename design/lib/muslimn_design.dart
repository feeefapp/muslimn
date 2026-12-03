/// Muslimn's visual foundation for Flutter: the hairline icon set and the font family names.
///
/// This package registers its fonts. Pass [MuslimnFonts.package] as the `package` of a `TextStyle`
/// (icons already do it), for example
/// `TextStyle(fontFamily: MuslimnFonts.ui, package: MuslimnFonts.package, fontWeight: FontWeight.w300)`.
library;

export 'deen_icons.dart';

/// Font family names registered by this package.
abstract final class MuslimnFonts {
  /// The package that owns the fonts; pass it as `TextStyle.package`.
  static const String package = 'muslimn_design';

  /// UI text: IBM Plex Sans Arabic subset, weights 200, 300 and 500.
  static const String ui = 'DeenSans';

  /// Quran text: Amiri Quran Regular.
  static const String quran = 'AmiriQuran';

  /// The icon font (also referenced by `DeenIcons`).
  static const String icons = 'DeenIcons';
}

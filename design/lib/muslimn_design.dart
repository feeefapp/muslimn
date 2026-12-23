/// Muslimn's visual foundation for Flutter: the hairline icon set and the font family names.
///
/// This package registers its fonts under the full names in [MuslimnFonts]: use them as `fontFamily`
/// alone. `TextStyle.package` would also prefix the kit's font wherever the kit merges a style.
library;

export 'deen_icons.dart';

/// Full font family names registered by this package.
abstract final class MuslimnFonts {
  /// UI text: IBM Plex Sans Arabic subset, weights 200, 300 and 500.
  static const String ui = 'packages/muslimn_design/DeenSans';

  /// Quran text: Amiri Quran Regular.
  static const String quran = 'packages/muslimn_design/AmiriQuran';

  /// The icon font (also referenced by `DeenIcons`).
  static const String icons = 'packages/muslimn_design/DeenIcons';
}

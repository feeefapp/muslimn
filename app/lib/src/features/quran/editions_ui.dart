import 'package:flutter/widgets.dart';

import '../../app/services.dart';
import '../../data/edition_repository.dart';
import '../../ui/format.dart';

/// Which edition the person reads, resolved against what is actually installed.
extension EditionChoice on BuildContext {
  /// The translation pack to show under ayat, or null for none. Follows the app language until the
  /// person picks one (or `None`); an edition that is not installed is never returned.
  String? get translationId {
    final settings = services.settings;
    final chosen = settings.translation;
    final id = chosen == null
        ? services.editions.defaultTranslationFor(languageCode)
        : (chosen.isEmpty ? null : chosen);
    if (id == null) return null;
    final edition = services.editions.edition(id);
    return edition?.kind == EditionKind.translation ? id : null;
  }

  /// The tafsir pack the ayah sheet shows, or null if none is installed.
  String? get tafsirId {
    final id = services.settings.tafsir;
    final edition = services.editions.edition(id);
    if (edition?.kind == EditionKind.tafsir) return id;
    final all = services.editions.available(EditionKind.tafsir);
    return all.isEmpty ? null : all.first.id;
  }
}

/// Text direction of an edition's language.
TextDirection editionDirection(Edition edition) =>
    edition.language == 'ar' ? TextDirection.rtl : TextDirection.ltr;

import '../engine/engine.dart';
import 'quran_repository.dart';

/// A text in the three app languages; anything but `ar` and `fr` reads as English.
class Localized {
  const Localized({required this.ar, required this.en, required this.fr});

  factory Localized.fromJson(Map<String, dynamic> j) => Localized(
    ar: j['ar'] as String,
    en: j['en'] as String,
    fr: j['fr'] as String,
  );

  final String ar;
  final String en;
  final String fr;

  String of(String language) => switch (language) {
    'ar' => ar,
    'fr' => fr,
    _ => en,
  };
}

/// A group of adhkar: morning and evening, after the prayer...
class AdhkarSection {
  const AdhkarSection({required this.id, required this.title});

  factory AdhkarSection.fromJson(Map<String, dynamic> j) => AdhkarSection(
    id: j['id'] as String,
    title: Localized.fromJson(j['title'] as Map<String, dynamic>),
  );

  final String id;
  final Localized title;
}

/// One dhikr or dua. Its text is the Quran's (`quran` is `[surah, from, to]`, read from the base
/// pack) or an Arabic text cut from a hadith (`source` says which).
class AdhkarItem {
  const AdhkarItem({
    required this.id,
    required this.section,
    required this.count,
    required this.title,
    this.note,
    this.quran,
    this.text,
    this.sourcePack,
    this.sourceNumber,
  });

  factory AdhkarItem.fromJson(Map<String, dynamic> j) {
    final source = j['source'] as Map<String, dynamic>?;
    return AdhkarItem(
      id: j['id'] as String,
      section: j['section'] as String,
      count: j['count'] as int,
      title: Localized.fromJson(j['title'] as Map<String, dynamic>),
      note: j['note'] == null
          ? null
          : Localized.fromJson(j['note'] as Map<String, dynamic>),
      quran: (j['quran'] as List<dynamic>?)?.cast<int>(),
      text: j['text'] as String?,
      sourcePack: source?['pack'] as String?,
      sourceNumber: source?['number'] as int?,
    );
  }

  final String id;
  final String section;

  /// How many times it is said.
  final int count;
  final Localized title;
  final Localized? note;
  final List<int>? quran;
  final String? text;
  final String? sourcePack;
  final int? sourceNumber;
}

/// The adhkar pack, read through the Rust core. Absent (a build made without `make app-pack`)
/// means no sections, and the library simply does not show the list.
class AdhkarRepository {
  AdhkarRepository(this._engine, this._quran);

  final Engine _engine;
  final QuranRepository _quran;

  static const packId = 'adhkar';

  List<AdhkarSection>? _sections;
  final Map<String, List<AdhkarItem>> _items = {};

  List<AdhkarSection> sections() => _sections ??= _loadSections();

  List<AdhkarSection> _loadSections() {
    try {
      return [
        for (final s in _engine.call('adhkar.sections', {
          'pack': packId,
        }) as List<dynamic>)
          AdhkarSection.fromJson(s as Map<String, dynamic>),
      ];
    } on EngineException {
      return const [];
    }
  }

  List<AdhkarItem> items(String section) => _items.putIfAbsent(
    section,
    () => [
      for (final i in _engine.call('adhkar.items', {
        'pack': packId,
        'section': section,
      }) as List<dynamic>)
        AdhkarItem.fromJson(i as Map<String, dynamic>),
    ],
  );

  /// The Arabic text to show: the hadith excerpt, or the ayat of the Quran reference.
  String arabic(AdhkarItem item) {
    final ref = item.quran;
    if (ref == null) return item.text ?? '';
    final [surah, from, to] = ref;
    return _quran
        .ayat(surah)
        .where((a) => a.number >= from && a.number <= to)
        .map((a) => a.text)
        .join(' ');
  }
}

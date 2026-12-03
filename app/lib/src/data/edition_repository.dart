import '../engine/engine.dart';

/// What an edition is: a translation or a tafsir.
enum EditionKind { translation, tafsir }

/// One bundled edition: its pack id, kind and language, and the credit line its licence requires.
class Edition {
  const Edition({
    required this.id,
    required this.kind,
    required this.language,
    required this.title,
    required this.attribution,
  });

  final String id;
  final EditionKind kind;

  /// `fr`, `en`, `ar`.
  final String language;

  /// The edition's name, as its source publishes it.
  final String title;

  /// The credit line to show wherever the edition's text is shown.
  final String attribution;
}

/// One text of an edition: the words about ayat [firstAyah]..[lastAyah] of [surah].
class EditionEntry {
  const EditionEntry({
    required this.surah,
    required this.firstAyah,
    required this.lastAyah,
    required this.text,
    this.footnotes,
  });

  factory EditionEntry.fromJson(Map<String, dynamic> json) => EditionEntry(
    surah: json['surah'] as int,
    firstAyah: json['first_ayah'] as int,
    lastAyah: json['last_ayah'] as int,
    text: json['text'] as String,
    footnotes: json['footnotes'] as String?,
  );

  final int surah;
  final int firstAyah;
  final int lastAyah;
  final String text;
  final String? footnotes;

  bool get coversSeveral => lastAyah > firstAyah;
}

/// A search result in an edition.
class EditionHit {
  const EditionHit({required this.entry, required this.spans});

  final EditionEntry entry;

  /// Matched character ranges in `entry.text`, for highlighting.
  final List<(int, int)> spans;
}

/// Translations and tafsir, read through the Rust core. Like the Quran they are local and
/// synchronous. Only editions whose pack opened are offered, so a build without them just shows
/// fewer choices.
class EditionRepository {
  EditionRepository(this._engine);

  final Engine _engine;

  /// Pack ids the app bundles (see `make editions`).
  static const bundledIds = [
    'tr-fr-hamidullah',
    'tr-en-saheeh',
    'tafsir-ar-muyassar',
  ];

  final Map<String, Edition?> _editions = {};
  final Map<(String, int), List<EditionEntry>> _surahs = {};

  /// The edition with this pack id, or null if it is not installed.
  Edition? edition(String id) => _editions.putIfAbsent(id, () => _load(id));

  /// Every available edition of [kind], in the bundled order.
  List<Edition> available(EditionKind kind) => [
    for (final id in bundledIds)
      if (edition(id) case final e? when e.kind == kind) e,
  ];

  /// The translation to offer by default for an app language: French and English have one, Arabic
  /// readers start with none (the tafsir serves them).
  String? defaultTranslationFor(String language) => switch (language) {
    'fr' => 'tr-fr-hamidullah',
    'en' => 'tr-en-saheeh',
    _ => null,
  };

  Edition? _load(String id) {
    try {
      final info = _engine.call('pack.info', {'pack': id}) as Map;
      final manifest = info['manifest'] as Map;
      final kind = switch (manifest['kind']) {
        'translation' => EditionKind.translation,
        'tafsir' => EditionKind.tafsir,
        _ => null,
      };
      if (kind == null) return null;
      final sources = manifest['sources'] as List<dynamic>;
      final source = sources.isEmpty ? null : sources.first as Map;
      return Edition(
        id: id,
        kind: kind,
        language: (manifest['language'] as String?) ?? 'ar',
        title: (source?['name'] as String?) ?? id,
        attribution:
            (info['license_notice'] as String?) ??
            (source?['attribution'] as String?) ??
            '',
      );
    } on EngineException {
      return null;
    }
  }

  /// The text of [pack] that covers ayah [number] of [surah], or null when it has none.
  EditionEntry? entry(String pack, int surah, int number) {
    final json = _engine.call('edition.entry', {
      'pack': pack,
      'surah': surah,
      'number': number,
    });
    return json == null
        ? null
        : EditionEntry.fromJson(json as Map<String, dynamic>);
  }

  /// All entries of [pack] for [surah], cached: a reader shows a translation under every ayah.
  List<EditionEntry> surah(String pack, int surah) => _surahs.putIfAbsent(
    (pack, surah),
    () => [
      for (final e in _engine.call('edition.surah', {
        'pack': pack,
        'surah': surah,
      }) as List<dynamic>)
        EditionEntry.fromJson(e as Map<String, dynamic>),
    ],
  );

  /// Search-as-you-type inside one edition.
  List<EditionHit> search(String pack, String query, {int limit = 30}) {
    if (query.trim().isEmpty) return const [];
    return [
      for (final h in _engine.call('edition.search', {
        'pack': pack,
        'query': query,
        'limit': limit,
      }) as List<dynamic>)
        EditionHit(
          entry: EditionEntry.fromJson(
            (h as Map<String, dynamic>)['entry'] as Map<String, dynamic>,
          ),
          spans: [
            for (final s in h['spans'] as List<dynamic>)
              ((s as List<dynamic>)[0] as int, s[1] as int),
          ],
        ),
    ];
  }
}

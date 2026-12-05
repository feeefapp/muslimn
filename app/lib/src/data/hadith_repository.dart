import '../engine/engine.dart';

/// One hadith collection (a book), as an installed pack describes it.
class HadithCollection {
  const HadithCollection({
    required this.id,
    required this.count,
    required this.attribution,
  });

  /// Pack id, `hadith-bukhari`.
  final String id;

  /// How many hadith it holds.
  final int count;

  /// The credit line the licence requires, shown wherever the text is.
  final String attribution;

  /// Name by language code (`ar`, `fr`, anything else is English).
  String name(String language) {
    final names = HadithRepository.names[id];
    if (names == null) return id;
    return names[language] ?? names['en']!;
  }
}

/// One hadith: its number in the collection and its Arabic text.
class HadithEntry {
  const HadithEntry({required this.number, required this.text});

  factory HadithEntry.fromJson(Map<String, dynamic> json) =>
      HadithEntry(number: json['number'] as int, text: json['text'] as String);

  final int number;
  final String text;
}

/// A search result: the hadith and the matched character ranges in its text.
class HadithHit {
  const HadithHit({required this.entry, required this.spans});

  final HadithEntry entry;
  final List<(int, int)> spans;
}

/// The hadith collections, read through the Rust core. Local and synchronous like the Quran. Only
/// collections whose pack opened are offered. Every hadith is ungraded: no licensed source of
/// grades is bundled, and the UI says so.
class HadithRepository {
  HadithRepository(this._engine);

  final Engine _engine;

  /// Packs the app bundles, in reading order. Musnad Ahmad (52 MB installed) is not bundled; it is
  /// listed here so it appears once installed.
  static const bundledIds = [
    'hadith-bukhari',
    'hadith-muslim',
    'hadith-abudawud',
    'hadith-tirmidhi',
    'hadith-nasai',
    'hadith-ibnmajah',
    'hadith-malik',
    'hadith-darimi',
  ];

  static const knownIds = [...bundledIds, 'hadith-ahmad'];

  static const names = <String, Map<String, String>>{
    'hadith-bukhari': {
      'ar': 'صحيح البخاري',
      'en': 'Sahih al-Bukhari',
      'fr': 'Sahih al-Boukhari',
    },
    'hadith-muslim': {
      'ar': 'صحيح مسلم',
      'en': 'Sahih Muslim',
      'fr': 'Sahih Mouslim',
    },
    'hadith-abudawud': {
      'ar': 'سنن أبي داود',
      'en': 'Sunan Abi Dawud',
      'fr': 'Sunan Abi Dawoud',
    },
    'hadith-tirmidhi': {
      'ar': 'جامع الترمذي',
      'en': 'Jami at-Tirmidhi',
      'fr': 'Jami at-Tirmidhi',
    },
    'hadith-nasai': {
      'ar': 'سنن النسائي',
      'en': "Sunan an-Nasa'i",
      'fr': "Sunan an-Nasa'i",
    },
    'hadith-ibnmajah': {
      'ar': 'سنن ابن ماجه',
      'en': 'Sunan Ibn Majah',
      'fr': 'Sunan Ibn Majah',
    },
    'hadith-malik': {
      'ar': 'موطأ مالك',
      'en': 'Muwatta Malik',
      'fr': 'Muwatta Malik',
    },
    'hadith-darimi': {
      'ar': 'سنن الدارمي',
      'en': 'Sunan ad-Darimi',
      'fr': 'Sunan ad-Darimi',
    },
    'hadith-ahmad': {
      'ar': 'مسند أحمد',
      'en': 'Musnad Ahmad',
      'fr': 'Musnad Ahmad',
    },
  };

  final Map<String, HadithCollection?> _collections = {};

  /// The collection with this pack id, or null if it is not installed.
  HadithCollection? collection(String id) =>
      _collections.putIfAbsent(id, () => _load(id));

  /// Every installed collection, in reading order.
  List<HadithCollection> available() => [
    for (final id in knownIds) ?collection(id),
  ];

  HadithCollection? _load(String id) {
    try {
      final info = _engine.call('pack.info', {'pack': id}) as Map;
      final manifest = info['manifest'] as Map;
      if (manifest['kind'] != 'hadith') return null;
      final counts = manifest['counts'] as Map;
      return HadithCollection(
        id: id,
        count: (counts['hadith'] as num).toInt(),
        attribution: (info['license_notice'] as String?) ?? '',
      );
    } on EngineException {
      return null;
    }
  }

  /// The hadith numbered [number], or null when the collection has none.
  HadithEntry? get(String pack, int number) {
    final json = _engine.call('hadith.get', {'pack': pack, 'number': number});
    return json == null
        ? null
        : HadithEntry.fromJson(json as Map<String, dynamic>);
  }

  /// Up to [limit] hadith from number [from] on.
  List<HadithEntry> range(String pack, {int from = 1, int limit = 40}) => [
    for (final h in _engine.call('hadith.range', {
      'pack': pack,
      'from': from,
      'limit': limit,
    }) as List<dynamic>)
      HadithEntry.fromJson(h as Map<String, dynamic>),
  ];

  /// Search-as-you-type inside one collection.
  List<HadithHit> search(String pack, String query, {int limit = 30}) {
    if (query.trim().isEmpty) return const [];
    return [
      for (final h in _engine.call('hadith.search', {
        'pack': pack,
        'query': query,
        'limit': limit,
      }) as List<dynamic>)
        HadithHit(
          entry: HadithEntry.fromJson(
            (h as Map<String, dynamic>)['hadith'] as Map<String, dynamic>,
          ),
          spans: [
            for (final s in h['spans'] as List<dynamic>)
              ((s as List<dynamic>)[0] as int, s[1] as int),
          ],
        ),
    ];
  }
}

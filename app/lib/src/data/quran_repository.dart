import '../engine/engine.dart';
import 'models.dart';

/// The Quran as the base pack holds it, read through the Rust core. Everything here is local and
/// synchronous: a call takes well under a millisecond.
class QuranRepository {
  QuranRepository(this._engine);

  final Engine _engine;
  List<Surah>? _surahs;
  final Map<int, List<Ayah>> _surahCache = {};
  PackInfo? _info;

  List<Surah> surahs() => _surahs ??= [
    for (final s in _engine.call('quran.surahs') as List<dynamic>)
      Surah.fromJson(s as Map<String, dynamic>),
  ];

  Surah surah(int id) => surahs()[id - 1];

  /// All ayat of a surah, in order. Surahs are cached: the longest has 286 ayat.
  List<Ayah> ayat(int surah) => _surahCache.putIfAbsent(
    surah,
    () => _ayat('quran.surah', {'surah': surah}),
  );

  /// The ayat on a Madinah mushaf page (1..604).
  List<Ayah> page(int page) => _ayat('quran.page', {'page': page});

  /// The ayat of a juz (1..30).
  List<Ayah> juz(int juz) => _ayat('quran.juz', {'juz': juz});

  Ayah ayah(int surah, int number) => Ayah.fromJson(
    _engine.call('quran.ayah', {'surah': surah, 'number': number})
        as Map<String, dynamic>,
  );

  /// Search-as-you-type over the Arabic text. Marks, alef forms and Persian letters are ignored.
  List<SearchHit> search(String query, {int limit = 30}) {
    if (query.trim().isEmpty) return const [];
    return [
      for (final h in _engine.call('quran.search', {
        'query': query,
        'limit': limit,
      }) as List<dynamic>)
        SearchHit.fromJson(h as Map<String, dynamic>),
    ];
  }

  PackInfo info() => _info ??= PackInfo.fromJson(
    _engine.call('pack.info') as Map<String, dynamic>,
  );

  /// The first ayah of each juz, for the juz list.
  Ayah juzStart(int n) => juz(n).first;

  List<Ayah> _ayat(String method, Map<String, Object?> params) => [
    for (final a in _engine.call(method, params) as List<dynamic>)
      Ayah.fromJson(a as Map<String, dynamic>),
  ];
}

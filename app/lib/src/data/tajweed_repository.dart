import '../engine/engine.dart';

/// The families of tajweed rules the reader colours; several rules share one colour.
enum TajweedGroup { madd, ghunnah, idghaam, ikhfa, iqlab, qalqalah, silent }

/// A range of an ayah's text that follows a rule. Offsets are UTF-16 units, which equal the
/// code points the data uses for Arabic.
class TajweedMark {
  const TajweedMark(this.group, this.start, this.end);

  final TajweedGroup group;
  final int start;
  final int end;
}

/// The group a rule belongs to (`madd_246`, `idghaam_shafawi`...); unknown rules are dropped.
TajweedGroup? tajweedGroup(String rule) {
  if (rule.startsWith('madd')) return TajweedGroup.madd;
  if (rule.startsWith('idghaam')) return TajweedGroup.idghaam;
  if (rule.startsWith('ikhfa')) return TajweedGroup.ikhfa;
  return switch (rule) {
    'ghunnah' => TajweedGroup.ghunnah,
    'iqlab' => TajweedGroup.iqlab,
    'qalqalah' => TajweedGroup.qalqalah,
    'hamzat_wasl' || 'lam_shamsiyyah' || 'silent' => TajweedGroup.silent,
    _ => null,
  };
}

/// Tajweed marks from the tajweed pack, read a surah at a time.
class TajweedRepository {
  TajweedRepository(this._engine);

  final Engine _engine;

  static const packId = 'tajweed-hafs';

  final Map<int, Map<int, List<TajweedMark>>> _surahs = {};
  bool? _available;

  /// Whether the pack is installed.
  bool get available => _available ??= _probe();

  bool _probe() {
    try {
      _engine.call('tajweed.surah', {'pack': packId, 'surah': 1});
      return true;
    } on EngineException {
      return false;
    }
  }

  /// The marks of one ayah, in text order; empty when the pack is missing.
  List<TajweedMark> marks(int surah, int ayah) =>
      _surah(surah)[ayah] ?? const [];

  Map<int, List<TajweedMark>> _surah(int surah) =>
      _surahs.putIfAbsent(surah, () {
        try {
          final j = _engine.call('tajweed.surah', {
            'pack': packId,
            'surah': surah,
          }) as Map<String, dynamic>;
          final rules = (j['rules'] as List<dynamic>).cast<String>();
          final out = <int, List<TajweedMark>>{};
          for (final e in (j['ayat'] as Map<String, dynamic>).entries) {
            final marks = <TajweedMark>[];
            for (final m in e.value as List<dynamic>) {
              final [rule, start, end] = (m as List<dynamic>).cast<int>();
              final group = tajweedGroup(rules[rule]);
              if (group != null) marks.add(TajweedMark(group, start, end));
            }
            out[int.parse(e.key)] = marks;
          }
          return out;
        } on EngineException {
          return const {};
        }
      });
}

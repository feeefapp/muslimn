import 'package:flutter/foundation.dart';

/// Where a surah was revealed.
enum Revelation {
  meccan,
  medinan;

  static Revelation parse(String v) => v == 'medinan' ? medinan : meccan;
}

@immutable
class Surah {
  const Surah({
    required this.id,
    required this.nameAr,
    required this.nameTranslit,
    required this.nameMeaning,
    required this.revelation,
    required this.revelationOrder,
    required this.ayahCount,
  });

  factory Surah.fromJson(Map<String, dynamic> j) => Surah(
    id: j['id'] as int,
    nameAr: j['name_ar'] as String,
    nameTranslit: j['name_translit'] as String,
    nameMeaning: j['name_meaning'] as String,
    revelation: Revelation.parse(j['place'] as String),
    revelationOrder: j['revelation_order'] as int,
    ayahCount: j['ayah_count'] as int,
  );

  final int id;
  final String nameAr;
  final String nameTranslit;
  final String nameMeaning;
  final Revelation revelation;
  final int revelationOrder;
  final int ayahCount;

  /// Surah 9 is the only one that starts without the basmala.
  bool get hasBasmala => id != 9;
}

@immutable
class Ayah {
  const Ayah({
    required this.surah,
    required this.number,
    required this.ordinal,
    required this.juz,
    required this.hizbQuarter,
    required this.page,
    required this.sajdah,
    required this.text,
  });

  factory Ayah.fromJson(Map<String, dynamic> j) => Ayah(
    surah: j['surah'] as int,
    number: j['number'] as int,
    ordinal: j['ordinal'] as int,
    juz: j['juz'] as int,
    hizbQuarter: j['hizb_quarter'] as int,
    page: j['page'] as int,
    sajdah: j['sajdah'] as String?,
    text: j['text'] as String,
  );

  final int surah;
  final int number;
  final int ordinal;
  final int juz;
  final int hizbQuarter;
  final int page;

  /// `recommended` or `obligatory` when this ayah has a prostration.
  final String? sajdah;
  final String text;

  /// `surah:number`, the key for bookmarks and the reading position.
  String get key => '$surah:$number';
}

/// A search result: the ayah, its rank, and the character ranges of the matched words.
@immutable
class SearchHit {
  const SearchHit({
    required this.ayah,
    required this.rank,
    required this.spans,
  });

  factory SearchHit.fromJson(Map<String, dynamic> j) => SearchHit(
    ayah: Ayah.fromJson(j['ayah'] as Map<String, dynamic>),
    rank: (j['rank'] as num).toDouble(),
    spans: [
      for (final s in j['spans'] as List<dynamic>)
        (((s as List<dynamic>)[0]) as int, (s[1]) as int),
    ],
  );

  final Ayah ayah;
  final double rank;

  /// `(start, end)` UTF-16 offsets into [Ayah.text], end exclusive.
  final List<(int, int)> spans;
}

/// One dataset behind an installed pack, with the credit its license requires.
@immutable
class SourceInfo {
  const SourceInfo({
    required this.id,
    required this.name,
    required this.license,
    required this.attribution,
  });

  factory SourceInfo.fromJson(Map<String, dynamic> j) => SourceInfo(
    id: j['id'] as String,
    name: j['name'] as String,
    license: j['license'] as String,
    attribution: j['attribution'] as String?,
  );

  final String id;
  final String name;
  final String license;
  final String? attribution;
}

/// What the app shows about the installed base pack.
@immutable
class PackInfo {
  const PackInfo({
    required this.id,
    required this.version,
    required this.ayahCount,
    required this.sources,
    required this.basmala,
    required this.licenseNotice,
  });

  factory PackInfo.fromJson(Map<String, dynamic> j) {
    final manifest = j['manifest'] as Map<String, dynamic>;
    final counts = manifest['counts'] as Map<String, dynamic>;
    return PackInfo(
      id: manifest['id'] as String,
      version: manifest['version'] as String,
      ayahCount: (counts['ayat'] as num?)?.toInt() ?? 0,
      sources: [
        for (final s in manifest['sources'] as List<dynamic>)
          SourceInfo.fromJson(s as Map<String, dynamic>),
      ],
      basmala: j['basmala'] as String?,
      licenseNotice: j['license_notice'] as String?,
    );
  }

  final String id;
  final String version;
  final int ayahCount;
  final List<SourceInfo> sources;

  /// The basmala that opens surahs 2 to 114 except 9, stored once in the pack.
  final String? basmala;

  /// The upstream copyright block, shown unchanged in About.
  final String? licenseNotice;
}

/// A city from the bundled GeoNames list.
@immutable
class Place {
  const Place({
    required this.id,
    required this.en,
    required this.fr,
    required this.ar,
    required this.latitude,
    required this.longitude,
    required this.country,
    required this.timezone,
    required this.population,
  });

  factory Place.fromJson(Map<String, dynamic> j) => Place(
    id: j['id'] as int,
    en: j['en'] as String,
    fr: j['fr'] as String,
    ar: j['ar'] as String,
    latitude: (j['lat'] as num).toDouble(),
    longitude: (j['lon'] as num).toDouble(),
    country: j['country'] as String,
    timezone: j['tz'] as String,
    population: (j['population'] as num?)?.toInt() ?? 0,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'en': en,
    'fr': fr,
    'ar': ar,
    'lat': latitude,
    'lon': longitude,
    'country': country,
    'tz': timezone,
    'population': population,
  };

  final int id;
  final String en;
  final String fr;
  final String ar;
  final double latitude;
  final double longitude;
  final String country;
  final String timezone;
  final int population;

  /// The name in the reader's language; Arabic falls back to Latin when GeoNames has no entry.
  String name(String languageCode) => switch (languageCode) {
    'ar' => ar.isNotEmpty ? ar : en,
    'fr' => fr,
    _ => en,
  };

  @override
  bool operator ==(Object other) => other is Place && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A signed-in Feeef account, cached so the app can greet the user offline.
@immutable
class Profile {
  const Profile({required this.name, required this.email, this.photoUrl});

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    name: j['name'] as String?,
    email: j['email'] as String? ?? '',
    photoUrl: j['photoUrl'] as String?,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'email': email,
    'photoUrl': photoUrl,
  };

  final String? name;
  final String email;
  final String? photoUrl;

  String get display =>
      (name != null && name!.trim().isNotEmpty) ? name!.trim() : email;
}

enum Prayer { fajr, sunrise, dhuhr, asr, maghrib, isha }

/// One calculation method and the angles it publishes.
@immutable
class MethodInfo {
  const MethodInfo({
    required this.id,
    required this.fajrAngle,
    this.ishaAngle,
    this.ishaMinutesAfterMaghrib,
  });

  factory MethodInfo.fromJson(Map<String, dynamic> j) {
    final params = j['params'] as Map<String, dynamic>;
    final isha = params['isha'] as Map<String, dynamic>;
    return MethodInfo(
      id: j['id'] as String,
      fajrAngle: (params['fajr_angle'] as num).toDouble(),
      ishaAngle: (isha['angle'] as num?)?.toDouble(),
      ishaMinutesAfterMaghrib: (isha['after_maghrib'] as num?)?.toInt(),
    );
  }

  final String id;
  final double fajrAngle;

  /// Sun depression for Isha, or null when Isha is a fixed delay after Maghrib.
  final double? ishaAngle;
  final int? ishaMinutesAfterMaghrib;
}

@immutable
class Qibla {
  const Qibla({
    required this.bearing,
    required this.distanceKm,
    required this.declination,
    required this.atKaaba,
  });

  factory Qibla.fromJson(Map<String, dynamic> j) => Qibla(
    bearing: (j['bearing_deg'] as num).toDouble(),
    distanceKm: (j['distance_m'] as num).toDouble() / 1000,
    declination: (j['declination_deg'] as num).toDouble(),
    atKaaba: j['at_kaaba'] as bool,
  );

  /// True-north bearing to the Kaaba, degrees clockwise.
  final double bearing;
  final double distanceKm;

  /// Magnetic declination at the place, degrees east of true north.
  final double declination;
  final bool atKaaba;

  /// The bearing a magnetic compass should point at.
  double get magneticBearing => (bearing - declination) % 360;
}

/// A date in the Hijri calendar as the core's tabular civil rule gives it. A rule, not an
/// announcement: a country may start a month a day earlier or later.
@immutable
class HijriDate {
  const HijriDate({required this.year, required this.month, required this.day});

  factory HijriDate.fromJson(Map<String, dynamic> j) => HijriDate(
    year: j['year'] as int,
    month: j['month'] as int,
    day: j['day'] as int,
  );

  final int year;

  /// 1 (Muharram) to 12 (Dhu al-Hijjah).
  final int month;
  final int day;

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);
}

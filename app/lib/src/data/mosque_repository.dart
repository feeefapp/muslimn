import '../engine/engine.dart';

/// A mosque from OpenStreetMap, with its distance and direction from the point asked about.
class NearMosque {
  const NearMosque({
    required this.osm,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    required this.bearing,
    this.name,
    this.nameAr,
    this.nameFr,
    this.nameEn,
  });

  factory NearMosque.fromJson(Map<String, dynamic> j) => NearMosque(
    osm: j['osm'] as String,
    latitude: (j['lat'] as num).toDouble(),
    longitude: (j['lon'] as num).toDouble(),
    distanceMeters: (j['distance_m'] as num).toDouble(),
    bearing: (j['bearing_deg'] as num).toDouble(),
    name: j['name'] as String?,
    nameAr: j['name_ar'] as String?,
    nameFr: j['name_fr'] as String?,
    nameEn: j['name_en'] as String?,
  );

  /// `node/123` or `way/456`: where the feature lives on openstreetmap.org.
  final String osm;
  final double latitude;
  final double longitude;
  final double distanceMeters;

  /// Degrees clockwise from true north, from the query point to the mosque.
  final double bearing;
  final String? name;
  final String? nameAr;
  final String? nameFr;
  final String? nameEn;

  /// The name in the reader's language, else any name the map has; null when it has none.
  String? displayName(String language) {
    final preferred = switch (language) {
      'ar' => nameAr,
      'fr' => nameFr,
      _ => nameEn,
    };
    return preferred ?? name ?? nameAr ?? nameFr ?? nameEn;
  }
}

/// The mosques pack: the nearest mosques to a point, found offline.
class MosqueRepository {
  MosqueRepository(this._engine);

  final Engine _engine;

  static const packId = 'mosques-dz';

  /// The [limit] nearest mosques within [maxKm] of the point, nearest first. Empty when the pack
  /// is not installed or nothing is in range.
  List<NearMosque> nearest(
    double latitude,
    double longitude, {
    int limit = 20,
    double maxKm = 25,
  }) {
    try {
      return [
        for (final m in _engine.call('mosques.nearest', {
          'pack': packId,
          'lat': latitude,
          'lon': longitude,
          'limit': limit,
          'max_km': maxKm,
        }) as List<dynamic>)
          NearMosque.fromJson(m as Map<String, dynamic>),
      ];
    } on EngineException {
      return const [];
    }
  }
}

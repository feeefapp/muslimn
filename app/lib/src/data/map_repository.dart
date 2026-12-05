import '../engine/engine.dart';

/// What a map feature is.
enum MapLayer { road, coast, place }

/// One road, coast line or place of the offline map.
class MapFeature {
  const MapFeature({
    required this.layer,
    required this.kind,
    required this.points,
    this.name,
    this.nameAr,
    this.nameFr,
  });

  factory MapFeature.fromJson(Map<String, dynamic> j) => MapFeature(
    layer: MapLayer.values[j['layer'] as int],
    kind: j['class'] as int,
    name: j['name'] as String?,
    nameAr: j['name_ar'] as String?,
    nameFr: j['name_fr'] as String?,
    points: [
      for (final p in j['points'] as List<dynamic>)
        ((p as List<dynamic>)[0] as double, p[1] as double),
    ],
  );

  final MapLayer layer;

  /// Roads: 0 motorway, 1 trunk, 2 primary, 3 secondary. Places: 0 city, 1 town, 2 village.
  final int kind;
  final String? name;
  final String? nameAr;
  final String? nameFr;

  /// `(latitude, longitude)` pairs; a place has one.
  final List<(double, double)> points;

  /// The name in the reader's language, else any the map has. OSM often packs several scripts
  /// into `name` ("Alger ⴰⵍⵊⴰⵢⴰⵔ الجزائر"); Tifinagh is dropped because the app has no font for it,
  /// and Arabic is shown only in Arabic.
  String? displayName(String language) {
    final raw = switch (language) {
      'ar' => nameAr ?? name ?? nameFr,
      _ => nameFr ?? name ?? nameAr,
    };
    if (raw == null) return null;
    var text = raw.replaceAll(RegExp('[\u2D30-\u2D7F]+'), ' ');
    if (language != 'ar' && RegExp('[A-Za-z\u00C0-\u024F]').hasMatch(text)) {
      text = text.replaceAll(RegExp('[\u0600-\u06FF]+'), ' ');
    }
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text.isEmpty ? null : text;
  }
}

/// The offline map pack: main roads, coastline and places, read by box.
class MapRepository {
  MapRepository(this._engine);

  final Engine _engine;

  static const packId = 'map-dz';

  /// The features touching the box at [zoom] (fewer at low zoom). Empty when the pack is missing.
  List<MapFeature> features({
    required double south,
    required double west,
    required double north,
    required double east,
    required double zoom,
  }) {
    try {
      return [
        for (final f in _engine.call('map.features', {
          'pack': packId,
          'south': south.clamp(-90, 90),
          'west': west.clamp(-180, 180),
          'north': north.clamp(-90, 90),
          'east': east.clamp(-180, 180),
          'zoom': zoom,
        }) as List<dynamic>)
          MapFeature.fromJson(f as Map<String, dynamic>),
      ];
    } on EngineException {
      return const [];
    }
  }
}

import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

/// The offline city list (GeoNames, CC BY 4.0) behind the place picker.
class Places {
  Places._(this.all, this._countries);

  /// Loads `assets/places.json`.
  static Future<Places> load(AssetBundle bundle) async {
    final raw = jsonDecode(
      await bundle.loadString('assets/places.json'),
    ) as Map<String, dynamic>;
    final fields = (raw['fields'] as List<dynamic>).cast<String>();
    final places = <Place>[
      for (final row in raw['places'] as List<dynamic>)
        Place.fromJson({
          for (var i = 0; i < fields.length; i++)
            fields[i]: (row as List<dynamic>)[i],
        }),
    ];
    final countries = <String, Map<String, String>>{
      for (final e in (raw['countries'] as Map<String, dynamic>).entries)
        e.key: (e.value as Map<String, dynamic>).cast<String, String>(),
    };
    return Places._(places, countries);
  }

  /// Every place, most populous first.
  final List<Place> all;
  final Map<String, Map<String, String>> _countries;

  Place? byId(int id) {
    for (final p in all) {
      if (p.id == id) return p;
    }
    return null;
  }

  String countryName(String code, String languageCode) {
    final names = _countries[code];
    return names?[languageCode] ?? names?['en'] ?? code;
  }

  /// Places whose name in any language starts a word with [query], most populous first.
  /// Empty queries return the biggest cities.
  List<Place> search(String query, {int limit = 40}) {
    final q = _fold(query);
    if (q.isEmpty) return all.take(limit).toList();
    final starts = <Place>[];
    final inside = <Place>[];
    for (final p in all) {
      final names = [_fold(p.en), _fold(p.fr), _fold(p.ar)];
      if (names.any((n) => n.startsWith(q))) {
        starts.add(p);
      } else if (names.any((n) => n.contains(' $q') || n.contains('-$q'))) {
        inside.add(p);
      }
      if (starts.length >= limit) break;
    }
    return [...starts, ...inside].take(limit).toList();
  }

  /// A short list to show before the user types: the biggest cities of [countryCode] when the
  /// device region is known, then the biggest cities in the world.
  List<Place> suggested({String? countryCode, int limit = 12}) {
    final home = countryCode == null
        ? const <Place>[]
        : all
              .where((p) => p.country == countryCode)
              .take(limit ~/ 2 + 2)
              .toList();
    final rest = all.where((p) => !home.contains(p)).take(limit);
    return [...home, ...rest].take(limit).toList();
  }

  /// The place closest to a coordinate, for "use my location" once a fix is available.
  Place nearest(double latitude, double longitude) {
    Place best = all.first;
    var bestDistance = double.infinity;
    for (final p in all) {
      final dLat = p.latitude - latitude;
      final dLon = (p.longitude - longitude) * 0.8;
      final d = dLat * dLat + dLon * dLon;
      if (d < bestDistance) {
        bestDistance = d;
        best = p;
      }
    }
    return best;
  }

  /// Lowercases, strips Latin accents, Arabic marks and alef variants so typing matches loosely.
  static String _fold(String input) {
    const accents = {
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'á': 'a',
      'ã': 'a',
      'å': 'a',
      'ç': 'c',
      'è': 'e',
      'é': 'e',
      'ê': 'e',
      'ë': 'e',
      'ì': 'i',
      'í': 'i',
      'î': 'i',
      'ï': 'i',
      'ñ': 'n',
      'ò': 'o',
      'ó': 'o',
      'ô': 'o',
      'ö': 'o',
      'õ': 'o',
      'ù': 'u',
      'ú': 'u',
      'û': 'u',
      'ü': 'u',
      'ý': 'y',
      'ÿ': 'y',
      'ş': 's',
      'ğ': 'g',
      'ı': 'i',
      'İ': 'i',
      'ł': 'l',
      'ø': 'o',
      'œ': 'oe',
      'ß': 'ss',
    };
    final out = StringBuffer();
    for (final rune in input.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      if (rune >= 0x064B && rune <= 0x065F || rune == 0x0640) {
        continue; // Arabic marks, tatweel.
      }
      if (ch == 'أ' || ch == 'إ' || ch == 'آ' || ch == 'ٱ') {
        out.write('ا');
      } else if (ch == 'ى') {
        out.write('ي');
      } else if (ch == 'ة') {
        out.write('ه');
      } else {
        out.write(accents[ch] ?? ch);
      }
    }
    return out.toString().trim();
  }
}

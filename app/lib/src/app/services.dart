import 'package:flutter/widgets.dart';

import '../audio/audio_controller.dart';
import '../auth/feeef_auth.dart';
import '../data/adhkar_repository.dart';
import '../data/map_repository.dart';
import '../data/mosque_repository.dart';
import '../data/tajweed_repository.dart';
import '../data/ask_service.dart';
import '../data/edition_repository.dart';
import '../data/hadith_repository.dart';
import '../data/places.dart';
import '../data/prayer_service.dart';
import '../data/quran_repository.dart';
import '../data/settings.dart';
import '../engine/engine.dart';
import '../notify/coordinator.dart';

/// Everything the screens read, built once at launch and handed down the tree.
class Services {
  Services({
    required this.engine,
    required this.quran,
    required this.editions,
    required this.hadith,
    required this.adhkar,
    required this.mosques,
    required this.map,
    required this.tajweed,
    required this.ask,
    required this.audio,
    required this.prayer,
    required this.places,
    required this.settings,
    required this.auth,
    required this.now,
    required this.reminders,
    this.headings,
  });

  final Engine engine;
  final QuranRepository quran;

  /// Translations and tafsir.
  final EditionRepository editions;

  /// The hadith collections.
  final HadithRepository hadith;

  /// Adhkar and duas.
  final AdhkarRepository adhkar;

  /// Mosques near a point, from the OpenStreetMap pack.
  final MosqueRepository mosques;

  /// The offline map: roads, coastline, places.
  final MapRepository map;

  /// Tajweed rule ranges over the Quran text.
  final TajweedRepository tajweed;

  /// Looks a question up in the packs.
  final AskService ask;

  /// Recitation: playback and downloads.
  final AudioController audio;
  final PrayerService prayer;
  final Places places;
  final Settings settings;
  final FeeefAuth auth;

  /// Prayer reminders: schedules notifications from the settings.
  final ReminderCoordinator reminders;

  /// The clock. Tests and screenshots pin it.
  final DateTime Function() now;

  /// The device's compass heading in degrees clockwise from magnetic north, when the platform
  /// has a rotation sensor. Null means the qibla screen shows its static dial.
  final Stream<double>? headings;
}

class ServicesScope extends InheritedWidget {
  const ServicesScope({
    required this.services,
    required super.child,
    super.key,
  });

  final Services services;

  /// The services never change after launch, so this does not register a dependency and is safe
  /// to call from `initState`.
  static Services of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<ServicesScope>();
    assert(scope != null, 'No ServicesScope above this context');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(ServicesScope old) => false;
}

extension ServicesContext on BuildContext {
  Services get services => ServicesScope.of(this);
}

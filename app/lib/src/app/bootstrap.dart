import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, debugPrint;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import '../audio/audio_backend.dart';
import '../audio/audio_controller.dart';
import '../auth/feeef_auth.dart';
import '../data/ai_answer.dart';
import '../data/adhkar_repository.dart';
import '../data/ask_service.dart';
import '../data/edition_repository.dart';
import '../data/hadith_repository.dart';
import '../data/map_repository.dart';
import '../data/mosque_repository.dart';
import '../data/places.dart';
import '../data/prayer_service.dart';
import '../data/tajweed_repository.dart';
import '../data/quran_repository.dart';
import '../data/settings.dart';
import '../engine/engine.dart';
import '../notify/coordinator.dart';
import '../notify/reminder.dart';
import '../notify/scheduler.dart';
import 'services.dart';

/// Which signing keys the app trusts for content packs.
class TrustConfig {
  const TrustConfig({this.keys = const [], this.developmentKey = false});

  /// Release builds: the project's public keys (64 hex characters each), passed with
  /// `--dart-define=MUSLIMN_PACK_KEYS=key1,key2`.
  factory TrustConfig.fromEnvironment() => TrustConfig(
    keys: const String.fromEnvironment('MUSLIMN_PACK_KEYS')
        .split(',')
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toList(),
    developmentKey: const bool.fromEnvironment(
      'MUSLIMN_DEV_KEY',
      defaultValue: kDebugMode,
    ),
  );

  final List<String> keys;

  /// Trust the public development key. On by default in debug builds, off in release; either way
  /// only a bridge built with the `dev-key` feature accepts it, and release bridges are not.
  final bool developmentKey;
}

/// Builds the app's services: opens the Rust core, makes sure the base pack is installed and
/// open, loads places and settings. Startup touches no network; audio streams only when the person plays or downloads a recitation.
abstract final class Bootstrap {
  static const String basePackId = 'base';

  static Future<Services> run({
    required Directory supportDir,
    Engine? engine,
    AssetBundle? bundle,
    TrustConfig? trust,
    SharedPreferences? prefs,
    FeeefAuth? auth,
    AiAnswerClient? answers,
    DateTime Function()? now,
    Stream<double>? headings,
    ReminderScheduler? scheduler,
    AudioBackend? audio,
  }) async {
    final core = engine ?? FfiEngine.open();
    final assets = bundle ?? rootBundle;
    tz_data.initializeTimeZones();

    core.call('trust.configure', {
      'keys': (trust ?? TrustConfig.fromEnvironment()).keys,
      'dev': (trust ?? TrustConfig.fromEnvironment()).developmentKey,
    });
    await _ensurePack(
      core,
      assets,
      supportDir,
      id: basePackId,
      db: 'assets/packs/base.db.zst',
      manifest: 'assets/packs/manifest.json',
      signature: 'assets/packs/manifest.sig',
    );
    // The bundled translations, tafsir and hadith collections. A missing one (a build made without `make app-pack`)
    // only means that edition is not offered; the Quran itself never depends on them.
    for (final id in [
      ...EditionRepository.bundledIds,
      ...HadithRepository.bundledIds,
      AdhkarRepository.packId,
      MosqueRepository.packId,
      MapRepository.packId,
      TajweedRepository.packId,
    ]) {
      try {
        await _ensurePack(
          core,
          assets,
          supportDir,
          id: id,
          db: 'assets/editions/$id.db.zst',
          manifest: 'assets/editions/$id.manifest.json',
          signature: 'assets/editions/$id.manifest.sig',
        );
      } on Object catch (e) {
        debugPrint('edition $id unavailable: $e');
      }
    }

    final prayer = PrayerService(core);
    final settings = await Settings.load(
      prefs,
      WidgetsBinding.instance.platformDispatcher.locale.countryCode,
    );
    final clock = now ?? DateTime.now;
    final reminders = ReminderCoordinator(
      settings: settings,
      planner: ReminderPlanner(prayer),
      scheduler: scheduler ?? LocalNotificationScheduler(),
      now: clock,
      deviceLocale: () => WidgetsBinding.instance.platformDispatcher.locale,
    )..start();

    return Services(
      engine: core,
      quran: QuranRepository(core),
      editions: EditionRepository(core),
      hadith: HadithRepository(core),
      adhkar: AdhkarRepository(core, QuranRepository(core)),
      mosques: MosqueRepository(core),
      map: MapRepository(core),
      tajweed: TajweedRepository(core),
      ask: AskService(
        quran: QuranRepository(core),
        editions: EditionRepository(core),
        hadith: HadithRepository(core),
        // Without an injected client the AI summary exists only for a signed-in Feeef account.
        answers:
            answers ??
            ((auth?.available ?? false)
                ? HttpAiAnswers(token: auth!.accessToken)
                : const NoAiAnswers()),
      ),
      audio: _audio(core, settings, supportDir, audio ?? JustAudioBackend()),
      prayer: prayer,
      places: await Places.load(assets),
      settings: settings,
      auth: auth ?? const NoFeeefAuth(),
      now: clock,
      reminders: reminders,
      headings: headings,
    );
  }

  /// The services for the macOS menu bar panel, which runs in a second Flutter engine inside the
  /// same process. It opens only what the panel reads: the core (prayer times, Hijri date), the
  /// places and the settings. It installs no pack and never starts the reminders, which the main
  /// engine owns.
  static Future<Services> runPanel({
    Engine? engine,
    AssetBundle? bundle,
    SharedPreferences? prefs,
    DateTime Function()? now,
  }) async {
    final core = engine ?? FfiEngine.open();
    tz_data.initializeTimeZones();
    final prayer = PrayerService(core);
    final settings = await Settings.load(
      prefs,
      WidgetsBinding.instance.platformDispatcher.locale.countryCode,
    );
    final clock = now ?? DateTime.now;
    return Services(
      engine: core,
      quran: QuranRepository(core),
      editions: EditionRepository(core),
      hadith: HadithRepository(core),
      adhkar: AdhkarRepository(core, QuranRepository(core)),
      mosques: MosqueRepository(core),
      map: MapRepository(core),
      tajweed: TajweedRepository(core),
      ask: AskService(
        quran: QuranRepository(core),
        editions: EditionRepository(core),
        hadith: HadithRepository(core),
      ),
      audio: _audio(
        core,
        settings,
        Directory.systemTemp,
        const SilentBackend(),
      ),
      prayer: prayer,
      places: await Places.load(bundle ?? rootBundle),
      settings: settings,
      auth: const NoFeeefAuth(),
      now: clock,
      reminders: ReminderCoordinator(
        settings: settings,
        planner: ReminderPlanner(prayer),
        scheduler: const IdleScheduler(),
        now: clock,
        deviceLocale: () => WidgetsBinding.instance.platformDispatcher.locale,
      ),
    );
  }

  static AudioController _audio(
    Engine core,
    Settings settings,
    Directory support,
    AudioBackend backend,
  ) {
    final quran = QuranRepository(core);
    return AudioController(
      settings: settings,
      backend: backend,
      root: Directory(p.join(support.path, 'audio')),
      ayahCount: (s) => quran.surah(s).ayahCount,
    );
  }

  /// Installs a bundled pack on first launch or when the app ships a newer one, then opens it. A
  /// pack that is already installed opens without touching the bundled copy.
  static Future<void> _ensurePack(
    Engine core,
    AssetBundle assets,
    Directory support, {
    required String id,
    required String db,
    required String manifest,
    required String signature,
  }) async {
    final root = Directory(p.join(support.path, 'packs'));
    final installed = Directory(p.join(root.path, id));

    final bundledManifest = await assets.loadString(manifest);
    final bundledVersion =
        (jsonDecode(bundledManifest) as Map<String, dynamic>)['version']
            as String;

    String? installedVersion;
    if (installed.existsSync()) {
      try {
        final opened = core.call('pack.open', {
          'dir': installed.path,
          'quick': true,
        }) as Map;
        installedVersion = opened['version'] as String;
      } on EngineException {
        installedVersion =
            null; // Damaged or untrusted: reinstall from the bundled copy.
      }
    }
    if (installedVersion != null &&
        _compareVersions(installedVersion, bundledVersion) >= 0) {
      return;
    }

    final staging = Directory(p.join(support.path, 'staging-$id'));
    if (staging.existsSync()) staging.deleteSync(recursive: true);
    staging.createSync(recursive: true);
    try {
      Future<String> stage(String asset, String name) async {
        final data = await assets.load(asset);
        final path = p.join(staging.path, name);
        await File(path).writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        return path;
      }

      final download = await stage(db, '$id.db.zst');
      final manifestFile = await stage(manifest, 'manifest.json');
      final signatureFile = await stage(signature, 'manifest.sig');
      core.call('pack.install', {
        'download': download,
        'manifest': manifestFile,
        'signature': signatureFile,
        'root': root.path,
      });
    } finally {
      staging.deleteSync(recursive: true);
    }
    core.call('pack.open', {'dir': installed.path});
  }

  /// Compares `YYYY.MM.N` version strings numerically.
  static int _compareVersions(String a, String b) {
    final x = a.split('.').map(int.parse).toList();
    final y = b.split('.').map(int.parse).toList();
    for (var i = 0; i < x.length || i < y.length; i++) {
      final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
      if (d != 0) return d.sign;
    }
    return 0;
  }
}

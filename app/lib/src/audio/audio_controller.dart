import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../data/settings.dart';
import 'audio_backend.dart';
import 'reciters.dart';

/// Fetches one ayah mp3 into [target]. Replaceable in tests.
typedef AudioFetch = Future<void> Function(Uri url, File target);

Future<void> httpFetch(Uri url, File target) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final response = await (await client.getUrl(url)).close();
    if (response.statusCode != 200) {
      await response.drain<void>();
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }
    await target.parent.create(recursive: true);
    final part = File('${target.path}.part');
    final sink = part.openWrite();
    await sink.addStream(response);
    await sink.close();
    await part.rename(target.path);
  } finally {
    client.close(force: true);
  }
}

/// Plays a surah ayah by ayah, keeps the position, and downloads surahs for offline use.
///
/// Audio never passes through Muslimn's servers: each ayah is one mp3 on the source (EveryAyah), played
/// by URL or, once downloaded, from `<support>/audio/<reciter>/SSSAAA.mp3`.
class AudioController extends ChangeNotifier {
  AudioController({
    required this.settings,
    required this.backend,
    required this.root,
    required this.ayahCount,
    AudioFetch? fetch,
  }) : _fetch = fetch ?? httpFetch {
    _subs = [
      backend.index.listen(_onIndex),
      backend.playing.listen((v) {
        _playing = v;
        notifyListeners();
      }),
      backend.completed.listen((done) {
        if (done) _onCompleted();
      }),
      backend.errors.listen((e) {
        _error = e.toString();
        _playing = false;
        notifyListeners();
      }),
    ];
  }

  final Settings settings;
  final AudioBackend backend;

  /// The folder downloads live in (`<support>/audio`).
  final Directory root;

  /// Ayat in a surah (1-based surah number).
  final int Function(int surah) ayahCount;
  final AudioFetch _fetch;
  late final List<StreamSubscription<Object?>> _subs;

  int? _surah;
  int _first = 1;
  int? _ayah;
  bool _playing = false;
  String? _error;

  /// Surah being played, or null when nothing was started.
  int? get surah => _surah;

  /// Ayah being played (or paused on).
  int? get ayah => _ayah;
  bool get playing => _playing;
  bool get active => _surah != null;

  /// The last failure (offline, missing file), cleared by the next successful start.
  String? get error => _error;
  Reciter get reciter => reciterById(settings.reciter);

  File _file(Reciter r, int surah, int ayah) => File(
    p.join(root.path, r.id, '${surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3'),
  );

  /// Whether every ayah of [surah] is on the device for the current reciter.
  bool isDownloaded(int surah, {Reciter? reciter}) {
    final r = reciter ?? this.reciter;
    for (var a = 1; a <= ayahCount(surah); a++) {
      if (!_file(r, surah, a).existsSync()) return false;
    }
    return true;
  }

  /// Plays [surah] from [from] to its end.
  Future<void> play(int surah, int from) async {
    final r = reciter;
    final count = ayahCount(surah);
    final start = from.clamp(1, count);
    _surah = surah;
    _first = start;
    _ayah = start;
    _error = null;
    notifyListeners();
    final items = [
      for (var a = start; a <= count; a++)
        if (_file(r, surah, a) case final f when f.existsSync())
          AudioItem(uri: f.uri, file: true)
        else
          AudioItem(uri: r.url(surah, a), file: false),
    ];
    await backend.load(items);
    await backend.setSpeed(settings.speed);
    await backend.play();
  }

  Future<void> toggle() async {
    if (!active) return;
    if (_playing) {
      await backend.pause();
    } else {
      await backend.play();
    }
  }

  Future<void> next() async {
    final s = _surah, a = _ayah;
    if (s == null || a == null || a >= ayahCount(s)) return;
    await backend.seekTo(a + 1 - _first);
  }

  Future<void> previous() async {
    final a = _ayah;
    if (a == null || a <= _first) return;
    await backend.seekTo(a - 1 - _first);
  }

  Future<void> stop() async {
    await backend.stop();
    _surah = null;
    _ayah = null;
    _playing = false;
    notifyListeners();
  }

  Future<void> setSpeed(double v) async {
    await settings.setSpeed(v);
    await backend.setSpeed(settings.speed);
    notifyListeners();
  }

  /// 0 off, 1 repeat the ayah, 2 repeat the surah.
  Future<void> setRepeat(int v) async {
    await settings.setRepeat(v);
    notifyListeners();
  }

  /// Changes the reciter and, if playing, carries on from the same ayah.
  Future<void> setReciter(String id) async {
    await settings.setReciter(id);
    final s = _surah, a = _ayah;
    if (s != null && a != null) {
      await play(s, a);
    } else {
      notifyListeners();
    }
  }

  int? _lastIndex;

  void _onIndex(int? index) {
    final s = _surah;
    if (s == null || index == null) return;
    final previous = _lastIndex;
    _lastIndex = index;
    // Repeat-ayah: when the player moves on by itself, go back to the ayah that just ended.
    if (settings.repeat == 1 &&
        previous != null &&
        index == previous + 1 &&
        _ayah != null &&
        _ayah == _first + previous) {
      unawaited(backend.seekTo(previous));
      return;
    }
    _ayah = _first + index;
    notifyListeners();
  }

  void _onCompleted() {
    final s = _surah;
    if (s == null) return;
    if (settings.repeat == 2) {
      unawaited(play(s, 1));
      return;
    }
    if (settings.repeat == 1 && _ayah != null) {
      unawaited(play(s, _ayah!));
      return;
    }
    _playing = false;
    notifyListeners();
  }

  // ---- downloads ----------------------------------------------------------------------------

  final Map<int, double> _progress = {};
  final Set<int> _cancelled = {};

  /// Download progress 0..1 of [surah] by surah number, for those being fetched now.
  Map<int, double> get downloading => Map.unmodifiable(_progress);

  /// Downloads every ayah of [surah] for the current reciter. Safe to call twice; ayat already on
  /// the device are skipped, so it also resumes.
  Future<void> download(int surah) async {
    if (_progress.containsKey(surah)) return;
    final r = reciter;
    final count = ayahCount(surah);
    _progress[surah] = 0;
    _cancelled.remove(surah);
    notifyListeners();
    try {
      for (var a = 1; a <= count; a++) {
        if (_cancelled.contains(surah)) break;
        final file = _file(r, surah, a);
        if (!file.existsSync()) await _fetch(r.url(surah, a), file);
        _progress[surah] = a / count;
        notifyListeners();
      }
    } on Object catch (e) {
      _error = e.toString();
    } finally {
      _progress.remove(surah);
      notifyListeners();
    }
  }

  void cancelDownload(int surah) => _cancelled.add(surah);

  /// Deletes the downloaded ayat of [surah] for [reciter] (default the current one).
  Future<void> remove(int surah, {Reciter? reciter}) async {
    final r = reciter ?? this.reciter;
    for (var a = 1; a <= ayahCount(surah); a++) {
      final f = _file(r, surah, a);
      if (f.existsSync()) await f.delete();
    }
    notifyListeners();
  }

  /// Bytes the downloads of [reciter] take on this device.
  int usedBytes({Reciter? reciter}) {
    final dir = Directory(p.join(root.path, (reciter ?? this.reciter).id));
    if (!dir.existsSync()) return 0;
    return dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.mp3'))
        .fold(0, (sum, f) => sum + f.lengthSync());
  }

  /// Surahs fully downloaded for the current reciter.
  List<int> downloadedSurahs() => [
    for (var s = 1; s <= 114; s++)
      if (isDownloaded(s)) s,
  ];

  @override
  void dispose() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    unawaited(backend.dispose());
    super.dispose();
  }
}

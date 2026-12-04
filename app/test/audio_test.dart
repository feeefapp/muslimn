import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muslimn/src/audio/audio_backend.dart';
import 'package:muslimn/src/audio/audio_controller.dart';
import 'package:muslimn/src/audio/reciters.dart';
import 'package:muslimn/src/data/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeBackend implements AudioBackend {
  final indexC = StreamController<int?>.broadcast(sync: true);
  final playingC = StreamController<bool>.broadcast(sync: true);
  final completedC = StreamController<bool>.broadcast(sync: true);
  final errorsC = StreamController<Object>.broadcast(sync: true);
  List<AudioItem> items = [];
  double speed = 1;
  final seeks = <int>[];
  bool isPlaying = false;

  @override
  Stream<int?> get index => indexC.stream;
  @override
  Stream<bool> get playing => playingC.stream;
  @override
  Stream<bool> get completed => completedC.stream;
  @override
  Stream<Object> get errors => errorsC.stream;
  @override
  Future<void> load(List<AudioItem> i, {int initialIndex = 0}) async {
    items = i;
    indexC.add(initialIndex);
  }

  @override
  Future<void> play() async {
    isPlaying = true;
    playingC.add(true);
  }

  @override
  Future<void> pause() async {
    isPlaying = false;
    playingC.add(false);
  }

  @override
  Future<void> stop() async => pause();
  @override
  Future<void> seekTo(int index) async {
    seeks.add(index);
    scheduleMicrotask(() => indexC.add(index));
  }

  @override
  Future<void> setSpeed(double s) async => speed = s;
  @override
  Future<void> dispose() async {}
}

void main() {
  late Directory dir;
  late FakeBackend backend;
  late Settings settings;
  late AudioController audio;
  final fetched = <Uri>[];

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('audio_test');
    SharedPreferences.setMockInitialValues({});
    settings = await Settings.load(await SharedPreferences.getInstance(), null);
    backend = FakeBackend();
    fetched.clear();
    audio = AudioController(
      settings: settings,
      backend: backend,
      root: dir,
      ayahCount: (s) => s == 1 ? 7 : 3,
      fetch: (url, file) async {
        fetched.add(url);
        file.parent.createSync(recursive: true);
        file.writeAsBytesSync([1, 2, 3]);
      },
    );
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('catalog urls follow the EveryAyah scheme, Warsh included', () {
    expect(
      reciterById('alafasy').url(1, 1).toString(),
      'https://everyayah.com/data/Alafasy_128kbps/001001.mp3',
    );
    expect(
      reciterById('warsh-dosary').url(112, 4).toString(),
      'https://everyayah.com/data/warsh/warsh_ibrahim_aldosary_128kbps/112004.mp3',
    );
    expect(reciters.where((r) => r.riwaya == Riwaya.warsh), hasLength(3));
    expect(reciters.map((r) => r.id).toSet(), hasLength(reciters.length));
    expect(reciterById('nope').id, reciters.first.id);
  });

  test('play queues the rest of the surah and follows the player', () async {
    await audio.play(1, 3);
    expect(backend.items, hasLength(5));
    expect(backend.items.first.uri.path, endsWith('001003.mp3'));
    expect(audio.ayah, 3);
    expect(audio.playing, isTrue);
    backend.indexC.add(2);
    expect(audio.ayah, 5);
    await audio.next();
    expect(audio.ayah, 6);
    await audio.previous();
    expect(audio.ayah, 5);
    await audio.toggle();
    expect(audio.playing, isFalse);
    await audio.stop();
    expect(audio.active, isFalse);
  });

  test('speed and reciter persist; a reciter change resumes on the ayah', () async {
    await audio.setSpeed(1.5);
    expect(settings.speed, 1.5);
    await audio.play(1, 2);
    expect(backend.speed, 1.5);
    await audio.setReciter('husary');
    expect(settings.reciter, 'husary');
    expect(audio.ayah, 2);
    expect(backend.items.first.uri.path, contains('Husary_128kbps'));
  });

  test('repeat ayah returns to the ayah that just ended; repeat surah restarts', () async {
    await settings.setRepeat(1);
    await audio.play(1, 1);
    backend.indexC.add(1); // the player moved on by itself
    expect(backend.seeks, [0]);
    await Future<void>.delayed(Duration.zero);
    expect(audio.ayah, 1);
    await settings.setRepeat(2);
    backend.completedC.add(true);
    await Future<void>.delayed(Duration.zero);
    expect(audio.ayah, 1);
    expect(backend.items, hasLength(7));
  });

  test('download fetches every ayah once, then plays from the files', () async {
    expect(audio.isDownloaded(2), isFalse);
    await audio.download(2);
    expect(fetched, hasLength(3));
    expect(audio.isDownloaded(2), isTrue);
    expect(audio.downloadedSurahs(), [2]);
    expect(audio.usedBytes(), 9);
    await audio.download(2);
    expect(fetched, hasLength(3));
    await audio.play(2, 1);
    expect(backend.items.every((i) => i.file), isTrue);
    await audio.remove(2);
    expect(audio.isDownloaded(2), isFalse);
    expect(audio.usedBytes(), 0);
  });

  test('a failed download is reported and leaves nothing running', () async {
    final failing = AudioController(
      settings: settings,
      backend: backend,
      root: dir,
      ayahCount: (_) => 3,
      fetch: (_, _) async => throw const SocketException('offline'),
    );
    await failing.download(1);
    expect(failing.error, contains('offline'));
    expect(failing.downloading, isEmpty);
  });

  test('a playback error stops the play state', () async {
    await audio.play(1, 1);
    backend.errorsC.add('offline');
    expect(audio.error, 'offline');
    expect(audio.playing, isFalse);
  });
}

import 'dart:async';

import 'package:just_audio/just_audio.dart';

/// One thing to play: a local file when the ayah was downloaded, else its URL.
class AudioItem {
  const AudioItem({required this.uri, required this.file});

  final Uri uri;
  final bool file;
}

/// What the controller needs from an audio engine; tests supply a fake.
abstract class AudioBackend {
  /// Index of the item playing, null when none.
  Stream<int?> get index;
  Stream<bool> get playing;

  /// True once the whole list has played to the end.
  Stream<bool> get completed;

  /// Reports a failure to load or play (offline, missing file).
  Stream<Object> get errors;

  Future<void> load(List<AudioItem> items, {int initialIndex = 0});
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seekTo(int index);
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}

/// The real engine: `just_audio` on Android, iOS, macOS and Windows.
class JustAudioBackend implements AudioBackend {
  JustAudioBackend() : _player = AudioPlayer() {
    _player.playbackEventStream.listen((_) {}, onError: _errors.add);
  }

  final AudioPlayer _player;
  final _errors = StreamController<Object>.broadcast();

  @override
  Stream<int?> get index => _player.currentIndexStream;

  @override
  Stream<bool> get playing => _player.playingStream;

  @override
  Stream<bool> get completed => _player.processingStateStream
      .map((s) => s == ProcessingState.completed)
      .distinct();

  @override
  Stream<Object> get errors => _errors.stream;

  @override
  Future<void> load(List<AudioItem> items, {int initialIndex = 0}) async {
    try {
      await _player.setAudioSources([
        for (final i in items)
          i.file ? AudioSource.file(i.uri.toFilePath()) : AudioSource.uri(i.uri),
      ], initialIndex: initialIndex);
    } on Object catch (e) {
      _errors.add(e);
    }
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> seekTo(int index) => _player.seek(Duration.zero, index: index);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> dispose() async {
    await _errors.close();
    await _player.dispose();
  }
}

/// An engine that plays nothing: the menu bar panel's second engine, and tests that do not care.
class SilentBackend implements AudioBackend {
  const SilentBackend();

  @override
  Stream<int?> get index => const Stream.empty();
  @override
  Stream<bool> get playing => const Stream.empty();
  @override
  Stream<bool> get completed => const Stream.empty();
  @override
  Stream<Object> get errors => const Stream.empty();
  @override
  Future<void> load(List<AudioItem> items, {int initialIndex = 0}) async {}
  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> seekTo(int index) async {}
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> dispose() async {}
}

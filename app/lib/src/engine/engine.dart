import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// A failed bridge call. [code] is stable (`not_found`, `polar`, `bad_signature`, ...).
class EngineException implements Exception {
  const EngineException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'EngineException($code): $message';
}

/// The Rust core, reached through one JSON call. See `docs/bridge.md`.
abstract interface class Engine {
  /// Calls [method] and returns the `ok` value, or throws [EngineException].
  dynamic call(String method, [Map<String, Object?> params = const {}]);
}

typedef _CallC = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _CallDart = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _FreeC = Void Function(Pointer<Utf8>);
typedef _FreeDart = void Function(Pointer<Utf8>);

/// Talks to `libmuslimn_bridge` through `dart:ffi`. Every call takes well under a millisecond, so
/// they run synchronously on the calling isolate.
class FfiEngine implements Engine {
  FfiEngine._(this._call, this._free);

  /// Opens the bridge library. [path] overrides the search; otherwise the `MUSLIMN_BRIDGE_LIB`
  /// environment variable, the app bundle, and finally a `target/` directory above the working
  /// directory (development and tests) are tried in that order.
  factory FfiEngine.open({String? path}) {
    final library = path != null || !_isMobile
        ? DynamicLibrary.open(path ?? _locate())
        : _openMobile();
    return FfiEngine._(
      library.lookupFunction<_CallC, _CallDart>('muslimn_call'),
      library.lookupFunction<_FreeC, _FreeDart>('muslimn_free'),
    );
  }

  final _CallDart _call;
  final _FreeDart _free;

  static bool get _isMobile => Platform.isIOS || Platform.isAndroid;

  /// iOS: the `MuslimnBridge` framework the app embeds. Android: the `.so` Gradle packs per ABI.
  static DynamicLibrary _openMobile() => DynamicLibrary.open(
    Platform.isIOS ? 'MuslimnBridge.framework/MuslimnBridge' : 'libmuslimn_bridge.so',
  );

  static String get _fileName => Platform.isMacOS
      ? 'libmuslimn_bridge.dylib'
      : Platform.isWindows
      ? 'muslimn_bridge.dll'
      : 'libmuslimn_bridge.so';

  static String _locate() {
    final fromEnv = Platform.environment['MUSLIMN_BRIDGE_LIB'];
    if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;

    final candidates = <String>[];
    // Inside a macOS app bundle: Contents/MacOS/<exe> and Contents/Frameworks/<lib>.
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    candidates.add('$exeDir/../Frameworks/$_fileName');
    candidates.add('$exeDir/$_fileName');
    // Development: walk up from the working directory looking for target/{debug,release}.
    var dir = Directory.current;
    for (var i = 0; i < 6; i++) {
      for (final profile in const ['debug', 'release']) {
        candidates.add('${dir.path}/target/$profile/$_fileName');
      }
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    for (final candidate in candidates) {
      if (File(candidate).existsSync()) return candidate;
    }
    throw StateError(
      'Cannot find $_fileName. Build it with '
      '`cargo build -p muslimn-bridge --features dev-key` or set MUSLIMN_BRIDGE_LIB.\n'
      'Looked in:\n  ${candidates.join('\n  ')}',
    );
  }

  @override
  dynamic call(String method, [Map<String, Object?> params = const {}]) {
    final request = jsonEncode({'method': method, 'params': params});
    final requestPtr = request.toNativeUtf8();
    Pointer<Utf8> answerPtr = nullptr;
    try {
      answerPtr = _call(requestPtr);
      if (answerPtr == nullptr) {
        throw const EngineException('internal', 'the bridge returned null');
      }
      final answer =
          jsonDecode(answerPtr.toDartString()) as Map<String, dynamic>;
      final error = answer['error'];
      if (error is Map) {
        throw EngineException(
          error['code'] as String? ?? 'internal',
          error['message'] as String? ?? '',
        );
      }
      return answer['ok'];
    } finally {
      malloc.free(requestPtr);
      if (answerPtr != nullptr) _free(answerPtr);
    }
  }
}

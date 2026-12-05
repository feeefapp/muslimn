import 'dart:convert';
import 'dart:io';

import 'ask_service.dart';

/// Why a model answer could not be had.
class AiAnswerException implements Exception {
  const AiAnswerException(this.code, [this.status]);

  /// `user_daily_limit`, `busy`, `unavailable`, `unauthorized`, `network`, `upstream`.
  final String code;
  final int? status;

  @override
  String toString() => 'AiAnswerException($code, $status)';
}

/// Asks a model to rephrase passages the device already retrieved. It never holds a key: the
/// Feeef backend adds Muslimn's own Cloud key (see docs/ai.md).
abstract interface class AiAnswerClient {
  /// Whether this build can reach the backend (a signed-in Feeef account with the AI grant).
  bool get available;

  Future<String> answer(
    String question,
    List<Passage> passages, {
    required String language,
  });
}

/// Builds without the Feeef sign-in: the "Summarise with AI" button is hidden.
class NoAiAnswers implements AiAnswerClient {
  const NoAiAnswers();

  @override
  bool get available => false;

  @override
  Future<String> answer(
    String question,
    List<Passage> passages, {
    required String language,
  }) => throw const AiAnswerException('unavailable');
}

/// `POST {api}/muslimn/ask` with the signed-in user's bearer token.
class HttpAiAnswers implements AiAnswerClient {
  HttpAiAnswers({
    required this.token,
    this.apiUrl = 'https://api.feeef.org/v1',
    this.maxPassages = 6,
    this.maxPassageChars = 1200,
  });

  /// The current access token, or null when nobody is signed in.
  final Future<String?> Function() token;
  final String apiUrl;
  final int maxPassages;
  final int maxPassageChars;

  @override
  bool get available => true;

  /// The request body: the question, the language and the capped passages, nothing else.
  Map<String, Object> body(
    String question,
    List<Passage> passages,
    String language,
  ) => {
    'question': question.trim(),
    'lang': const {'ar', 'fr'}.contains(language) ? language : 'en',
    'passages': [
      for (final p in passages.take(maxPassages))
        {
          'ref': p.ref,
          'text': p.text.length > maxPassageChars
              ? p.text.substring(0, maxPassageChars)
              : p.text,
        },
    ],
  };

  @override
  Future<String> answer(
    String question,
    List<Passage> passages, {
    required String language,
  }) async {
    final bearer = await token();
    if (bearer == null) throw const AiAnswerException('unauthorized', 401);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.postUrl(Uri.parse('$apiUrl/muslimn/ask'));
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/json')
        ..set(HttpHeaders.authorizationHeader, 'Bearer $bearer')
        ..contentType = ContentType.json;
      request.write(jsonEncode(body(question, passages, language)));
      final response = await request.close().timeout(
        const Duration(seconds: 45),
      );
      final text = await utf8.decodeStream(response);
      final decoded = text.isEmpty ? null : jsonDecode(text);
      final map = decoded is Map ? decoded : const {};
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw AiAnswerException('unauthorized', response.statusCode);
      }
      if (response.statusCode >= 400) {
        throw AiAnswerException(
          '${map['code'] ?? 'upstream'}',
          response.statusCode,
        );
      }
      final answer = map['answer'];
      if (answer is! String || answer.trim().isEmpty) {
        throw const AiAnswerException('upstream');
      }
      return answer.trim();
    } on AiAnswerException {
      rethrow;
    } on Object {
      throw const AiAnswerException('network');
    } finally {
      client.close(force: true);
    }
  }
}

/// What the Ask screen shows after a model answer.
enum AiStatus { ok, unverified, limit, failed }

class AiOutcome {
  const AiOutcome(this.status, {this.text, this.problems = const []});

  final AiStatus status;

  /// The model's answer, only when it passed the checks.
  final String? text;
  final List<String> problems;
}

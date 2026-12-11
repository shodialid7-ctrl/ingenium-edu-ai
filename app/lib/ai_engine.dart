import 'dart:convert';
import 'dart:io';

enum AiProvider { offline, openai, deepseek, gemini, local }

class AiEngine {
  static Future<String> ask({
    required AiProvider provider,
    required String model,
    required String message,
    required String language,
    required bool consent,
    String apiKey = '',
    String localUrl = 'http://127.0.0.1:11434/v1/chat/completions',
    int localMaxTokens = 768,
  }) async {
    if (provider == AiProvider.offline || !consent) {
      throw StateError('AI disabled or consent missing');
    }
    if (message.trim().isEmpty || message.length > 16000 ||
        !RegExp(r'^[a-zA-Z0-9_.:/-]{1,150}$').hasMatch(model)) {
      throw ArgumentError('Invalid message or model');
    }
    final local = provider == AiProvider.local;
    if (local && (localMaxTokens < 128 || localMaxTokens > 4096)) {
      throw ArgumentError('Local token limit must be between 128 and 4096');
    }
    if (!local && apiKey.trim().isEmpty) throw ArgumentError('API key required');
    final gemini = provider == AiProvider.gemini;
    final Uri uri;
    switch (provider) {
      case AiProvider.openai:
        uri = Uri.parse('https://api.openai.com/v1/chat/completions');
        break;
      case AiProvider.deepseek:
        uri = Uri.parse('https://api.deepseek.com/chat/completions');
        break;
      case AiProvider.gemini:
        if (!RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(model)) {
          throw ArgumentError('Invalid Gemini model');
        }
        uri = Uri.https('generativelanguage.googleapis.com',
            '/v1beta/models/$model:generateContent');
        break;
      case AiProvider.local:
        uri = Uri.parse(localUrl);
        if (!['http','https'].contains(uri.scheme) ||
            !['127.0.0.1','::1'].contains(uri.host) ||
            uri.userInfo.isNotEmpty || uri.hasQuery || uri.hasFragment ||
            uri.path != '/v1/chat/completions') {
          throw ArgumentError('Local endpoint must be a loopback chat completions URL');
        }
        break;
      case AiProvider.offline:
        throw StateError('AI disabled');
    }
    final instruction = 'You are an educational assistant. Reply in language: $language.';
    final body = gemini
        ? {'systemInstruction': {'parts': [{'text': instruction}]},
           'contents': [{'parts': [{'text': message}]}]}
        : {'model': model, 'stream': false,
           if (local) 'max_tokens': localMaxTokens,
           'messages': [
           {'role': 'system', 'content': instruction},
           {'role': 'user', 'content': message}]};
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    if (local) client.findProxy = (_) => 'DIRECT';
    try {
      final request = await client.postUrl(uri).timeout(const Duration(seconds: 20));
      request.followRedirects = false;
      request.headers.contentType = ContentType.json;
      if (!local) {
        request.headers.set(gemini ? 'x-goog-api-key' : 'Authorization',
            gemini ? apiKey.trim() : 'Bearer ${apiKey.trim()}');
      }
      request.write(jsonEncode(body));
      final response = await request.close().timeout(Duration(seconds: local ? 240 : 120));
      if (response.statusCode != 200) {
        throw HttpException('Provider HTTP ${response.statusCode}');
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        if (bytes.length + chunk.length > 2000000) throw StateError('Response too large');
        bytes.addAll(chunk);
      }
      final result = jsonDecode(utf8.decode(bytes));
      final String answer;
      if (gemini) {
        final parts = result['candidates'][0]['content']['parts'] as List;
        answer = parts.where((p) => p['thought'] != true && p['text'] is String)
            .map((p) => p['text'] as String).join('\n');
      } else {
        answer = result['choices'][0]['message']['content'] as String;
      }
      if (answer.trim().isEmpty) throw StateError('Empty response');
      return answer;
    } finally {
      client.close(force: true);
    }
  }
}

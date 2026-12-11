import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ingenium_edu_ai/ai_engine.dart';

void main() {
  test('local AI rejects unsafe token bounds before networking', () async {
    for (final limit in [0, 127, 4097]) {
      await expectLater(AiEngine.ask(provider: AiProvider.local, model: 'test',
        message: 'hello', language: 'en', consent: true, localMaxTokens: limit),
        throwsArgumentError);
    }
  });

  test('local request contains bounded generation and no API key', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    Map<String, dynamic>? body;
    String? auth;
    server.listen((request) async {
      auth = request.headers.value(HttpHeaders.authorizationHeader);
      body = jsonDecode(await utf8.decoder.bind(request).join()) as Map<String, dynamic>;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'choices': [{'message': {'content': 'ok'}}]}));
      await request.response.close();
    });
    final answer = await AiEngine.ask(provider: AiProvider.local, model: 'test',
      message: 'hello', language: 'en', consent: true, apiKey: 'not-for-local',
      localUrl: 'http://127.0.0.1:${server.port}/v1/chat/completions');
    expect(answer, 'ok');
    expect(body?['max_tokens'], 768);
    expect(auth, isNull);
  });
}

import 'dart:convert';
import 'dart:io';

class PullProgress {
  final String status;
  final int? completed, total;
  const PullProgress(this.status, this.completed, this.total);
  double? get fraction => total == null || total! <= 0 || completed == null
      ? null : (completed! / total!).clamp(0.0, 1.0).toDouble();
  bool get success => status == 'success';
  factory PullProgress.fromJson(Map<String, dynamic> data) {
    if (data['error'] != null) throw StateError('Ollama pull failed');
    final status = data['status'];
    if (status is! String || status.isEmpty) throw const FormatException('Invalid progress');
    return PullProgress(status, data['completed'] is int ? data['completed'] as int : null,
        data['total'] is int ? data['total'] as int : null);
  }
}

/// Talks only to the local Ollama service. No shell or remote URL execution.
class LocalModelManager {
  final int port;
  final HttpClient _client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  LocalModelManager({this.port = 11434}) {
    _client.findProxy = (_) => 'DIRECT';
  }
  Uri _uri(String path) => Uri(scheme: 'http', host: '127.0.0.1', port: port, path: path);
  static bool validModel(String model) => RegExp(r'^[a-zA-Z0-9_.-]+:[a-zA-Z0-9_.-]+$').hasMatch(model) && model.length <= 150;
  Future<List<String>> installed() async {
    final req = await _client.getUrl(_uri('/api/tags')).timeout(const Duration(seconds: 8));
    req.followRedirects = false;
    final response = await req.close().timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) throw StateError('Ollama unavailable');
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 8))) {
      if (bytes.length + chunk.length > 1000000) throw const FormatException('Model list too large');
      bytes.addAll(chunk);
    }
    final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final models = data['models'] as List;
    return models.whereType<Map>().map((m) => m['name']).whereType<String>()
        .where(validModel).toSet().toList()..sort();
  }
  Stream<PullProgress> pull(String model, {required bool consent}) async* {
    if (!consent || !validModel(model)) throw ArgumentError('Invalid model or missing consent');
    final req = await _client.postUrl(_uri('/api/pull')).timeout(const Duration(seconds: 8));
    req.followRedirects = false;
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode({'model': model, 'stream': true}));
    final response = await req.close().timeout(const Duration(seconds: 90));
    if (response.statusCode != 200) throw StateError('Ollama pull failed');
    var success = false;
    var pending = <int>[];
    await for (final chunk in response.timeout(const Duration(minutes: 5))) {
      for (final byte in chunk) {
        if (byte == 10) {
          if (pending.isNotEmpty) {
            final line = utf8.decode(pending).trim();
            pending = <int>[];
            if (line.isEmpty) continue;
            final progress = PullProgress.fromJson(jsonDecode(line) as Map<String, dynamic>);
            success = success || progress.success;
            yield progress;
          }
        } else {
          if (pending.length >= 65536) throw const FormatException('Progress line too large');
          pending.add(byte);
        }
      }
    }
    if (pending.isNotEmpty) {
      final progress = PullProgress.fromJson(jsonDecode(utf8.decode(pending)) as Map<String, dynamic>);
      success = success || progress.success;
      yield progress;
    }
    if (!success) throw StateError('Download did not report success');
  }
  void close() => _client.close(force: true);
}

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status;
  final String message;

  String get friendly => switch (status) {
        401 => 'App non autorizzata: controlla APP_TOKEN.',
        404 => 'Contenuto non trovato.',
        429 => 'Troppe richieste, riprova tra poco.',
        0 => 'Connessione assente. Controlla la rete.',
        _ => 'Qualcosa è andato storto ($status).',
      };

  @override
  String toString() => 'ApiException($status, $message)';
}

/// Client del Worker. Il testo dei racconti arriva solo da qui.
class ApiClient {
  ApiClient({http.Client? client, String? baseUrl, String? token})
      : _http = client ?? http.Client(),
        baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(RegExp(r'/+$'), ''),
        token = token ?? AppConfig.appToken;

  final http.Client _http;
  final String baseUrl;
  final String token;

  Map<String, String> get headers => {'x-app-token': token};

  Uri streamUri(String id) => Uri.parse('$baseUrl/stream/$id');

  Future<Map<String, dynamic>> _get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    http.Response res;
    try {
      res = await _http.get(uri, headers: headers).timeout(const Duration(seconds: 20));
    } catch (e) {
      throw ApiException(0, e.toString());
    }
    if (res.statusCode != 200) throw ApiException(res.statusCode, res.body);
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  Future<TodayInfo> today() async => TodayInfo.fromJson(await _get('/today'));

  Future<StoryPage> stories({StoryType? type, String? q, int page = 1, String? month}) async {
    final query = <String, String>{
      'page': '$page',
      if (type != null) 'type': type.wire,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      'month': ?month,
    };
    return StoryPage.fromJson(await _get('/stories', query));
  }

  /// Tutti gli episodi di un mese (per il calendario di Accadde oggi).
  Future<List<StorySummary>> month(DateTime m) async {
    final key = '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';
    final out = <StorySummary>[];
    var page = 1;
    while (true) {
      final p = await stories(type: StoryType.accaddeOggi, month: key, page: page);
      out.addAll(p.items);
      if (!p.hasMore || page > 5) break;
      page++;
    }
    return out;
  }

  Future<StoryDetail> story(String id) async => StoryDetail.fromJson(await _get('/stories/$id'));
}

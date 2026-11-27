import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status;
  final String message;

  String get friendly => switch (status) {
        0 => 'Sembra che tu sia offline. Controlla la connessione e riprova.',
        401 => 'L’app non è autorizzata a leggere il catalogo. Aggiorna l’app.',
        404 => 'Questo racconto non è più disponibile.',
        429 => 'Troppe richieste in poco tempo. Riprova tra qualche secondo.',
        _ => 'Il server non ha risposto come previsto. Riprova tra poco.',
      };

  @override
  String toString() => 'ApiException($status, $message)';
}

String friendlyError(Object e) => e is ApiException ? e.friendly : 'Riprova tra poco.';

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

  Future<StoryPage> stories({String? q, int page = 1, int? decade, String? genre, StorySort sort = StorySort.recent}) async {
    final query = <String, String>{
      'page': '$page',
      'sort': sort.wire,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      if (decade != null) 'decade': '$decade',
      'genre': ?genre,
    };
    return StoryPage.fromJson(await _get('/stories', query));
  }

  Future<Facets> facets() async => Facets.fromJson(await _get('/facets'));

  Future<StoryDetail> story(String id) async => StoryDetail.fromJson(await _get('/stories/$id'));
}

import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;

  const ApiException(this.message);
}

/// Communication avec le backend FastAPI.
class ApiService {
  /// Émulateur Android : --dart-define=API_BASE_URL=http://10.0.2.2:8000
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );
  static const _timeout = Duration(seconds: 130);

  final http.Client client;

  ApiService(this.client);

  static Uri brochurePage(int page) =>
      Uri.parse('$baseUrl/documents/Brochure-EMSI.pdf#page=$page');

  /// Émet le texte reçu jusqu'ici, puis la réponse complète en dernier.
  Stream<String> sendMessage(List<Map<String, String>> messages) async* {
    final request = http.Request('POST', Uri.parse('$baseUrl/chat/stream'))
      ..headers['Content-Type'] = 'application/json'
      ..body = jsonEncode({'messages': messages});

    final response = await client.send(request).timeout(_timeout);

    if (response.statusCode != 200) {
      throw ApiException(_detail(await response.stream.bytesToString()) ??
          'Erreur API : ${response.statusCode}');
    }

    final lines = response.stream
        .timeout(_timeout)
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    var text = '';

    await for (final line in lines) {
      final data = jsonDecode(line) as Map<String, dynamic>;

      if (data case {'error': final String error}) throw ApiException(error);
      if (data case {'answer': final String answer} when answer.isNotEmpty) {
        yield answer;
        return;
      }
      if (data case {'content': final String content}) {
        text += content;
        yield text;
      }
    }

    // Sans la ligne finale, la réponse est incomplète.
    throw const ApiException('Réponse interrompue');
  }

  static String? _detail(String body) {
    try {
      final data = jsonDecode(body);
      final detail = data is Map ? data['detail'] : null;
      return detail is String ? detail : null;
    } on FormatException {
      return null;
    }
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../models/chat_message.dart';

final chatApiServiceProvider = Provider<ChatApiService>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return ChatApiService(client);
});

class ChatApiException implements Exception {
  const ChatApiException(this.message);

  final String message;
}

/// Accès au backend FastAPI.
class ChatApiService {
  ChatApiService(this._client);

  /// Limite imposée par le backend (ChatRequest.messages).
  static const _maxMessages = 30;

  final http.Client _client;

  /// Modifiable avec --dart-define=API_URL=http://192.168.x.x:8000
  static String get baseUrl {
    const url = String.fromEnvironment('API_URL');
    if (url.isNotEmpty) return url;

    // L'émulateur Android joint le PC hôte par 10.0.2.2.
    final androidEmulator =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return androidEmulator ? 'http://10.0.2.2:8000' : 'http://127.0.0.1:8000';
  }

  static Uri brochurePage(int page) =>
      Uri.parse('$baseUrl/documents/Brochure-EMSI.pdf#page=$page');

  Future<ChatMessage> send(List<ChatMessage> messages) async {
    final recent = messages.length > _maxMessages
        ? messages.sublist(messages.length - _maxMessages)
        : messages;

    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'messages': [for (final message in recent) message.toJson()],
            }),
          )
          .timeout(const Duration(minutes: 5));
      final body = jsonDecode(utf8.decode(response.bodyBytes));

      if (response.statusCode != 200) {
        final detail = body is Map ? body['detail'] : null;
        throw ChatApiException(
          detail is String ? detail : 'Erreur ${response.statusCode}',
        );
      }

      return ChatMessage(role: 'assistant', content: body['answer'] as String);
    } on TimeoutException {
      throw const ChatApiException('Temps de traitement dépassé');
    } on http.ClientException {
      throw const ChatApiException('Assistant injoignable');
    } on FormatException {
      throw const ChatApiException('Réponse du serveur invalide');
    }
  }
}

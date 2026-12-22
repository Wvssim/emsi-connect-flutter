import 'dart:convert';

import 'package:emsi_connect/models/chat_message.dart';
import 'package:emsi_connect/models/conversation.dart';
import 'package:emsi_connect/repositories/conversation_repository.dart';
import 'package:emsi_connect/screens/chat_page.dart';
import 'package:emsi_connect/services/chat_api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeRepository implements ConversationRepository {
  final messages = <String, List<ChatMessage>>{};

  @override
  Future<List<ChatMessage>> fetchMessages(String id) async =>
      [...?messages[id]];

  @override
  Future<void> addMessage(String id, ChatMessage message) async =>
      messages.putIfAbsent(id, () => []).add(message);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeRepository repository;
  setUp(() => repository = FakeRepository());

  Future<void> openChat(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) backend,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          conversationRepositoryProvider.overrideWithValue(repository),
          chatApiServiceProvider
              .overrideWithValue(ChatApiService(MockClient(backend))),
        ],
        child: MaterialApp(
          home: ChatPage(
            conversation: Conversation(
              id: 'c1',
              title: 'Informations EMSI',
              createdAt: DateTime(2026),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> ask(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
  }

  http.Response json(Object body, [int status = 200]) => http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
      );

  testWidgets('mode EMSI : préfixe automatique et pages cliquables',
      (tester) async {
    late Map<String, dynamic> sent;
    await openChat(tester, (request) async {
      sent = jsonDecode(request.body) as Map<String, dynamic>;
      return json({
        'answer':
            'En 1986.\n\nPages consultées (Brochure-EMSI.pdf) : 4, 5',
      });
    });

    await tester.tap(find.text('Assistant EMSI'));
    await tester.pump();
    await ask(tester, 'Quand ?');

    expect(sent['messages'], [
      {'role': 'user', 'content': '@emsi Quand ?'},
    ]);
    expect(find.text('Quand ?'), findsOneWidget);
    expect(find.text('En 1986.'), findsOneWidget);
    expect(find.text('Page 4'), findsOneWidget);
    expect(find.text('Page 5'), findsOneWidget);
    expect(repository.messages['c1'], hasLength(2));
  });

  testWidgets('mode généraliste : pas de préfixe', (tester) async {
    await openChat(tester, (_) async => json({'answer': 'Un langage.'}));
    await ask(tester, 'Python ?');

    expect(repository.messages['c1']!.first.content, 'Python ?');
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('erreur du backend puis nouvel essai', (tester) async {
    var calls = 0;
    await openChat(tester, (_) async {
      calls++;
      return calls == 1
          ? json({'detail': 'Service indisponible'}, 503)
          : json({'answer': 'Bonjour'});
    });
    await ask(tester, 'Salut');
    expect(find.text('Service indisponible'), findsOneWidget);

    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();

    expect(find.text('Bonjour'), findsOneWidget);
    expect(repository.messages['c1'], hasLength(2));
  });
}

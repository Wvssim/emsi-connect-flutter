import 'dart:async';
import 'dart:convert';

import 'package:emsi_connect/models/conversation.dart';
import 'package:emsi_connect/models/message.dart';
import 'package:emsi_connect/providers/chat_providers.dart';
import 'package:emsi_connect/repositories/chat_repository.dart';
import 'package:emsi_connect/screens/chat_page.dart';
import 'package:emsi_connect/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeRepository implements ChatRepository {
  final messages = <Message>[];

  @override
  Future<List<Message>> getMessages(String conversationId) async =>
      [...messages];

  @override
  Future<Message> addMessage({
    required String conversationId,
    required String role,
    required String content,
  }) async {
    final message = Message(
      id: '${messages.length}',
      conversationId: conversationId,
      role: role,
      content: content,
      createdAt: DateTime(2026),
    );
    messages.add(message);
    return message;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeRepository repository;
  late StreamController<List<int>> answer;
  late List<dynamic> sent;
  var status = 200;

  setUp(() {
    repository = FakeRepository();
    status = 200;
  });

  /// La fermeture d'un flux se termine hors de l'horloge simulée du test.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  void receive(Map<String, String> event) =>
      answer.add(utf8.encode('${jsonEncode(event)}\n'));

  Future<void> openChat(WidgetTester tester) async {
    // Créé dans le test, pour suivre son horloge simulée.
    answer = StreamController();
    final client = MockClient.streaming((request, body) async {
      sent = (jsonDecode(await body.bytesToString()) as Map)['messages'];
      return http.StreamedResponse(answer.stream, status);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repository),
          apiServiceProvider.overrideWithValue(ApiService(client)),
        ],
        child: MaterialApp(
          home: ChatPage(
            conversation: Conversation(
              id: 'c1',
              userId: 'u1',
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

  testWidgets('mode EMSI : préfixe automatique et pages cliquables',
      (tester) async {
    await openChat(tester);
    await tester.tap(find.text('Assistant EMSI'));
    await tester.pump();
    await ask(tester, 'Quand ?');
    receive({
      'answer': 'En 1986.\n\nPages consultées (Brochure-EMSI.pdf) : 4, 5',
    });
    await settle(tester);

    expect(sent, [
      {'role': 'user', 'content': '@emsi Quand ?'},
    ]);
    expect(find.text('Quand ?'), findsOneWidget);
    expect(find.text('En 1986.'), findsOneWidget);
    expect(find.text('Page 4'), findsOneWidget);
    expect(find.text('Page 5'), findsOneWidget);
    expect(repository.messages, hasLength(2));
  });

  testWidgets('streaming : réponse partielle affichée mais non enregistrée',
      (tester) async {
    await openChat(tester);
    await ask(tester, 'Python ?');
    receive({'content': 'Un '});
    receive({'content': 'langage'});
    await settle(tester);

    expect(find.text('Un langage'), findsOneWidget);
    expect(repository.messages.map((m) => m.content), ['Python ?']);

    receive({'answer': 'Un langage.'});
    await settle(tester);

    expect(find.text('Un langage.'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
    expect(repository.messages.last.content, 'Un langage.');
  });

  testWidgets('flux coupé : erreur, rien d\'enregistré, puis Actualiser',
      (tester) async {
    await openChat(tester);
    await ask(tester, 'Salut');
    receive({'content': 'Bon'});
    unawaited(answer.close());
    await settle(tester);

    expect(find.text('Réponse interrompue'), findsOneWidget);
    expect(repository.messages, hasLength(1));

    await tester.tap(find.text('Actualiser'));
    await settle(tester);

    expect(find.text('Réponse interrompue'), findsNothing);
    expect(find.text('Salut'), findsOneWidget);
  });

  testWidgets('erreur HTTP du backend affichée', (tester) async {
    status = 503;
    await openChat(tester);
    await ask(tester, 'Salut');
    receive({'detail': 'Service indisponible'});
    unawaited(answer.close());
    await settle(tester);

    expect(find.text('Service indisponible'), findsOneWidget);
  });
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/message.dart';
import '../providers/chat_providers.dart';
import '../services/api_service.dart';

class ChatState {
  final List<Message> messages;
  final bool isLoading;
  final bool isSending;

  /// Réponse en cours de génération (streaming), pas encore enregistrée.
  final String partialAnswer;
  final String? error;

  const ChatState({
    this.messages = const [],
    this.isLoading = false,
    this.isSending = false,
    this.partialAnswer = '',
    this.error,
  });
}

class ChatViewModel extends Notifier<ChatState> {
  /// Nombre de messages transmis au LLM.
  static const _historyLength = 20;

  final String conversationId;

  ChatViewModel(this.conversationId);

  @override
  ChatState build() {
    return const ChatState();
  }

  Future<void> loadMessages() async {
    // La page peut être rouverte pendant la génération d'une réponse.
    if (state.isSending) return;

    state = ChatState(messages: state.messages, isLoading: true);

    try {
      final messages =
          await ref.read(chatRepositoryProvider).getMessages(conversationId);

      if (!ref.mounted) return;

      state = ChatState(messages: messages);
    } catch (e) {
      if (!ref.mounted) return;

      state = ChatState(
        messages: state.messages,
        error: 'Impossible de charger les messages.',
      );
    }
  }

  Future<void> sendMessage(String content) async {
    content = content.trim();

    if (content.isEmpty || state.isSending || state.isLoading) return;

    final repository = ref.read(chatRepositoryProvider);
    final api = ref.read(apiServiceProvider);
    // La réponse est enregistrée même si l'étudiant quitte la page.
    final link = ref.keepAlive();

    state = ChatState(messages: state.messages, isSending: true);

    try {
      final userMessage = await repository.addMessage(
        conversationId: conversationId,
        role: 'user',
        content: content,
      );

      if (!ref.mounted) return;

      final history = [...state.messages, userMessage];
      state = ChatState(messages: history, isSending: true);

      final recentHistory = history.length > _historyLength
          ? history.sublist(history.length - _historyLength)
          : history;

      var answer = '';
      await for (final text in api.sendMessage(
        recentHistory.map((message) => message.toChatJson()).toList(),
      )) {
        if (!ref.mounted) return;

        answer = text;
        state = ChatState(
          messages: history,
          isSending: true,
          partialAnswer: answer,
        );
      }

      // Seule la réponse complète est enregistrée dans Supabase.
      final assistantMessage = await repository.addMessage(
        conversationId: conversationId,
        role: 'assistant',
        content: answer,
      );

      if (!ref.mounted) return;

      state = ChatState(messages: [...history, assistantMessage]);
    } catch (e) {
      if (!ref.mounted) return;

      state = ChatState(
        messages: state.messages,
        error: e is ApiException
            ? e.message
            : 'Impossible de terminer la requête.',
      );
    } finally {
      link.close();
    }
  }
}

final chatViewModelProvider = NotifierProvider.autoDispose
    .family<ChatViewModel, ChatState, String>(ChatViewModel.new);

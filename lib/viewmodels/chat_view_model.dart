import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../repositories/conversation_repository.dart';
import '../services/chat_api_service.dart';

/// Un ViewModel par conversation : les historiques ne se mélangent pas.
final chatViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<ChatViewModel, ChatState, String>(ChatViewModel.new);

class ChatState {
  const ChatState({
    this.messages = const [],
    this.isSending = false,
    this.error,
  });

  final List<ChatMessage> messages;
  final bool isSending;
  final String? error;
}

class ChatViewModel extends AsyncNotifier<ChatState> {
  ChatViewModel(this.conversationId);

  final String conversationId;

  @override
  Future<ChatState> build() async => ChatState(
        messages: await ref
            .watch(conversationRepositoryProvider)
            .fetchMessages(conversationId),
      );

  /// Enregistre la question puis demande une réponse.
  /// Retourne false si la question n'a pas pu être enregistrée.
  Future<bool> send(String text, ChatMode mode) async {
    final current = state.value;
    final question = text.trim();
    if (current == null || current.isSending || question.isEmpty) return false;

    final message = ChatMessage.question(question, mode);
    final repository = ref.read(conversationRepositoryProvider);
    state = AsyncData(ChatState(messages: current.messages, isSending: true));

    try {
      await repository.addMessage(conversationId, message);
    } catch (_) {
      _update(ChatState(
        messages: current.messages,
        error: 'Message non enregistré',
      ));
      return false;
    }

    await _requestAnswer([...current.messages, message]);
    return true;
  }

  /// Redemande une réponse à la dernière question restée sans réponse.
  Future<void> retry() async {
    final current = state.value;
    if (current == null || current.isSending) return;
    if (current.messages.isEmpty || !current.messages.last.isUser) return;

    await _requestAnswer(current.messages);
  }

  Future<void> _requestAnswer(List<ChatMessage> messages) async {
    if (!ref.mounted) return;

    final repository = ref.read(conversationRepositoryProvider);
    // Garde le service actif si l'étudiant quitte la page avant la réponse.
    final link = ref.keepAlive();
    _update(ChatState(messages: messages, isSending: true));

    try {
      final answer = await ref.read(chatApiServiceProvider).send(messages);
      await repository.addMessage(conversationId, answer);
      _update(ChatState(messages: [...messages, answer]));
    } on ChatApiException catch (e) {
      _update(ChatState(messages: messages, error: e.message));
    } catch (_) {
      _update(ChatState(messages: messages, error: 'Réponse non enregistrée'));
    } finally {
      link.close();
    }
  }

  void _update(ChatState value) {
    if (ref.mounted) state = AsyncData(value);
  }
}

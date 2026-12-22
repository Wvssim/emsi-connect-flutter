import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../repositories/conversation_repository.dart';

final conversationsViewModelProvider = AsyncNotifierProvider.autoDispose<
    ConversationsViewModel, List<Conversation>>(ConversationsViewModel.new);

class ConversationsViewModel extends AsyncNotifier<List<Conversation>> {
  @override
  Future<List<Conversation>> build() =>
      ref.watch(conversationRepositoryProvider).fetchConversations();

  Future<Conversation> create(String title) async {
    final conversation =
        await ref.read(conversationRepositoryProvider).createConversation(title);
    if (ref.mounted) ref.invalidateSelf();
    return conversation;
  }

  Future<void> delete(String id) async {
    await ref.read(conversationRepositoryProvider).deleteConversation(id);
    if (ref.mounted) ref.invalidateSelf();
  }
}

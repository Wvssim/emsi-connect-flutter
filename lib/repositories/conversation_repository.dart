import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';
import '../models/conversation.dart';

final conversationRepositoryProvider = Provider<ConversationRepository>(
  (ref) => ConversationRepository(Supabase.instance.client),
);

/// Conversations et messages enregistrés dans Supabase (protégés par RLS).
class ConversationRepository {
  ConversationRepository(this._supabase);

  final SupabaseClient _supabase;

  Future<List<Conversation>> fetchConversations() async {
    final rows = await _supabase
        .from('conversations')
        .select()
        .eq('user_id', _supabase.auth.currentUser!.id)
        .order('created_at', ascending: false);

    return rows.map(Conversation.fromJson).toList();
  }

  Future<Conversation> createConversation(String title) async {
    final row = await _supabase
        .from('conversations')
        .insert({'title': title, 'user_id': _supabase.auth.currentUser!.id})
        .select()
        .single();

    return Conversation.fromJson(row);
  }

  /// Les messages sont supprimés en cascade par PostgreSQL.
  Future<void> deleteConversation(String id) =>
      _supabase.from('conversations').delete().eq('id', id);

  Future<List<ChatMessage>> fetchMessages(String conversationId) async {
    final rows = await _supabase
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);

    return rows.map(ChatMessage.fromJson).toList();
  }

  Future<void> addMessage(String conversationId, ChatMessage message) =>
      _supabase.from('messages').insert({
        'conversation_id': conversationId,
        ...message.toJson(),
      });
}

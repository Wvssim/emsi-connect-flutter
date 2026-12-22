import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/chat_providers.dart';
import 'chat_page.dart';

class ConversationsPage extends ConsumerWidget {
  const ConversationsPage({super.key});

  Future<void> createConversation(BuildContext context, WidgetRef ref) async {
    String title = '';

    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nouvelle conversation'),
        content: TextField(
          autofocus: true,
          onChanged: (value) => title = value,
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
          decoration: const InputDecoration(labelText: 'Titre'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, title.trim()),
            child: const Text('Créer'),
          ),
        ],
      ),
    );

    if (result == null || result.isEmpty) return;
    if (!context.mounted) return;

    try {
      await ref.read(chatRepositoryProvider).createConversation(result);

      if (!context.mounted) return;

      ref.invalidate(conversationsProvider);
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur de création')),
      );
    }
  }

  Future<void> deleteConversation(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer la conversation ?'),
        content: const Text('Tous les messages seront également supprimés.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(chatRepositoryProvider).deleteConversation(id);

      if (!context.mounted) return;

      ref.invalidate(conversationsProvider);
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur de suppression')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(conversationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes conversations'),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nouvelle conversation',
        onPressed: () => createConversation(context, ref),
        child: const Icon(Icons.add),
      ),
      body: conversations.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stackTrace) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(conversationsProvider),
            child: const Text('Réessayer'),
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Text('Aucune conversation'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final conversation = items[index];

              return Card(
                child: ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(conversation.title),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatPage(conversation: conversation),
                      ),
                    );
                  },
                  trailing: IconButton(
                    tooltip: 'Supprimer',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () =>
                        deleteConversation(context, ref, conversation.id),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

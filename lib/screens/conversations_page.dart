import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../viewmodels/conversations_view_model.dart';
import 'chat_page.dart';

class ConversationsPage extends ConsumerWidget {
  const ConversationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final conversations = ref.watch(conversationsViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assistant IA'),
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        centerTitle: true,
      ),
      body: conversations.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Erreur de chargement des conversations'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref.invalidate(conversationsViewModelProvider),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
        data: (items) => items.isEmpty
            ? const Center(child: Text('Aucune conversation pour le moment'))
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final conversation = items[index];
                  final date = conversation.createdAt.toLocal();

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: Text(conversation.title),
                      subtitle: Text(
                        MaterialLocalizations.of(context)
                            .formatCompactDate(date),
                      ),
                      trailing: IconButton(
                        tooltip: 'Supprimer',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(context, ref, conversation),
                      ),
                      onTap: () => _open(context, conversation),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Nouvelle conversation',
        onPressed: () => _create(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _open(BuildContext context, Conversation conversation) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatPage(conversation: conversation),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final title = await showDialog<String>(
      context: context,
      builder: (context) => const _TitleDialog(),
    );
    if (title == null || !context.mounted) return;

    try {
      final conversation =
          await ref.read(conversationsViewModelProvider.notifier).create(title);
      if (context.mounted) _open(context, conversation);
    } catch (_) {
      if (context.mounted) _showError(context, 'Conversation non créée');
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Conversation conversation,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la conversation ?'),
        content: Text('« ${conversation.title} » et ses messages '
            'seront définitivement supprimés.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(conversationsViewModelProvider.notifier)
          .delete(conversation.id);
    } catch (_) {
      if (context.mounted) _showError(context, 'Suppression impossible');
    }
  }

  void _showError(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _TitleDialog extends StatefulWidget {
  const _TitleDialog();

  @override
  State<_TitleDialog> createState() => _TitleDialogState();
}

class _TitleDialogState extends State<_TitleDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _controller.text.trim();
    Navigator.pop(context, title.isEmpty ? 'Nouvelle conversation' : title);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouvelle conversation'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Titre'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('Créer')),
      ],
    );
  }
}

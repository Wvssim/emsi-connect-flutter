import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/chat_message.dart';
import '../models/conversation.dart';
import '../services/chat_api_service.dart';
import '../viewmodels/chat_view_model.dart';

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.conversation});

  final Conversation conversation;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _controller = TextEditingController();
  ChatMode _mode = ChatMode.generaliste;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text;
    if (text.trim().isEmpty) return;

    _controller.clear();
    final saved = await ref
        .read(chatViewModelProvider(widget.conversation.id).notifier)
        .send(text, _mode);

    // Rend la question à l'étudiant si elle n'a pas été enregistrée.
    if (!saved && mounted && _controller.text.isEmpty) {
      _controller.text = text;
    }
  }

  Future<void> _openBrochure(int page) async {
    final opened = await launchUrl(
      ChatApiService.brochurePage(page),
      mode: LaunchMode.externalApplication,
    ).catchError((_) => false);

    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d\'ouvrir la brochure')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final provider = chatViewModelProvider(widget.conversation.id);
    final chat = ref.watch(provider);
    final canSend = chat.value?.isSending == false;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.conversation.title),
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: chat.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: ElevatedButton(
                    onPressed: () => ref.invalidate(provider),
                    child: const Text('Recharger les messages'),
                  ),
                ),
                data: (state) => _buildMessages(state),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  SegmentedButton<ChatMode>(
                    segments: const [
                      ButtonSegment(
                        value: ChatMode.generaliste,
                        icon: Icon(Icons.auto_awesome),
                        label: Text('Généraliste'),
                      ),
                      ButtonSegment(
                        value: ChatMode.emsi,
                        icon: Icon(Icons.school),
                        label: Text('Assistant EMSI'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (selection) {
                      setState(() => _mode = selection.first);
                    },
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 4,
                          // Le backend accepte 8000 caractères, préfixe inclus.
                          maxLength: 7900,
                          textInputAction: TextInputAction.send,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: _mode == ChatMode.emsi
                                ? 'Question sur l\'EMSI'
                                : 'Votre question',
                          ),
                          onSubmitted: canSend ? (_) => _send() : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Envoyer',
                        icon: const Icon(Icons.send),
                        onPressed: canSend ? _send : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages(ChatState state) {
    final waitsForAnswer =
        !state.isSending && (state.messages.lastOrNull?.isUser ?? false);

    if (state.messages.isEmpty && !state.isSending && state.error == null) {
      return const Center(child: Text('Posez votre première question'));
    }

    // Liste inversée : elle reste calée sur le dernier message.
    final items = [
      for (final message in state.messages)
        _MessageBubble(message: message, onOpenPage: _openBrochure),
      if (state.isSending)
        const Padding(
          padding: EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('L\'assistant rédige sa réponse…'),
            ],
          ),
        ),
      if (state.error != null || waitsForAnswer)
        ListTile(
          leading: const Icon(Icons.error_outline),
          title: Text(state.error ?? 'Cette question est sans réponse'),
          trailing: waitsForAnswer
              ? TextButton(
                  onPressed: () => ref
                      .read(chatViewModelProvider(widget.conversation.id)
                          .notifier)
                      .retry(),
                  child: const Text('Réessayer'),
                )
              : null,
        ),
    ].reversed.toList();

    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (context, index) => items[index],
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.onOpenPage});

  final ChatMessage message;
  final void Function(int page) onOpenPage;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground =
        message.isUser ? colors.onPrimaryContainer : colors.onSurface;

    return Align(
      alignment:
          message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: message.isUser
              ? colors.primaryContainer
              : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.isDocumentary)
              Text(
                'Assistant EMSI',
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: foreground),
              ),
            SelectableText(
              message.displayText,
              style: TextStyle(color: foreground),
            ),
            if (message.pages.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final page in message.pages)
                    ActionChip(
                      avatar: const Icon(Icons.picture_as_pdf, size: 18),
                      label: Text('Page $page'),
                      onPressed: () => onOpenPage(page),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

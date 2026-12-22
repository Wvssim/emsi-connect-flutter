import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import '../services/api_service.dart';
import '../viewmodels/chat_viewmodel.dart';

/// Mode de réponse choisi par l'étudiant (TP8, défi 1).
enum ChatMode { generaliste, emsi }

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
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      ref
          .read(chatViewModelProvider(widget.conversation.id).notifier)
          .loadMessages();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();

    if (text.isEmpty) return;

    _controller.clear();
    ref
        .read(chatViewModelProvider(widget.conversation.id).notifier)
        .sendMessage(
          _mode == ChatMode.emsi ? '${Message.emsiPrefix}$text' : text,
        );
  }

  Future<void> _openBrochure(int page) async {
    final opened = await launchUrl(
      ApiService.brochurePage(page),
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
    final busy = chat.isLoading || chat.isSending;
    final canSend = !busy && chat.error == null;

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
            if (chat.isLoading) const LinearProgressIndicator(),
            Expanded(child: _buildMessages(chat)),
            if (chat.isSending)
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text('L’assistant prépare sa réponse...'),
              ),
            if (chat.error != null)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Text(
                      chat.error!,
                      style: TextStyle(color: colors.error),
                    ),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => ref.read(provider.notifier).loadMessages(),
                      child: const Text('Actualiser'),
                    ),
                  ],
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
                          enabled: !busy,
                          maxLength: 2000,
                          textInputAction: TextInputAction.send,
                          decoration: InputDecoration(
                            counterText: '',
                            hintText: _mode == ChatMode.emsi
                                ? 'Question sur l\'EMSI'
                                : 'Votre question...',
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
    if (state.messages.isEmpty) {
      return Center(
        child: state.isLoading || state.error != null
            ? null
            : const Text('Posez votre première question'),
      );
    }

    // Liste inversée : elle reste calée sur le dernier message.
    final items = [
      for (final message in state.messages)
        _MessageBubble(message: message, onOpenPage: _openBrochure),
      if (state.partialAnswer.isNotEmpty)
        _MessageBubble(
          message: Message(
            id: '',
            conversationId: widget.conversation.id,
            role: 'assistant',
            content: state.partialAnswer,
            createdAt: DateTime.now(),
          ),
          onOpenPage: _openBrochure,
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

  final Message message;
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

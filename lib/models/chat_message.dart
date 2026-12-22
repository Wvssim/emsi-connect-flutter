/// Mode de réponse choisi dans la page de chat.
enum ChatMode { generaliste, emsi }

class ChatMessage {
  const ChatMessage({required this.role, required this.content});

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        role: json['role'] as String,
        content: json['content'] as String,
      );

  /// Crée une question ; le préfixe @emsi active le RAG côté backend.
  factory ChatMessage.question(String text, ChatMode mode) => ChatMessage(
        role: 'user',
        content: mode == ChatMode.emsi ? '$_prefix$text' : text,
      );

  static const _prefix = '@emsi ';
  static final _pagesPattern = RegExp(
    r'\n\nPages consultées \(Brochure-EMSI\.pdf\) : ([\d, ]+)$',
  );

  final String role;
  final String content;

  bool get isUser => role == 'user';

  bool get isDocumentary =>
      isUser && content.toLowerCase().startsWith(_prefix);

  /// Texte affiché : sans le préfixe ni la liste des pages.
  String get displayText => isDocumentary
      ? content.substring(_prefix.length)
      : content.replaceFirst(_pagesPattern, '');

  /// Pages de la brochure consultées pour produire la réponse.
  List<int> get pages {
    final match = isUser ? null : _pagesPattern.firstMatch(content);
    if (match == null) return const [];

    return match
        .group(1)!
        .split(',')
        .map((page) => int.parse(page.trim()))
        .toList();
  }

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

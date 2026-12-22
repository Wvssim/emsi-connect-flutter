class Message {
  /// TP8 : préfixe qui active le mode documentaire du backend.
  static const emsiPrefix = '@emsi ';
  static final _pagesPattern = RegExp(
    r'\n\nPages consultées \(Brochure-EMSI\.pdf\) : ([\d, ]+)$',
  );

  final String id;
  final String conversationId;
  final String role;
  final String content;
  final DateTime createdAt;

  const Message({
    required this.id,
    required this.conversationId,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'] as String,
      conversationId: json['conversation_id'] as String,
      role: json['role'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  bool get isUser => role == 'user';

  bool get isDocumentary =>
      isUser && content.toLowerCase().startsWith(emsiPrefix);

  /// Texte affiché : sans le préfixe ni la liste des pages.
  String get displayText => isDocumentary
      ? content.substring(emsiPrefix.length)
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

  Map<String, String> toChatJson() {
    return {
      'role': role,
      'content': content,
    };
  }
}

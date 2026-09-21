/// Un chat de la lista de recientes.
class Conversation {
  Conversation({
    required this.id,
    required this.title,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final DateTime updatedAt;

  factory Conversation.fromJson(Map<String, dynamic> json) {
    final title = (json['title'] ?? '').toString().trim();
    return Conversation(
      id: (json['id'] ?? '').toString(),
      title: title.isEmpty ? 'Nuevo chat' : title,
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
    );
  }
}

/// Cuando fue el ultimo mensaje, en palabras. [now] se pasa en los tests.
String relativeTime(DateTime when, {DateTime? now}) {
  final difference = (now ?? DateTime.now()).difference(when);

  if (difference.isNegative || difference.inMinutes < 1) {
    return 'ahora';
  }
  if (difference.inMinutes < 60) {
    return 'hace ${difference.inMinutes} min';
  }
  if (difference.inHours < 24) {
    return 'hace ${difference.inHours} h';
  }
  if (difference.inDays == 1) {
    return 'ayer';
  }
  if (difference.inDays < 7) {
    return 'hace ${difference.inDays} dias';
  }
  return '${when.day}/${when.month}/${when.year}';
}

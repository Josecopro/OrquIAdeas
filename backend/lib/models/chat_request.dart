class ChatRequest {
  ChatRequest({
    required this.query,
    required this.deviceId,
    required this.conversationId,
  });

  final String query;

  /// Id del dispositivo = la cuenta. Vacio = no se guarda historial.
  final String deviceId;

  /// Chat al que pertenece la pregunta. Vacio = se abre uno nuevo.
  final String conversationId;

  factory ChatRequest.fromJson(Map<String, dynamic> json) {
    return ChatRequest(
      query: (json['query'] ?? '').toString().trim(),
      deviceId: (json['device_id'] ?? '').toString().trim(),
      conversationId: (json['conversation_id'] ?? '').toString().trim(),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../../../core/network/api_client.dart';
import '../data/chat_repository.dart';
import '../domain/chat_message.dart';
import '../domain/conversation.dart';

const Color _green = Color(0xFF2B6F4C);
const Color _darkGreen = Color(0xFF184734);
const Color _accent = Color(0xFFCB8C44);
const Color _ink = Color(0xFF5C5748);

/// Preguntas de ejemplo del estado vacio. El tutorial promete que se pueden
/// tocar, asi que se mandan solas.
const List<String> _suggestions = <String>[
  '¿Cómo hago un biofiltro casero?',
  '¿Sirve el carbón activado para agua lluvia?',
  '¿Puedo reutilizar el agua de riego?',
];

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.deviceId});

  /// Id del dispositivo: con el se guardan y se recuperan los chats.
  final String deviceId;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ChatRepository _repository = ChatRepository();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = <ChatMessage>[];

  List<Conversation> _conversations = const <Conversation>[];
  String? _conversationId;
  bool _isSending = false;
  bool _isOpening = false;
  bool _serverIsWakingUp = false;
  Timer? _wakeUpTimer;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  @override
  void dispose() {
    _wakeUpTimer?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadConversations() async {
    try {
      final conversations = await _repository.conversations(widget.deviceId);
      if (!mounted) {
        return;
      }
      setState(() => _conversations = conversations);
    } catch (error) {
      // La lista de recientes es un extra: sin ella se puede chatear igual.
      debugPrint('[chat-ui] Recientes no cargados: $error');
    }
  }

  Future<void> _openConversation(Conversation conversation) async {
    setState(() {
      _conversationId = conversation.id;
      _messages.clear();
      _isOpening = true;
    });

    try {
      final messages = await _repository.messages(
        conversation.id,
        deviceId: widget.deviceId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _messages
          ..clear()
          ..addAll(messages);
        _isOpening = false;
      });
      _scrollToBottom();
    } catch (error) {
      debugPrint('[chat-ui] Chat no abierto: $error');
      if (!mounted) {
        return;
      }
      setState(() => _isOpening = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pude abrir ese chat. Revisa tu internet.'),
        ),
      );
    }
  }

  void _startNewChat() {
    setState(() {
      _conversationId = null;
      _messages.clear();
      _isOpening = false;
    });
  }

  Future<void> _send([String? preset]) async {
    final query = (preset ?? _controller.text).trim();
    if (query.isEmpty || _isSending) {
      return;
    }

    setState(() {
      _isSending = true;
      _messages.add(
        ChatMessage(
          author: Author.user,
          text: query,
          timestamp: DateTime.now(),
        ),
      );
      _controller.clear();
    });
    _scrollToBottom();

    // Render duerme el servicio gratuito a los 15 minutos: el primer mensaje
    // puede tardar medio minuto y el usuario tiene que ver que no se colgo.
    _wakeUpTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) {
        setState(() => _serverIsWakingUp = true);
      }
    });

    try {
      final reply = await _repository.ask(
        query,
        deviceId: widget.deviceId,
        conversationId: _conversationId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _conversationId ??= reply.conversationId;
        _messages.add(
          ChatMessage(
            author: Author.assistant,
            text: reply.answer,
            timestamp: DateTime.now(),
          ),
        );
      });
      unawaited(_loadConversations());
    } catch (error, stackTrace) {
      // El detalle tecnico se queda en el log: al caficultor no le sirve.
      debugPrint('[chat-ui] Fallo la peticion: $error');
      debugPrint('[chat-ui] Stack: $stackTrace');
      if (!mounted) {
        return;
      }
      setState(() {
        _messages.add(
          ChatMessage(
            author: Author.assistant,
            text: error is ApiUnavailable
                ? 'No pude conectarme. Revisa que tengas internet y vuelve a '
                    'intentar: si el servidor estaba dormido, el siguiente '
                    'mensaje sale más rápido.'
                : 'Algo salió mal al responder. Intenta de nuevo en un momento.',
            timestamp: DateTime.now(),
          ),
        );
      });
    } finally {
      _wakeUpTimer?.cancel();
      if (mounted) {
        setState(() {
          _isSending = false;
          _serverIsWakingUp = false;
        });
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('OrquIAdeas'),
        backgroundColor: _green,
        foregroundColor: Colors.white,
        actions: <Widget>[
          IconButton(
            tooltip: 'Nuevo chat',
            onPressed: _isSending ? null : _startNewChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
      drawer: _RecentChatsDrawer(
        conversations: _conversations,
        currentId: _conversationId,
        onNewChat: _startNewChat,
        onOpen: _openConversation,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFF4EFE4), Color(0xFFE7F1EA)],
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: <Widget>[
              Expanded(child: _buildBody()),
              if (_serverIsWakingUp) const _WakingUpBanner(),
              _Composer(
                controller: _controller,
                isSending: _isSending,
                onSend: _send,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isOpening) {
      return const Center(child: CircularProgressIndicator(color: _green));
    }
    if (_messages.isEmpty) {
      return _EmptyState(onPick: _isSending ? null : _send);
    }

    // Una burbuja extra mientras el modelo escribe.
    final itemCount = _messages.length + (_isSending ? 1 : 0);

    return SelectionArea(
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        itemCount: itemCount,
        itemBuilder: (BuildContext context, int index) {
          if (index == _messages.length) {
            return const _TypingBubble();
          }
          return _Bubble(message: _messages[index]);
        },
      ),
    );
  }
}

class _RecentChatsDrawer extends StatelessWidget {
  const _RecentChatsDrawer({
    required this.conversations,
    required this.currentId,
    required this.onNewChat,
    required this.onOpen,
  });

  final List<Conversation> conversations;
  final String? currentId;
  final VoidCallback onNewChat;
  final ValueChanged<Conversation> onOpen;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: const Color(0xFFF8F5EF),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: _Wordmark(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _green,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  onNewChat();
                },
                icon: const Icon(Icons.add),
                label: const Text(
                  'Nuevo chat',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 20, 8),
              child: Text(
                'RECIENTES',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ),
            Expanded(
              child: conversations.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        'Todavía no tienes chats guardados. El primero aparece '
                        'aquí apenas hagas una pregunta.',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: _ink,
                          height: 1.4,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      itemCount: conversations.length,
                      itemBuilder: (BuildContext context, int index) {
                        final conversation = conversations[index];
                        final isCurrent = conversation.id == currentId;
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          selected: isCurrent,
                          selectedTileColor: const Color(0xFFE7F1EA),
                          leading: Icon(
                            Icons.chat_bubble_outline,
                            size: 20,
                            color: isCurrent ? _green : _ink,
                          ),
                          title: Text(
                            conversation.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight:
                                  isCurrent ? FontWeight.w700 : FontWeight.w500,
                              color: isCurrent ? _darkGreen : const Color(0xFF221E16),
                            ),
                          ),
                          subtitle: Text(
                            relativeTime(conversation.updatedAt),
                            style: const TextStyle(fontSize: 11.5, color: _ink),
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            onOpen(conversation);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(color: _green, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: const Text(
            'IA',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Text.rich(
          TextSpan(
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: _darkGreen,
            ),
            children: <TextSpan>[
              TextSpan(text: 'Orqu'),
              TextSpan(text: 'IA', style: TextStyle(color: Color(0xFFA76A28))),
              TextSpan(text: 'deas'),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onPick});

  /// Nulo mientras se manda un mensaje: evita disparar dos preguntas.
  final ValueChanged<String>? onPick;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
      children: <Widget>[
        const Text(
          'Hola, soy OrquIAdeas',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            color: _darkGreen,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Te ayudo a transformar la cascarilla de café en biofiltros, carbón '
          'activado y agua reutilizable. Pregúntame con tus propias palabras.',
          style: TextStyle(fontSize: 15, color: _ink, height: 1.45),
        ),
        const SizedBox(height: 26),
        const Text(
          'Por ejemplo',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: _darkGreen,
          ),
        ),
        const SizedBox(height: 12),
        ..._suggestions.map(
          (String suggestion) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SuggestionChip(
              text: suggestion,
              onTap: onPick == null ? null : () => onPick!(suggestion),
            ),
          ),
        ),
      ],
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _accent, width: 1.2),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5D3B1F),
                  ),
                ),
              ),
              const Icon(Icons.north_east, size: 16, color: _accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.author == Author.user;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        // Proporcional: con un ancho fijo las burbujas tocaban los dos bordes
        // en pantallas de 360 dp.
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser ? _green : const Color.fromRGBO(255, 255, 255, 0.92),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 8,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: isUser
            ? Text(
                message.text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  height: 1.35,
                ),
              )
            : MarkdownBody(
                data: message.text,
                styleSheet: MarkdownStyleSheet(
                  p: const TextStyle(
                    color: Color(0xFF1B1B1B),
                    fontSize: 15,
                    height: 1.35,
                  ),
                ),
              ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color.fromRGBO(255, 255, 255, 0.92),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: 14,
              width: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: _green),
            ),
            SizedBox(width: 10),
            Text(
              'Escribiendo...',
              style: TextStyle(fontSize: 14, color: _ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _WakingUpBanner extends StatelessWidget {
  const _WakingUpBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: const Color(0xFFFDF2E0),
      child: const Text(
        'El servidor estaba dormido y se está despertando. La primera '
        'respuesta puede tardar hasta un minuto.',
        style: TextStyle(fontSize: 12.5, color: Color(0xFF5D3B1F), height: 1.35),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.isSending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isSending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                hintText: 'Pregunta sobre cascarilla de café...',
                filled: true,
                fillColor: const Color(0xFFF2F5F3),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              fixedSize: const Size(52, 52),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: isSending ? null : onSend,
            child: isSending
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}

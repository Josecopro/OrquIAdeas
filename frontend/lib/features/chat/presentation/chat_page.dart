import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/voice.dart';
import '../../juegos/presentation/juegos_page.dart';
import '../../onboarding/presentation/recorrido.dart';
import '../data/chat_repository.dart';
import '../domain/chat_message.dart';
import '../domain/conversation.dart';

const Color _green = Color(0xFF2B6F4C);
const Color _darkGreen = Color(0xFF184734);
const Color _accent = Color(0xFFCB8C44);
const Color _ink = Color(0xFF5C5748);

/// Preguntas de ejemplo del estado vacio. El tutorial promete que se pueden
/// tocar, asi que se mandan solas.
/// Los controles que senala la guia de inicio.
class _Focos {
  final GlobalKey mic = GlobalKey();
  final GlobalKey campo = GlobalKey();
  final GlobalKey enviar = GlobalKey();
  final GlobalKey ejemplo = GlobalKey();
  final GlobalKey juegos = GlobalKey();
  final GlobalKey menu = GlobalKey();
  final GlobalKey nuevo = GlobalKey();
}

const List<String> _suggestions = <String>[
  '¿Cómo hago un biofiltro casero?',
  '¿Sirve el carbón activado para agua lluvia?',
  '¿Puedo reutilizar el agua de riego?',
];

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.deviceId,
    this.mostrarGuia = false,
    this.alVerGuia,
  });

  /// Id del dispositivo: con el se guardan y se recuperan los chats.
  final String deviceId;

  /// La guia de inicio encima del chat, la primera vez que se abre la app.
  final bool mostrarGuia;

  /// Al terminar o saltar la guia: para no volver a mostrarla sola.
  final VoidCallback? alVerGuia;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ChatRepository _repository = ChatRepository();
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = <ChatMessage>[];

  final VoiceService _voice = VoiceService();

  List<Conversation> _conversations = const <Conversation>[];
  String? _conversationId;
  bool _isSending = false;
  bool _isOpening = false;
  bool _serverIsWakingUp = false;
  Timer? _wakeUpTimer;

  /// Se apaga solo si el telefono resulta no tener con que escuchar.
  bool _hayMicrofono = true;
  bool _escuchando = false;
  int? _leyendo;

  final _Focos _focos = _Focos();
  late bool _guia = widget.mostrarGuia;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  void _verGuia() {
    _callarLoQueSuene();
    setState(() => _guia = true);
  }

  void _terminarGuia() {
    setState(() => _guia = false);
    widget.alVerGuia?.call();
  }

  List<Paso> get _pasos => <Paso>[
        const Paso(
          titulo: '¡Bienvenido a OrquIAdeas!',
          texto: 'Te ayudo a aprovechar la cascarilla de café. No necesitas '
              'cuenta ni contraseña: la app te reconoce sola.',
        ),
        Paso(
          foco: _focos.mic,
          titulo: 'Nuevo: pregunta hablando',
          texto: 'Toca el micrófono y habla. Tu pregunta se envía sola '
              'cuando dejas de hablar.',
        ),
        Paso(
          foco: _focos.campo,
          titulo: 'O escribe',
          texto: 'Toca aquí y escribe tu pregunta con tus propias palabras.',
        ),
        Paso(
          foco: _focos.enviar,
          titulo: 'Enviar',
          texto: 'El botón verde envía lo que escribiste.',
        ),
        Paso(
          foco: _focos.ejemplo,
          titulo: '¿No sabes qué preguntar?',
          texto: 'Toca un ejemplo y se pregunta solo.',
        ),
        Paso(
          foco: _focos.juegos,
          titulo: 'Nuevo: juegos para niños',
          texto: 'Para que los niños aprendan cómo se limpia el agua. '
              'Funcionan sin internet.',
        ),
        Paso(
          foco: _focos.menu,
          titulo: 'El menú',
          texto: 'Aquí están tus chats guardados, los juegos y esta guía.',
        ),
        Paso(
          foco: _focos.nuevo,
          titulo: 'Nuevo chat',
          texto: 'Empieza una conversación desde cero.',
        ),
        const Paso(
          icono: Icons.volume_up_rounded,
          titulo: 'Escucha las respuestas',
          texto: 'Cada respuesta trae un parlante. Tócalo y te la leo en voz '
              'alta.',
        ),
      ];

  @override
  void dispose() {
    _wakeUpTimer?.cancel();
    unawaited(_voice.callar());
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
    _callarLoQueSuene();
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
      // "Revisa tu internet" solo si de verdad no hubo conexion: con la base
      // caida el internet del usuario esta bien y el consejo lo confunde.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ApiUnavailable
                ? 'No pude abrir ese chat. Revisa tu internet.'
                : 'Tus chats guardados no están disponibles en este momento. '
                    'Puedes seguir preguntando.',
          ),
        ),
      );
    }
  }

  void _startNewChat() {
    _callarLoQueSuene();
    setState(() {
      _conversationId = null;
      _messages.clear();
      _isOpening = false;
    });
  }

  /// Al cambiar de chat, la lista de mensajes se vacia: dejar la voz leyendo
  /// dejaria sonando un texto que ya no esta en pantalla, y el indice de
  /// [_leyendo] pasaria a apuntar a otro mensaje.
  void _callarLoQueSuene() {
    if (_leyendo == null) {
      return;
    }
    unawaited(_voice.callar());
    setState(() => _leyendo = null);
  }

  Future<void> _send([String? preset, bool desdeVoz = false]) async {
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
      // Quien pregunto hablando probablemente tampoco quiere leer la
      // respuesta: se la lee sola, sin tener que buscar el altavoz.
      if (desdeVoz) {
        unawaited(_leer(_messages.length - 1));
      }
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
            text: switch (error) {
              ApiUnavailable() =>
                'No pude conectarme. Revisa que tengas internet y vuelve a '
                    'intentar: si el servicio se estaba encendiendo, el '
                    'siguiente mensaje sale más rápido.',
              ApiError(servicioCaido: true) =>
                'El servicio no está funcionando en este momento. Intenta '
                    'de nuevo en unos minutos.',
              _ => 'Algo salió mal al responder. Intenta de nuevo en un '
                  'momento.',
            },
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

  /// Lo que TalkBack dice en voz alta cuando el estado cambia sin que cambie
  /// el foco. Sin esto, quien no ve la pantalla no sabe si el microfono
  /// arranco.
  void _anunciar(String mensaje) {
    if (!mounted) {
      return;
    }
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        mensaje,
        TextDirection.ltr,
      ),
    );
  }

  /// Un toque arranca el dictado; el siguiente lo corta y manda lo que haya.
  Future<void> _microfono() async {
    if (_escuchando) {
      _terminarDictado(await _voice.dejarDeEscuchar());
      return;
    }

    if (!await _voice.preparar()) {
      if (!mounted) {
        return;
      }
      // Se dice en una frase y se quita el boton: dejarlo ahi sin funcionar es
      // peor que no haberlo puesto.
      setState(() => _hayMicrofono = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Este teléfono no puede escuchar. Escribe tu pregunta y te '
            'respondo igual.',
          ),
        ),
      );
      return;
    }

    _controller.clear();
    setState(() => _escuchando = true);
    unawaited(HapticFeedback.mediumImpact());
    _anunciar('Escuchando. Habla ahora.');

    await _voice.escuchar(
      onTexto: (String texto, bool esFinal) {
        if (!mounted) {
          return;
        }
        // El texto crece en la caja mientras se habla: quien sí ve la pantalla
        // necesita saber que la esta entendiendo.
        _controller.value = TextEditingValue(
          text: texto,
          selection: TextSelection.collapsed(offset: texto.length),
        );
        if (esFinal) {
          _terminarDictado(texto);
        }
      },
      onFin: () => _terminarDictado(_controller.text),
    );
  }

  /// Cierra el dictado una sola vez: el resultado final y el aviso de que el
  /// reconocedor se apago llegan los dos, y en cualquier orden.
  void _terminarDictado(String texto) {
    if (!_escuchando || !mounted) {
      return;
    }
    setState(() => _escuchando = false);
    unawaited(HapticFeedback.lightImpact());

    final pregunta = texto.trim();
    if (pregunta.isEmpty) {
      _anunciar('No entendí nada. Toca el micrófono e intenta otra vez.');
      return;
    }
    unawaited(_send(pregunta, true));
  }

  /// Lee en voz alta el mensaje [index], o lo calla si ya estaba sonando.
  Future<void> _leer(int index) async {
    if (_leyendo == index) {
      await _voice.callar();
      if (mounted) {
        setState(() => _leyendo = null);
      }
      return;
    }

    setState(() => _leyendo = index);
    await _voice.leer(_messages[index].text);
    // Si mientras sonaba se toco el altavoz de otro mensaje, ese otro ya es el
    // que manda: este no debe apagar nada.
    if (mounted && _leyendo == index) {
      setState(() => _leyendo = null);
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
    return Stack(
      children: <Widget>[
        _scaffold(),
        if (_guia)
          Positioned.fill(
            child: Recorrido(
              pasos: _pasos,
              voz: _voice,
              alTerminar: _terminarGuia,
            ),
          ),
      ],
    );
  }

  Widget _scaffold() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('OrquIAdeas'),
        backgroundColor: _green,
        foregroundColor: Colors.white,
        // Explicito y no el automatico: la guia lo tiene que poder senalar.
        leading: Builder(
          builder: (BuildContext context) => IconButton(
            key: _focos.menu,
            tooltip: 'Menú',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu),
          ),
        ),
        actions: <Widget>[
          IconButton(
            key: _focos.nuevo,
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
        onGuia: _verGuia,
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
                onMic: _hayMicrofono ? _microfono : null,
                isListening: _escuchando,
                focos: _focos,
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
      return _EmptyState(onPick: _isSending ? null : _send, focos: _focos);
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
          return _Bubble(
            message: _messages[index],
            isSpeaking: _leyendo == index,
            onListen: () => _leer(index),
          );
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
    required this.onGuia,
  });

  final List<Conversation> conversations;
  final String? currentId;
  final VoidCallback onNewChat;
  final ValueChanged<Conversation> onOpen;
  final VoidCallback onGuia;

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
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _darkGreen,
                  side: const BorderSide(color: _accent, width: 1.2),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  _abrirJuegos(context);
                },
                icon: const Icon(Icons.sports_esports),
                label: const Text(
                  'Juegos para niños',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: _ink,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  onGuia();
                },
                icon: const Icon(Icons.help_outline_rounded),
                label: const Text(
                  'Cómo usar la app',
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
                              color: isCurrent
                                  ? _darkGreen
                                  : const Color(0xFF221E16),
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
          decoration:
              const BoxDecoration(color: _green, shape: BoxShape.circle),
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
  const _EmptyState({required this.onPick, required this.focos});

  /// Nulo mientras se manda un mensaje: evita disparar dos preguntas.
  final ValueChanged<String>? onPick;
  final _Focos focos;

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
            key: suggestion == _suggestions.first ? focos.ejemplo : null,
            padding: const EdgeInsets.only(bottom: 10),
            child: _SuggestionChip(
              text: suggestion,
              onTap: onPick == null ? null : () => onPick!(suggestion),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Aqui y no solo en el menu lateral: el menu esta escondido detras de
        // la hamburguesa, y los padres tienen que ver los juegos apenas
        // abren la app.
        Material(
          key: focos.juegos,
          color: const Color(0xFFE7F1EA),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _abrirJuegos(context),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  Icon(Icons.sports_esports, color: _green, size: 32),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Juegos para aprender jugando',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _darkGreen,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Para que los niños descubran cómo se limpia el '
                          'agua.',
                          style: TextStyle(fontSize: 13, color: _ink),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: _green),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

void _abrirJuegos(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
        builder: (BuildContext context) => const JuegosPage()),
  );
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
  const _Bubble({
    required this.message,
    this.onListen,
    this.isSpeaking = false,
  });

  final ChatMessage message;

  /// Solo las respuestas del asistente se leen en voz alta.
  final VoidCallback? onListen;
  final bool isSpeaking;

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
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  MarkdownBody(
                    data: message.text,
                    styleSheet: MarkdownStyleSheet(
                      p: const TextStyle(
                        color: Color(0xFF1B1B1B),
                        fontSize: 15,
                        height: 1.35,
                      ),
                    ),
                  ),
                  if (onListen != null)
                    IconButton(
                      onPressed: onListen,
                      // El tooltip es tambien lo que lee TalkBack.
                      tooltip: isSpeaking
                          ? 'Parar la lectura'
                          : 'Escuchar esta respuesta',
                      color: _green,
                      icon: Icon(
                        isSpeaking
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_rounded,
                      ),
                    ),
                ],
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
        'El servicio se está encendiendo. La primera respuesta puede '
        'tardar hasta un minuto.',
        style:
            TextStyle(fontSize: 12.5, color: Color(0xFF5D3B1F), height: 1.35),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.isSending,
    required this.onSend,
    required this.onMic,
    required this.isListening,
    required this.focos,
  });

  final TextEditingController controller;
  final bool isSending;
  final VoidCallback onSend;

  /// Nulo cuando el telefono no tiene con que escuchar: entonces no se dibuja
  /// el boton en vez de dejar uno muerto.
  final VoidCallback? onMic;
  final bool isListening;
  final _Focos focos;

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
          if (onMic != null) ...<Widget>[
            _SquareButton(
              key: focos.mic,
              onPressed: isSending ? null : onMic,
              // Mismo texto para el tooltip y para el lector de pantalla.
              tooltip: isListening ? 'Dejar de dictar' : 'Dictar tu pregunta',
              background: isListening ? _accent : const Color(0xFFF2F5F3),
              foreground: isListening ? Colors.white : _green,
              icon: isListening ? Icons.stop_rounded : Icons.mic_rounded,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: TextField(
              key: focos.campo,
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                hintText: isListening
                    ? 'Escuchando... habla ahora'
                    : 'Escribe tu pregunta...',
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
            key: focos.enviar,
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

/// 52x52: por encima de los 48 dp que pide Material para algo que se toca con
/// el dedo, y del mismo tamano que el boton de enviar.
class _SquareButton extends StatelessWidget {
  const _SquareButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    required this.background,
    required this.foreground,
    required this.icon,
  });

  final VoidCallback? onPressed;
  final String tooltip;
  final Color background;
  final Color foreground;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          fixedSize: const Size(52, 52),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        onPressed: onPressed,
        child: Icon(icon),
      ),
    );
  }
}

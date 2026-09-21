import 'package:flutter/material.dart';

import '../data/onboarding_prefs.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({Key? key, required this.onDone}) : super(key: key);

  final VoidCallback onDone;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  int _index = 0;

  static const int _pageCount = 4;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await OnboardingPrefs.markOnboardingSeen();
    widget.onDone();
  }

  void _next() {
    if (_index == _pageCount - 1) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _pageCount - 1;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFF4EFE4), Color(0xFFE7F1EA)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: TextButton(
                    onPressed: _finish,
                    child: const Text(
                      'Saltar',
                      style: TextStyle(
                        color: Color(0xFF5C5748),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (int value) => setState(() => _index = value),
                  children: const <Widget>[
                    _WelcomeSlide(),
                    _ScreenTourSlide(),
                    _StepsSlide(),
                    _TipsSlide(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List<Widget>.generate(_pageCount, (int i) {
                        final bool active = i == _index;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: active ? 22 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: active
                                ? const Color(0xFF2B6F4C)
                                : const Color(0xFFCFD9CF),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2B6F4C),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _next,
                        child: Text(
                          isLast ? 'Comenzar a chatear' : 'Siguiente',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideScaffold extends StatelessWidget {
  const _SlideScaffold({
    required this.title,
    required this.body,
    this.lede,
  });

  final String title;
  final Widget body;
  final String? lede;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF184734),
              height: 1.2,
            ),
          ),
          if (lede != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              lede!,
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFF5C5748),
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 22),
          body,
        ],
      ),
    );
  }
}

class _WelcomeSlide extends StatelessWidget {
  const _WelcomeSlide();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: Color(0xFF2B6F4C),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Text(
                  'IA',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF184734),
                  ),
                  children: <TextSpan>[
                    TextSpan(text: 'Orqu'),
                    TextSpan(
                      text: 'IA',
                      style: TextStyle(color: Color(0xFFA76A28)),
                    ),
                    TextSpan(text: 'deas'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            '¡Bienvenido!',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF184734),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Soy tu asistente virtual para aprovechar la cascarilla de café: '
            'biofiltros, carbón activado y reutilización de agua. '
            'Escríbeme como si le escribieras a una persona por mensaje de '
            'texto y te respondo al instante.',
            style: TextStyle(fontSize: 15, color: Color(0xFF5C5748), height: 1.45),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFE7F1EA),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE4DFD0)),
            ),
            child: const Text(
              'No necesitas crear una cuenta ni una contraseña: la app te '
              'reconoce sola apenas la abres.',
              style: TextStyle(
                fontSize: 13.5,
                color: Color(0xFF184734),
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScreenTourSlide extends StatelessWidget {
  const _ScreenTourSlide();

  @override
  Widget build(BuildContext context) {
    return _SlideScaffold(
      title: 'Conoce la pantalla',
      lede: 'Estas son las partes que vas a usar cada vez que converses '
          'con OrquIAdeas.',
      body: Column(
        children: const <Widget>[
          _ScreenTourMock(),
          SizedBox(height: 20),
          _LegendRow(number: 1, label: 'Barra verde: nombre de la app.'),
          _LegendRow(
            number: 2,
            label: 'Temas sugeridos: ideas de preguntas.',
          ),
          _LegendRow(
            number: 3,
            label: 'Conversación: aquí aparecen tus mensajes.',
          ),
          _LegendRow(number: 4, label: 'Campo de texto: donde escribes.'),
          _LegendRow(
            number: 5,
            label: 'Botón enviar: el círculo verde con la flecha.',
          ),
        ],
      ),
    );
  }
}

class _ScreenTourMock extends StatelessWidget {
  const _ScreenTourMock();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x22184734),
            blurRadius: 14,
            offset: Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Stack(
            children: <Widget>[
              Container(
                width: double.infinity,
                color: const Color(0xFF2B6F4C),
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: const Center(
                  child: Text(
                    'OrquIAdeas',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const Positioned(top: 4, left: 12, child: _NumberBadge(1)),
            ],
          ),
          Stack(
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: const <Widget>[
                    _TopicChipMock('Biofiltros'),
                    _TopicChipMock('Carbón activado'),
                  ],
                ),
              ),
              const Positioned(top: 2, right: 8, child: _NumberBadge(2)),
            ],
          ),
          Stack(
            children: <Widget>[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 220),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F0E6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Hola, soy OrquIAdeas. ¿En qué te ayudo hoy?',
                      style: TextStyle(fontSize: 11.5, color: Color(0xFF221E16)),
                    ),
                  ),
                ),
              ),
              const Positioned(top: 0, left: 100, child: _NumberBadge(3)),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFE4DFD0))),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF2F5F3),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Escribe tu pregunta...',
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF8A8A80)),
                        ),
                      ),
                      const Positioned(top: -6, left: 0, child: _NumberBadge(4)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2B6F4C),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                    const Positioned(top: -6, right: -4, child: _NumberBadge(5)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NumberBadge extends StatelessWidget {
  const _NumberBadge(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: const BoxDecoration(
        color: Color(0xFFA76A28),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        '$number',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _TopicChipMock extends StatelessWidget {
  const _TopicChipMock(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFCB8C44)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Color(0xFF5D3B1F),
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  const _LegendRow({required this.number, required this.label});

  final int number;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _NumberBadge(number),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13.5, color: Color(0xFF5C5748)),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepsSlide extends StatelessWidget {
  const _StepsSlide();

  static const List<Map<String, String>> _steps = <Map<String, String>>[
    <String, String>{
      'title': 'Toca el campo de texto',
      'body': 'Se abrirá el teclado de tu celular.',
    },
    <String, String>{
      'title': 'Escribe tu pregunta',
      'body': 'Con tus propias palabras, como si hablaras con alguien.',
    },
    <String, String>{
      'title': 'Toca el botón verde',
      'body': 'El círculo con la flecha envía tu pregunta.',
    },
    <String, String>{
      'title': 'Espera unos segundos',
      'body': 'Verás un círculo girando mientras piensa la respuesta.',
    },
    <String, String>{
      'title': 'Lee la respuesta',
      'body': 'Aparece en un globo blanco del lado izquierdo.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return _SlideScaffold(
      title: 'Enviar tu primera pregunta',
      lede: 'Sigue estos pasos en orden cada vez que quieras preguntar algo.',
      body: Column(
        children: List<Widget>.generate(_steps.length, (int i) {
          final bool isLast = i == _steps.length - 1;
          final Map<String, String> step = _steps[i];
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Column(
                  children: <Widget>[
                    Container(
                      width: 30,
                      height: 30,
                      decoration: const BoxDecoration(
                        color: Color(0xFF2B6F4C),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          color: const Color(0xFFE4DFD0),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          step['title']!,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF184734),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          step['body']!,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF5C5748),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _TipsSlide extends StatelessWidget {
  const _TipsSlide();

  static const List<String> _tips = <String>[
    'Escribe tal como hablas; no necesitas comandos especiales.',
    'Haz una pregunta a la vez para recibir respuestas más claras.',
    'Si no sabes qué preguntar, toca uno de los temas sugeridos.',
    'Puedes seguir preguntando todo lo que necesites.',
  ];

  static const List<String> _examples = <String>[
    '¿Cómo hago un biofiltro casero?',
    '¿Sirve el carbón activado para agua de lluvia?',
    '¿Puedo reutilizar el agua de riego?',
  ];

  @override
  Widget build(BuildContext context) {
    return _SlideScaffold(
      title: 'Listo para empezar',
      lede: 'Algunos consejos y preguntas de ejemplo por si no sabes '
          'por dónde comenzar.',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ..._tips.map(
            (String tip) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: const BoxDecoration(
                      color: Color(0xFFE7F1EA),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.check,
                      size: 13,
                      color: Color(0xFF184734),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tip,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF5C5748),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Ejemplos de preguntas',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF184734),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _examples
                .map((String e) => _TopicChipMock(e))
                .toList(growable: false),
          ),
        ],
      ),
    );
  }
}

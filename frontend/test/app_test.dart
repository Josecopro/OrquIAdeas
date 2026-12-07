import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:orquiadeas/core/network/api_client.dart';
import 'package:orquiadeas/core/services/ai_service.dart';
import 'package:orquiadeas/core/services/session.dart';
import 'package:orquiadeas/core/services/sonidos.dart';
import 'package:orquiadeas/core/services/voice.dart';
import 'package:orquiadeas/features/chat/data/chat_repository.dart';
import 'package:orquiadeas/features/chat/domain/chat_message.dart';
import 'package:orquiadeas/features/chat/domain/conversation.dart';
import 'package:orquiadeas/features/chat/presentation/chat_page.dart';
import 'package:orquiadeas/features/juegos/data/progreso_filtro.dart';
import 'package:orquiadeas/features/onboarding/presentation/recorrido.dart'
    show Recorrido;
import 'package:orquiadeas/features/juegos/data/progreso_horno.dart';
import 'package:orquiadeas/features/juegos/domain/filtro.dart';
import 'package:orquiadeas/features/juegos/domain/reglas.dart';
import 'package:orquiadeas/features/juegos/presentation/filtro/botella.dart'
    show BotonMaterial;
import 'package:orquiadeas/features/juegos/presentation/filtro/filtro_page.dart'
    show Burbuja;
import 'package:orquiadeas/features/juegos/presentation/juegos_page.dart';
import 'package:orquiadeas/features/juegos/presentation/zona_de_toque.dart';

/// Repositorio con el backend simulado. Ejercita el camino real:
/// ApiClient -> AiService -> ChatRepository.
ChatRepository _repository(
  Object Function(http.Request request) respond, {
  List<http.Request>? seen,
}) {
  final client = MockClient((http.Request request) async {
    seen?.add(request);
    final result = respond(request);
    if (result is http.Response) {
      return result;
    }
    return http.Response(
      jsonEncode(result),
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );
  });

  return ChatRepository(
    aiService: AiService(
      apiClient: ApiClient(baseUrl: 'http://backend.test', httpClient: client),
    ),
  );
}

void main() {
  test('el id del dispositivo se crea una vez y no cambia', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});

    final first = await Session.deviceId();
    final second = await Session.deviceId();

    expect(first, hasLength(32));
    expect(second, first);
    expect(
      SharedPreferences.getInstance().then((p) => p.getString('device_id')),
      completion(first),
    );
  });

  test('una respuesta sin conversation_id no rompe nada', () async {
    // Pasa cuando Supabase falla: el backend contesta igual, pero el chat no
    // se guardo y no debe quedar apuntando a una conversacion inexistente.
    final repository = _repository(
      (_) => <String, dynamic>{'answer': 'Usa cascarilla seca.'},
    );

    final reply = await repository.ask(
      'Como hago un biofiltro?',
      deviceId: 'a1b2c3d4e5f60718a1b2c3d4e5f60718',
    );

    expect(reply.answer, 'Usa cascarilla seca.');
    expect(reply.conversationId, isNull);
    expect(reply.title, isNull);
  });

  test('el chat nuevo se queda con el id y el titulo del backend', () async {
    final seen = <http.Request>[];
    final repository = _repository(
      (_) => <String, dynamic>{
        'answer': 'Listo.',
        'conversation_id': '3f2504e0-4f89-11d3-9a0c-0305e82c3301',
        'title': 'Como hago un biofiltro?',
      },
      seen: seen,
    );

    final reply = await repository.ask(
      'Como hago un biofiltro?',
      deviceId: 'a1b2c3d4e5f60718a1b2c3d4e5f60718',
    );

    expect(reply.conversationId, '3f2504e0-4f89-11d3-9a0c-0305e82c3301');
    expect(reply.title, 'Como hago un biofiltro?');
    // Sin conversation_id en el cuerpo, el backend abre un chat nuevo.
    expect(
      jsonDecode(seen.single.body) as Map<String, dynamic>,
      isNot(contains('conversation_id')),
    );
  });

  test('los chats recientes se mapean y el titulo vacio tiene respaldo',
      () async {
    final repository = _repository(
      (_) => <String, dynamic>{
        'conversations': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': '3f2504e0-4f89-11d3-9a0c-0305e82c3301',
            'title': 'Carbon activado',
            'updated_at': '2026-09-20T10:00:00Z',
          },
          <String, dynamic>{
            'id': '3f2504e0-4f89-11d3-9a0c-0305e82c3302',
            'title': '   ',
            'updated_at': 'no es una fecha',
          },
        ],
      },
    );

    final conversations = await repository.conversations('a' * 32);

    expect(conversations, hasLength(2));
    expect(conversations.first.title, 'Carbon activado');
    expect(conversations.last.title, 'Nuevo chat');
  });

  test('los mensajes de un chat conservan orden y autor', () async {
    final seen = <http.Request>[];
    final repository = _repository(
      (_) => <String, dynamic>{
        'messages': <Map<String, dynamic>>[
          <String, dynamic>{
            'role': 'user',
            'content': 'Hola',
            'created_at': '2026-09-20T10:00:00Z',
          },
          <String, dynamic>{
            'role': 'assistant',
            'content': 'Hola, en que te ayudo?',
            'created_at': '2026-09-20T10:00:05Z',
          },
        ],
      },
      seen: seen,
    );

    final messages = await repository.messages(
      '3f2504e0-4f89-11d3-9a0c-0305e82c3301',
      deviceId: 'a1b2c3d4e5f60718a1b2c3d4e5f60718',
    );

    expect(
      messages.map((ChatMessage m) => m.author),
      <Author>[Author.user, Author.assistant],
    );
    expect(
      seen.single.url.queryParameters['device_id'],
      'a1b2c3d4e5f60718a1b2c3d4e5f60718',
    );
  });

  test('sin red sale ApiUnavailable, no la excepcion cruda', () {
    // Es lo que separa "revisa tu internet" de volcarle un stack al caficultor.
    final repository = _repository(
      (_) => throw http.ClientException('Connection refused'),
    );

    expect(repository.conversations('a' * 32), throwsA(isA<ApiUnavailable>()));
  });

  test('con el servicio caido sale ApiError, distinto de "sin internet"',
      () async {
    // Es lo que separa "el servicio no esta funcionando" de "revisa tu
    // internet", que con la base caida mandaria al usuario a revisar algo
    // que esta bien.
    final caido = _repository(
      (_) => http.Response('{"error":"No disponible"}', 503),
    );
    await expectLater(
      caido.conversations('a' * 32),
      throwsA(isA<ApiError>().having((e) => e.servicioCaido, 'caido', true)),
    );

    // Una pagina de error de un proxy no es JSON: tambien es servicio caido.
    final pagina = _repository(
      (_) => http.Response('<html>Bad Gateway</html>', 200),
    );
    await expectLater(
      pagina.conversations('a' * 32),
      throwsA(isA<ApiError>().having((e) => e.servicioCaido, 'caido', true)),
    );

    final rechazada = _repository(
      (_) => http.Response('{"error":"Escribe tu pregunta."}', 400),
    );
    await expectLater(
      rechazada.conversations('a' * 32),
      throwsA(isA<ApiError>().having((e) => e.servicioCaido, 'caido', false)),
    );
  });

  test('relativeTime dice cuando fue el ultimo mensaje', () {
    final now = DateTime(2026, 9, 20, 12);
    String ago(Duration d) => relativeTime(now.subtract(d), now: now);

    expect(ago(const Duration(seconds: 30)), 'ahora');
    expect(ago(const Duration(minutes: 5)), 'hace 5 min');
    expect(ago(const Duration(hours: 3)), 'hace 3 h');
    expect(ago(const Duration(days: 1)), 'ayer');
    expect(ago(const Duration(days: 3)), 'hace 3 días');
    expect(ago(const Duration(days: 30)), '21/8/2026');
    // Un reloj adelantado no debe producir "hace -2 min".
    expect(
        relativeTime(now.add(const Duration(minutes: 2)), now: now), 'ahora');
  });

  test('textoParaVoz deja el Markdown en algo que se pueda leer', () {
    // Lo que el lector diria si no se limpiara: "numeral numeral Biofiltro
    // asterisco asterisco casero asterisco asterisco".
    const respuesta = '''
## Biofiltro **casero**

Necesitas *cascarilla* seca y un balde.

1. Lava la cascarilla.
2. Ponla en capas.

- Revisa el `pH` del agua.
- Mira la [guia de la FNC](https://federaciondecafeteros.org/guia).

---

> El agua debe salir clara.
''';

    final leido = textoParaVoz(respuesta);

    expect(leido, contains('Biofiltro casero'));
    expect(leido, contains('Necesitas cascarilla seca'));
    expect(leido, contains('Lava la cascarilla.'));
    expect(leido, contains('Revisa el pH del agua.'));
    expect(leido, contains('Mira la guia de la FNC.'));
    expect(leido, contains('El agua debe salir clara.'));
    // Ninguna marca de Markdown sobrevive.
    expect(leido, isNot(contains('#')));
    expect(leido, isNot(contains('*')));
    expect(leido, isNot(contains('`')));
    expect(leido, isNot(contains('https://')));
    expect(leido, isNot(contains('---')));
  });

  test('textoParaVoz no parte palabras con guion bajo', () {
    expect(textoParaVoz('Guarda el device_id del telefono.'),
        'Guarda el device_id del telefono.');
    expect(textoParaVoz('Es _muy_ importante.'), 'Es muy importante.');
  });

  test('textoParaVoz se salta los bloques de codigo', () {
    const conCodigo = 'Corre esto:\n\n```bash\nflutter run\n```\n\nY listo.';
    final leido = textoParaVoz(conCodigo);

    expect(leido, contains('Corre esto:'));
    expect(leido, contains('Y listo.'));
    expect(leido, isNot(contains('flutter run')));
  });

  group('el agua bajando por el filtro', () {
    Pieza lavada(Capa capa) => (capa: capa, lavada: true);
    List<Evento> eventos(List<Pieza> filtro) =>
        recorrido(filtro).pasos.map((Paso p) => p.evento).toList();

    test('en orden todo se ataja y el agua sale limpia', () {
      expect(eventos(filtroCorrecto), <Evento>[
        Evento.atajaHojas,
        Evento.atajaBarro,
        Evento.atrapaColor,
        Evento.atajaPolvo,
      ]);
      expect(recorrido(filtroCorrecto).sale.limpia, isTrue);
    });

    test('de los 24 ordenes posibles, solo uno deja el agua limpia', () {
      List<List<Capa>> ordenes(List<Capa> quedan) => quedan.isEmpty
          ? <List<Capa>>[<Capa>[]]
          : <List<Capa>>[
              for (final capa in quedan)
                for (final resto
                    in ordenes(quedan.where((Capa c) => c != capa).toList()))
                  <Capa>[capa, ...resto],
            ];
      final limpios = ordenes(Capa.values)
          .where(
              (List<Capa> o) => recorrido(o.map(lavada).toList()).sale.limpia)
          .toList();
      expect(limpios, <List<Capa>>[Capa.values]);
    });

    test('sin las piedras arriba, las hojas tapan la capa de arriba', () {
      final filtro =
          <Capa>[Capa.piedras, Capa.tela, Capa.carbon, Capa.arena].map(lavada);
      final r = recorrido(filtro.toList());
      expect(r.pasos.first, (posicion: 3, evento: Evento.seTapaConHojas));
      expect(r.sale.limpia, isFalse);
    });

    test('con el carbon encima de la arena, el barro lo tapa', () {
      final r = recorrido(
        <Capa>[Capa.tela, Capa.arena, Capa.carbon, Capa.piedras]
            .map(lavada)
            .toList(),
      );
      expect(r.pasos.map((Paso p) => p.evento), contains(Evento.carbonTapado));
      expect(r.sale.color, isTrue);
    });

    test('con la tela encima del carbon, el polvito se sale', () {
      final r = recorrido(
        <Capa>[Capa.carbon, Capa.tela, Capa.arena, Capa.piedras]
            .map(lavada)
            .toList(),
      );
      expect(r.pasos.last.evento, Evento.salePolvo);
      expect(r.sale.polvo, isTrue);
    });

    test('lo sin lavar ensucia el agua aunque el orden este bien', () {
      final arenaSucia = <Pieza>[...filtroCorrecto]..[2] =
          (capa: Capa.arena, lavada: false);
      final carbonSucio = <Pieza>[...filtroCorrecto]..[1] =
          (capa: Capa.carbon, lavada: false);
      expect(eventos(arenaSucia), contains(Evento.sueltaTierra));
      expect(recorrido(arenaSucia).sale.limpia, isFalse);
      expect(eventos(carbonSucio), contains(Evento.sueltaPolvo));
      expect(recorrido(carbonSucio).sale.polvo, isTrue);
    });
  });

  test('la olla hierve a punta de toques y se lleva los microbios', () {
    final sola = Olla()..avanzar(10);
    expect(sola.hirviendo, isFalse);
    expect(sola.microbios, Olla.microbiosAlEmpezar);

    final olla = Olla();
    var toques = 0;
    while (!olla.hirviendo && toques < 40) {
      olla
        ..calentar()
        ..avanzar(0.3);
      toques++;
    }
    expect(olla.hirviendo, isTrue);
    // Un nino a buen ritmo no deberia tener que tocar mas de una docena.
    expect(toques, lessThanOrEqualTo(12));

    for (var i = 0; i < 50; i++) {
      olla.avanzar(0.1);
    }
    expect(olla.lista, isTrue);
  });

  test('el progreso del filtro se guarda, se lee y se borra', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    expect(await ProgresoFiltro.leer(), isNull);
    await ProgresoFiltro.guardar(Etapa.hervir);
    expect(await ProgresoFiltro.leer(), Etapa.hervir);
    await ProgresoFiltro.borrar();
    expect(await ProgresoFiltro.leer(), isNull);

    // Una etapa que se renombro no rompe nada: empieza de cero.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'filtro_etapa': 'etapaQueYaNoExiste',
    });
    expect(await ProgresoFiltro.leer(), isNull);
  });

  test('el horno sin tapar se vuelve ceniza y tapado se vuelve carbon', () {
    const paso = 1 / 60;

    final solo = Horno(azar: Random(1));
    while (solo.estado == EstadoHorno.cocinando) {
      solo.avanzar(paso);
    }
    expect(solo.estado, EstadoHorno.ceniza);

    // Un toque por segundo: lo que se le puede pedir a un nino de 4 anos.
    final cuidado = Horno(azar: Random(1));
    var reloj = 0.0;
    while (cuidado.estado == EstadoHorno.cocinando) {
      cuidado.avanzar(paso);
      reloj += paso;
      if (reloj >= 1) {
        reloj = 0;
        cuidado.tapar();
      }
    }
    expect(cuidado.estado, EstadoHorno.carbon);
  });

  test('la rafaga se anuncia un segundo antes de pegar', () {
    final horno = Horno(azar: _Siempre(0));
    horno.avanzar(0.01);
    expect(horno.avisoRafaga, 0);
    expect(horno.rafagas, 1);
    final antes = horno.aire;

    horno.avanzar(0.5);
    expect(horno.avisoRafaga, closeTo(0.5, 1e-9));
    // Solo subio lo de siempre: la rafaga todavia no llega.
    expect(horno.aire, closeTo(antes + Horno.subida * 0.5, 1e-9));

    horno.avanzar(0.5);
    expect(horno.avisoRafaga, isNull);
    expect(
      horno.aire,
      closeTo(antes + Horno.subida + DiaHorno.calmo.rafaga, 1e-9),
    );
  });

  test('con lluvia la cascarilla tarda mas en volverse carbon', () {
    double tarda(DiaHorno dia) {
      // Azar que nunca trae rafagas y tapa sin parar: solo cuenta el tiempo.
      final horno = Horno(dia: dia, azar: _Siempre(1));
      var segundos = 0.0;
      while (horno.estado == EstadoHorno.cocinando) {
        horno
          ..avanzar(0.1)
          ..tapar();
        segundos += 0.1;
      }
      expect(horno.estado, EstadoHorno.carbon);
      return segundos;
    }

    expect(tarda(DiaHorno.lluvia), greaterThan(tarda(DiaHorno.calmo)));
  });

  test('ganar en el horno suma un saco y abre el dia siguiente', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    expect((await ProgresoHorno.leer()).desbloqueado, DiaHorno.calmo);

    expect(await ProgresoHorno.ganar(DiaHorno.calmo), DiaHorno.ventoso);
    // Ganar otra vez el mismo dia da otro saco, pero no abre nada nuevo.
    expect(await ProgresoHorno.ganar(DiaHorno.calmo), isNull);
    final progreso = await ProgresoHorno.leer();
    expect(progreso.sacos, 2);
    expect(progreso.desbloqueado, DiaHorno.ventoso);

    expect(await ProgresoHorno.ganar(DiaHorno.lluvia), isNull);
  });

  test('la mugre tocada se atrapa y la que nadie toca se escapa', () {
    const pantalla = Size(360, 500);
    final juego = Mugre(azar: Random(1))..avanzar(0.5);
    final mancha = juego.manchas.single;
    final donde = Offset(mancha.x * pantalla.width, mancha.y * pantalla.height);

    expect(juego.atrapar(donde + const Offset(100, 100), pantalla), isFalse);
    expect(juego.atrapar(donde + const Offset(10, 10), pantalla), isTrue);
    expect(juego.atrapadas, 1);
    expect(juego.manchas, isEmpty);

    for (var i = 0; i < 1000; i++) {
      juego.avanzar(0.01);
    }
    expect(juego.escapadas, greaterThan(0));
  });

  group('tocar en cualquier parte', () {
    Widget zona({
      required bool activa,
      required VoidCallback alTocar,
      required VoidCallback alBoton,
    }) =>
        MaterialApp(
          home: Scaffold(
            body: ZonaDeToque(
              activa: activa,
              estilo: EstiloToque.fuego,
              alTocar: alTocar,
              etiqueta: 'Avivar el fuego',
              child: Center(
                child: ElevatedButton(
                  onPressed: alBoton,
                  child: const Text('Boton'),
                ),
              ),
            ),
          ),
        );

    Future<void> telefono(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('prendida, cuenta cada toque y cada dedo',
        (WidgetTester tester) async {
      await telefono(tester);
      var toques = 0;
      var boton = 0;
      await tester.pumpWidget(
        zona(activa: true, alTocar: () => toques++, alBoton: () => boton++),
      );

      for (final punto in <Offset>[
        const Offset(10, 10),
        const Offset(350, 630),
        const Offset(180, 320),
      ]) {
        await tester.tapAt(punto);
        await tester.pump();
      }
      expect(toques, 3);

      // Dos dedos a la vez: los ninos machacan con varios.
      final uno = await tester.startGesture(const Offset(50, 50), pointer: 7);
      final dos = await tester.startGesture(const Offset(300, 500), pointer: 8);
      await uno.up();
      await dos.up();
      expect(toques, 5);

      // Encima del boton cuenta una vez, y el boton no se entera.
      await tester.tap(find.text('Boton'), warnIfMissed: false);
      expect(toques, 6);
      expect(boton, 0);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('apagada no se mete: el boton de adentro funciona',
        (WidgetTester tester) async {
      await telefono(tester);
      var toques = 0;
      var boton = 0;
      await tester.pumpWidget(
        zona(activa: false, alTocar: () => toques++, alBoton: () => boton++),
      );

      await tester.tap(find.text('Boton'));
      await tester.tapAt(const Offset(10, 10));
      expect(boton, 1);
      expect(toques, 0);
    });
  });

  group('guia de inicio sobre el chat', () {
    const tts = MethodChannel('flutter_tts');

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tts, (MethodCall _) async => 1);
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tts, null);
    });

    Future<void> abrir(WidgetTester tester, VoidCallback alVer) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(
        MaterialApp(
          home:
              ChatPage(deviceId: 'prueba', mostrarGuia: true, alVerGuia: alVer),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('recorre cada parte real del chat y avisa al terminar',
        (WidgetTester tester) async {
      var vista = 0;
      await abrir(tester, () => vista++);
      expect(find.text('¡Bienvenido a OrquIAdeas!'), findsOneWidget);

      // Con la guia encima, el chat no se toca: el boton de enviar no
      // recibe el toque.
      await tester.tap(find.byIcon(Icons.send_rounded), warnIfMissed: false);
      await tester.pump();
      expect(find.text('¡Bienvenido a OrquIAdeas!'), findsOneWidget);

      final titulos = <String>[];
      for (var i = 0;
          i < 12 && find.text('¡Empezar!').evaluate().isEmpty;
          i++) {
        await tester.tap(find.text('Siguiente'));
        await tester.pump();
        await tester.pump();
        titulos.add(
          (tester.widget<Text>(
            find
                .descendant(
                  of: find.byType(Recorrido),
                  matching: find.byType(Text),
                )
                .at(0),
          )).data!,
        );
      }
      expect(titulos, contains('Nuevo: pregunta hablando'));
      expect(titulos, contains('Nuevo: juegos para niños'));
      expect(titulos.last, 'Escucha las respuestas');

      await tester.tap(find.text('¡Empezar!'));
      await tester.pump();
      expect(vista, 1);
      expect(find.byType(Recorrido), findsNothing);
    });

    testWidgets('saltar tambien cuenta como vista',
        (WidgetTester tester) async {
      var vista = 0;
      await abrir(tester, () => vista++);
      await tester.tap(find.text('Saltar'));
      await tester.pump();
      expect(vista, 1);
      expect(find.byType(Recorrido), findsNothing);
    });
  });

  group('juegos en un telefono de 360 x 640', () {
    const tts = MethodChannel('flutter_tts');

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      // El reproductor de audio no se deja simular por canal como la voz: un
      // canal de eventos sin telefono tumba la prueba.
      Sonidos.activos = false;
      // En la prueba no hay motor de voz: se le contesta cualquier cosa.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tts, (MethodCall _) async => 1);
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(tts, null);
    });

    Future<void> abrirMenu(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: JuegosPage()));
    }

    // Gotita no se queda quieta nunca: con ella en pantalla, pumpAndSettle no
    // termina. Se avanza el reloj a mano.
    Future<void> esperar(WidgetTester tester, double segundos) async {
      for (var i = 0; i < (segundos * 10).round(); i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<bool> aparece(
      WidgetTester tester,
      String texto, {
      double segundos = 20,
    }) async {
      for (var i = 0; i < segundos * 10; i++) {
        if (find.text(texto).evaluate().isNotEmpty) {
          return true;
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      return false;
    }

    /// Sale del juego y deja correr las narraciones que quedaron esperando:
    /// un temporizador vivo al final tumba la prueba.
    Future<void> salir(WidgetTester tester) async {
      await tester.pageBack();
      await esperar(tester, 6);
    }

    /// Abre "Arma tu filtro" en [etapa], como si el nino la hubiera dejado
    /// ahi. Quieta: con "quitar animaciones", como lo tiene el telefono de
    /// quien lo necesita.
    Future<void> abrirFiltroEn(
      WidgetTester tester,
      Etapa etapa, {
      bool quieta = true,
    }) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'filtro_etapa': etapa.name,
      });
      if (quieta) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      }
      await abrirMenu(tester);
      await tester.tap(find.text('Arma tu filtro'));
      await esperar(tester, 1);
      await tester.tap(find.text('Seguir'));
      await esperar(tester, 3);
    }

    /// Lejos de cualquier boton: una esquina arriba, otra abajo, el medio.
    const cualquierParte = <Offset>[
      Offset(40, 150),
      Offset(320, 600),
      Offset(180, 380),
    ];

    Future<void> tocar(WidgetTester tester, List<String> textos) async {
      for (final texto in textos) {
        await tester.tap(find.text(texto));
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('los cuatro abren y arrancan sin desbordarse',
        (WidgetTester tester) async {
      await abrirMenu(tester);

      for (final juego in <String>[
        'Arma tu filtro',
        'Horno de biochar',
        'Atrapa la mugre',
        '¿A dónde va?',
      ]) {
        await tester.ensureVisible(find.text(juego));
        await tester.tap(find.text(juego));
        await esperar(tester, 1);
        for (final arrancar in <String>[
          'Prender el horno',
          'Empezar',
          '¡Vamos!',
        ]) {
          if (find.text(arrancar).evaluate().isNotEmpty) {
            await tester.tap(find.text(arrancar));
          }
        }
        await esperar(tester, 1);
        await salir(tester);
      }
    });

    for (final etapa in Etapa.values) {
      testWidgets('la etapa ${etapa.name} del filtro se mueve y cabe',
          (WidgetTester tester) async {
        // Con animaciones: aqui corre todo el codigo de Gotita.
        await abrirFiltroEn(tester, etapa, quieta: false);
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await salir(tester);
      });
    }

    testWidgets('armado en orden, el agua sale clara y pasa a la finca',
        (WidgetTester tester) async {
      await abrirFiltroEn(tester, Etapa.armar);
      await tocar(tester, <String>['Tela', 'Carbón', 'Arena', 'Piedras']);
      await tester.tap(find.text('Echar agua'));

      expect(
        await aparece(tester, '¡Agua clara! ¡Mírame, quedé limpiecita!'),
        isTrue,
      );
      expect(await aparece(tester, 'Materiales de la finca'), isTrue);
      expect(await ProgresoFiltro.leer(), Etapa.finca);
      await salir(tester);
    });

    testWidgets('para el lector de pantalla, cada material sigue siendo boton',
        (WidgetTester tester) async {
      final semantica = tester.ensureSemantics();
      await abrirFiltroEn(tester, Etapa.armar);
      await tocar(tester, <String>['Tela']);

      // La burbuja es la unica region viva: si la bandera sube a la etapa,
      // el lector repite la pantalla entera y en web los botones se funden
      // en un solo texto.
      final burbuja = tester.getSemantics(find.byType(Burbuja));
      expect(burbuja.flagsCollection.isLiveRegion, isTrue);
      expect(burbuja.label, startsWith('Ahora arma el filtro'));
      final piedras = tester.getSemantics(
        find.ancestor(
          of: find.text('Piedras'),
          matching: find.byType(BotonMaterial),
        ),
      );
      expect(piedras.flagsCollection.isButton, isTrue);
      expect(piedras.label, 'Piedras');
      semantica.dispose();
      await salir(tester);
    });

    testWidgets('armado al reves, Gotita dice donde fallo y por que',
        (WidgetTester tester) async {
      await abrirFiltroEn(tester, Etapa.armar);
      // El primero que se toca queda abajo: las piedras abajo, la tela arriba.
      await tocar(tester, <String>['Piedras', 'Arena', 'Carbón', 'Tela']);
      await tester.tap(find.text('Echar agua'));

      expect(
        await aparece(tester, '¡Oh, no! Las hojas taparon la tela.'),
        isTrue,
      );
      expect(
        await aparece(
          tester,
          '¡Oh, no! El barro le tapó los huequitos al carbón.',
        ),
        isTrue,
      );
      expect(
        await aparece(
          tester,
          'Por eso la arena va encima del carbón: le quita el barro antes.',
        ),
        isTrue,
      );
      expect(await aparece(tester, '¡Intentémoslo otra vez!'), isTrue);
      expect(await ProgresoFiltro.leer(), Etapa.armar);
      await salir(tester);
    });

    testWidgets('el juego del filtro completo, de la entrada al final',
        (WidgetTester tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await abrirMenu(tester);
      await tester.tap(find.text('Arma tu filtro'));
      await esperar(tester, 1);
      await tester.tap(find.text('¡Vamos!'));
      await esperar(tester, 3);

      // 1. La lupa.
      for (final capa in <String>['Piedras', 'Arena', 'Carbón', 'Tela']) {
        await tester.tap(find.text(capa));
        await esperar(tester, 4);
      }
      await esperar(tester, 3);
      await tester.tap(find.text('Siguiente'));
      await esperar(tester, 4);

      // 2. ¿Quien la atrapa?
      expect(find.text('Hojas'), findsOneWidget);
      for (final capa in <String>[
        'Piedras',
        'Piedras',
        'Arena',
        'Carbón',
        'Carbón',
        'Tela',
      ]) {
        await tester.tap(find.text(capa));
        await esperar(tester, 5);
      }

      // 3. Armar.
      expect(await aparece(tester, 'Arma el filtro'), isTrue);
      await esperar(tester, 2);
      await tocar(tester, <String>['Tela', 'Carbón', 'Arena', 'Piedras']);
      await tester.tap(find.text('Echar agua'));

      // 4. La finca: solo lo lavado.
      expect(await aparece(tester, 'Materiales de la finca', segundos: 40),
          isTrue);
      await esperar(tester, 2);
      await tocar(
        tester,
        <String>['Tela', 'Carbón lavado', 'Arena lavada', 'Piedras'],
      );
      await tester.tap(find.text('Echar agua'));

      // 5. Hervir.
      expect(await aparece(tester, 'Hervir', segundos: 40), isTrue);
      await esperar(tester, 2);
      await tester.tap(find.text('No, primero hay que hervirla'));
      expect(
        await aparece(
          tester,
          '¡Toca la pantalla muchas veces para avivar el fuego!',
        ),
        isTrue,
      );
      // Toques en cualquier parte de la pantalla hasta que hierve.
      for (var i = 0;
          i < 20 && find.text('¡Hirviendo!').evaluate().isEmpty;
          i++) {
        await tester.tapAt(cualquierParte[i % cualquierParte.length]);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('¡Hirviendo!'), findsOneWidget);

      // 6. Filtro sucio: tocar la capa del problema, y despues arreglarla
      // tocando en cualquier parte.
      expect(await aparece(tester, 'Filtro sucio', segundos: 40), isTrue);
      for (final (capa, toques) in <(String, int)>[
        ('Piedras', 5),
        ('Carbón', 3),
        ('Tela', 3),
      ]) {
        await esperar(tester, 6);
        await tester.tap(find.text(capa));
        await esperar(tester, 5);
        for (var i = 0; i < toques; i++) {
          await tester.tapAt(cualquierParte[i % cualquierParte.length]);
          await tester.pump(const Duration(milliseconds: 200));
        }
        await esperar(tester, 4);
      }

      expect(
        await aparece(tester, '¡Eres experto en filtros!', segundos: 20),
        isTrue,
      );
      expect(find.text(avisoAgua), findsOneWidget);
      expect(await ProgresoFiltro.leer(), isNull);

      await tester.tap(find.text('Otros juegos'));
      await esperar(tester, 6);
      expect(find.text('Arma tu filtro'), findsOneWidget);
    });

    testWidgets('el horno sin tapar termina en ceniza y muestra el resultado',
        (WidgetTester tester) async {
      // Es el camino del ticker a la hoja, el mismo de Atrapa la mugre.
      await abrirMenu(tester);
      await tester.tap(find.text('Horno de biochar'));
      await esperar(tester, 1);
      await tester.tap(find.text('Prender el horno'));

      expect(await aparece(tester, '¡Se volvió ceniza!'), isTrue);
      await esperar(tester, 1);
      await tester.tap(find.text('Jugar otra vez'));
      await esperar(tester, 1);
      expect(find.text('Prender el horno'), findsOneWidget);
      await salir(tester);
    });

    testWidgets('el horno se gana tocando en cualquier parte',
        (WidgetTester tester) async {
      await abrirMenu(tester);
      await tester.tap(find.text('Horno de biochar'));
      await esperar(tester, 1);
      expect(find.text('Sacos de carbón: 0'), findsOneWidget);
      await tester.tap(find.text('Prender el horno'));

      // Un toque cada 0.4 s, y ninguno sobre el boton.
      for (var i = 0;
          i < 70 && find.text('¡Carbón listo!').evaluate().isEmpty;
          i++) {
        await tester.tapAt(cualquierParte[i % cualquierParte.length]);
        for (var k = 0; k < 4; k++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }
      expect(find.text('¡Carbón listo!'), findsOneWidget);
      expect(find.textContaining('Desbloqueaste el día con viento'),
          findsOneWidget);
      await esperar(tester, 1);
      // El nino sigue tocando: un toque fuera de la hoja no la cierra.
      await tester.tapAt(const Offset(180, 40));
      await esperar(tester, 1);
      expect(find.text('¡Carbón listo!'), findsOneWidget);
      await tester.tap(find.text('Otros juegos'));
      await esperar(tester, 6);
      // De vuelta en el menu, la tarjeta ya cuenta el saco.
      expect(find.textContaining('Tienes 1 saco.'), findsOneWidget);
    });
  });
}

/// Un azar que siempre da lo mismo: 0 trae rafaga en cada paso, 1 nunca.
class _Siempre implements Random {
  _Siempre(this.valor);

  final double valor;

  @override
  double nextDouble() => valor;

  @override
  int nextInt(int max) => 0;

  @override
  bool nextBool() => false;
}

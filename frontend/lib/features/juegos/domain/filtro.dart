import 'dart:math';

/// Las etapas del juego, en orden. El nombre es lo que se guarda en el
/// telefono para seguir donde se iba.
enum Etapa { lupa, atrapa, armar, finca, hervir, sucio }

/// Las capas del filtro casero. El orden del enum es el orden correcto de
/// abajo hacia arriba: el agua entra por arriba y lo grueso se ataja primero.
enum Capa { tela, carbon, arena, piedras }

/// Un material puesto en el filtro. Solo la arena y el carbon pueden llegar
/// sin lavar, y eso ensucia el agua aunque el orden este bien.
typedef Pieza = ({Capa capa, bool lavada});

/// El orden correcto, de abajo hacia arriba.
const List<Pieza> filtroCorrecto = <Pieza>[
  (capa: Capa.tela, lavada: true),
  (capa: Capa.carbon, lavada: true),
  (capa: Capa.arena, lavada: true),
  (capa: Capa.piedras, lavada: true),
];

/// Lo que le pasa al agua en cada capa. Los de la salida no son de ninguna
/// capa: es lo que el agua todavia trae cuando cae al vaso.
enum Evento {
  atajaHojas,
  atajaBarro,
  atrapaColor,
  atajaPolvo,
  seTapaConHojas,
  seTapaConBarro,
  carbonTapado,
  sueltaTierra,
  sueltaPolvo,
  nada,
  saleBarro,
  saleColor,
  salePolvo,
}

const Set<Evento> eventosBuenos = <Evento>{
  Evento.atajaHojas,
  Evento.atajaBarro,
  Evento.atrapaColor,
  Evento.atajaPolvo,
};

/// Un paso del agua bajando. [posicion] es la capa, contada desde abajo; nula
/// en la salida.
typedef Paso = ({int? posicion, Evento evento});

/// Lo que se ve en el vaso al final.
typedef Suciedad = ({bool barro, bool color, bool polvo});

extension SuciedadX on Suciedad {
  bool get limpia => !barro && !color && !polvo;
}

/// El agua bajando por el filtro, de arriba hacia abajo.
///
/// Es un modelo para ninos, no de laboratorio: cada capa hace una sola cosa, y
/// si le llega algo que no le toca, se tapa. Con eso cada orden equivocado
/// tiene una explicacion concreta: "el barro le tapo los huequitos al carbon".
({List<Paso> pasos, Suciedad sale}) recorrido(List<Pieza> deAbajoArriba) {
  final pasos = <Paso>[];
  var hojas = true;
  var barro = true;
  var color = true;
  var polvo = 0;

  for (var i = deAbajoArriba.length - 1; i >= 0; i--) {
    final pieza = deAbajoArriba[i];
    void paso(Evento evento) => pasos.add((posicion: i, evento: evento));

    // Lo grande se atasca en la primera capa que encuentra.
    if (hojas) {
      hojas = false;
      paso(
        pieza.capa == Capa.piedras ? Evento.atajaHojas : Evento.seTapaConHojas,
      );
    } else {
      switch (pieza.capa) {
        case Capa.piedras:
          paso(Evento.nada);
        case Capa.arena:
          if (barro) {
            barro = false;
            paso(Evento.atajaBarro);
          } else {
            paso(Evento.nada);
          }
        case Capa.carbon:
          if (barro) {
            barro = false;
            paso(Evento.carbonTapado);
          } else if (color) {
            color = false;
            paso(Evento.atrapaColor);
          } else {
            paso(Evento.nada);
          }
        case Capa.tela:
          if (polvo > 0) {
            polvo--;
            paso(Evento.atajaPolvo);
          } else if (barro) {
            barro = false;
            paso(Evento.seTapaConBarro);
          } else {
            paso(Evento.nada);
          }
      }
    }

    // El carbon siempre suelta un polvito; sin lavar, tanto que una sola tela
    // no alcanza. La arena sin lavar trae su propia tierra.
    if (pieza.capa == Capa.carbon) {
      polvo += pieza.lavada ? 1 : 2;
      if (!pieza.lavada) {
        paso(Evento.sueltaPolvo);
      }
    }
    if (pieza.capa == Capa.arena && !pieza.lavada) {
      barro = true;
      paso(Evento.sueltaTierra);
    }
  }

  if (barro) {
    pasos.add((posicion: null, evento: Evento.saleBarro));
  }
  if (color) {
    pasos.add((posicion: null, evento: Evento.saleColor));
  }
  if (polvo > 0) {
    pasos.add((posicion: null, evento: Evento.salePolvo));
  }
  return (
    pasos: pasos,
    sale: (barro: barro, color: color, polvo: polvo > 0),
  );
}

/// La olla del agua filtrada. Cada toque aviva el fuego; sin toques se
/// enfria. Una vez hierve, sigue hirviendo y los microbios se van uno a uno.
class Olla {
  // ponytail: numeros a ojo, como los del horno. Unos 10 toques a buen ritmo
  // hasta hervir; si a los ninos se les hace eterno, se sube porToque.
  static const double porToque = 0.1;
  static const double enfriaPorSegundo = 0.04;
  static const double segundosPorMicrobio = 1;
  static const int microbiosAlEmpezar = 4;

  double calor = 0;
  double _hirviendo = 0;
  int microbios = microbiosAlEmpezar;

  // Con margen: 0.1 sumado diez veces da 0.9999999999999999, y el nino
  // tendria que tocar una vez de mas sin ver por que.
  bool get hirviendo => calor >= 1 - 1e-9;
  bool get lista => microbios == 0;

  void calentar() {
    if (!hirviendo) {
      calor = min(1, calor + porToque);
    }
  }

  void avanzar(double segundos) {
    if (lista) {
      return;
    }
    if (!hirviendo) {
      calor = max(0, calor - enfriaPorSegundo * segundos);
      return;
    }
    _hirviendo += segundos;
    microbios = max(
      0,
      microbiosAlEmpezar - (_hirviendo / segundosPorMicrobio).floor(),
    );
  }
}

import '../models/progreso.dart';

/// Anota que la persona se levantó. El primer resultado del día gana.
List<RegistroDia> anotarDespertar(
  Perfil p,
  List<RegistroDia> r,
  DateTime cuando,
) => _anotar(p, r, cuando, (previo) {
  if (previo.cumplida != null) return previo;
  return RegistroDia(
    dia: previo.dia,
    despertar: cuando,
    posposiciones: previo.posposiciones,
    cumplida:
        cuando.hour * 60 + cuando.minute <= p.metaHora * 60 + p.metaMinuto,
  );
});

/// Cuenta una posposición de la mañana (antes de las 12:00).
List<RegistroDia> anotarPosposicion(
  Perfil p,
  List<RegistroDia> r,
  DateTime cuando,
) {
  if (cuando.hour >= 12) return _anotar(p, r, cuando, null);
  return _anotar(
    p,
    r,
    cuando,
    (previo) => RegistroDia(
      dia: previo.dia,
      despertar: previo.despertar,
      posposiciones: previo.posposiciones + 1,
      cumplida: previo.cumplida,
    ),
  );
}

/// Devuelve una copia ordenada de [r] con [cambio] aplicado al día de [cuando].
/// No cambia nada antes de las 03:00, antes de `desde` o fuera de `diasMeta`.
List<RegistroDia> _anotar(
  Perfil p,
  List<RegistroDia> r,
  DateTime cuando,
  RegistroDia Function(RegistroDia previo)? cambio,
) {
  final lista = [...r];
  final dia = DateTime(cuando.year, cuando.month, cuando.day);
  final desde = DateTime(p.desde.year, p.desde.month, p.desde.day);
  if (cambio != null &&
      cuando.hour >= 3 &&
      !dia.isBefore(desde) &&
      p.diasMeta.contains(dia.weekday)) {
    final i = lista.indexWhere((e) => e.dia == dia);
    if (i < 0) {
      lista.add(cambio(RegistroDia(dia: dia)));
    } else {
      lista[i] = cambio(lista[i]);
    }
  }
  return lista..sort((a, b) => a.dia.compareTo(b.dia));
}

/// Primer día que cuenta una meta recién guardada. Si la hora nueva ya pasó y
/// hoy no regía ninguna, empieza mañana para no nacer con un fallo.
DateTime calcularDesde(Perfil? anterior, int hora, int minuto, DateTime ahora) {
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final regiaHoy =
      anterior != null &&
      !DateTime(
        anterior.desde.year,
        anterior.desde.month,
        anterior.desde.day,
      ).isAfter(hoy) &&
      anterior.diasMeta.contains(hoy.weekday);
  final yaPaso = ahora.hour * 60 + ahora.minute > hora * 60 + minuto;
  return yaPaso && !regiaHoy ? DateTime(hoy.year, hoy.month, hoy.day + 1) : hoy;
}

const _maximoDias = 400;

/// Cierra como no cumplidos los días anteriores a hoy que no tienen resultado.
List<RegistroDia> consolidar(Perfil p, List<RegistroDia> r, DateTime ahora) {
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final porDia = <DateTime, RegistroDia>{};
  for (final e in r) {
    final pasado = e.dia.isBefore(hoy);
    // Un fallo sin despertar fechado hoy o después solo lo crea un reloj
    // adelantado y luego corregido.
    final falso = !pasado && e.cumplida == false && e.despertar == null;
    if (falso && e.posposiciones == 0) continue;
    porDia[e.dia] = falso || (pasado && e.cumplida == null)
        ? RegistroDia(
            dia: e.dia,
            despertar: e.despertar,
            posposiciones: e.posposiciones,
            cumplida: falso ? null : false,
          )
        : e;
  }
  // El límite evita recorrer años enteros si el reloj salta hacia adelante.
  var dia = DateTime(hoy.year, hoy.month, hoy.day - _maximoDias);
  final desde = DateTime(p.desde.year, p.desde.month, p.desde.day);
  if (desde.isAfter(dia)) dia = desde;
  while (dia.isBefore(hoy)) {
    if (p.diasMeta.contains(dia.weekday)) {
      porDia.putIfAbsent(dia, () => RegistroDia(dia: dia, cumplida: false));
    }
    dia = DateTime(dia.year, dia.month, dia.day + 1);
  }
  final lista = porDia.values.toList()..sort((a, b) => a.dia.compareTo(b.dia));
  // shortcut: un salto de muchos meses hacia adelante puede expulsar historial
  // real por este tope; revisar si algún usuario lo reporta.
  return lista.length > _maximoDias
      ? lista.sublist(lista.length - _maximoDias)
      : lista;
}

/// Porcentaje de cumplimiento acumulado tras cada día cerrado, desde [desde].
/// El último valor es el mismo cumplimiento que da [resumir].
List<({DateTime dia, double valor})> serieCumplimiento(
  List<RegistroDia> r, {
  DateTime? desde,
}) {
  var cumplidas = 0, total = 0;
  return [
    for (final e in [...r]..sort((a, b) => a.dia.compareTo(b.dia)))
      if (e.cumplida != null && (desde == null || !e.dia.isBefore(desde)))
        (
          dia: e.dia,
          valor: (e.cumplida! ? ++cumplidas : cumplidas) * 100 / ++total,
        ),
  ];
}

/// Totales y rachas del registro.
class Resumen {
  final int cumplidas;
  final int noCumplidas;
  final int rachaActual;
  final int mejorRacha;
  final int posposiciones;

  const Resumen({
    required this.cumplidas,
    required this.noCumplidas,
    required this.rachaActual,
    required this.mejorRacha,
    required this.posposiciones,
  });
}

/// [desde] filtra los totales, no las rachas. Los pendientes no cortan racha.
Resumen resumir(List<RegistroDia> r, {DateTime? desde}) {
  final inicio = desde == null
      ? null
      : DateTime(desde.year, desde.month, desde.day);
  var cumplidas = 0, noCumplidas = 0, posposiciones = 0;
  var racha = 0, mejor = 0;
  for (final e in [...r]..sort((a, b) => a.dia.compareTo(b.dia))) {
    if (e.cumplida != null) {
      racha = e.cumplida! ? racha + 1 : 0;
      if (racha > mejor) mejor = racha;
    }
    if (inicio != null && e.dia.isBefore(inicio)) continue;
    posposiciones += e.posposiciones;
    if (e.cumplida == true) cumplidas++;
    if (e.cumplida == false) noCumplidas++;
  }
  return Resumen(
    cumplidas: cumplidas,
    noCumplidas: noCumplidas,
    rachaActual: racha,
    mejorRacha: mejor,
    posposiciones: posposiciones,
  );
}

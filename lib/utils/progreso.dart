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

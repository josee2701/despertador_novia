import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/progreso.dart';
import '../utils/constantes.dart';
import '../utils/progreso.dart';

/// Persistencia del perfil y los registros de la meta.
///
/// Si lo guardado no se puede leer, las operaciones lanzan sin escribir, para
/// no pisar el historial.
class ProgresoService {
  ProgresoService({DateTime Function()? reloj})
    : _reloj = reloj ?? DateTime.now;

  final DateTime Function() _reloj;

  /// Sube con cada guardado del perfil o de un día, para que las pantallas
  /// recarguen. [cargar] no lo toca: quien escucha llama a cargar.
  static final ValueNotifier<int> cambios = ValueNotifier(0);

  /// Cola compartida por todas las instancias: cada operación es leer y
  /// reescribir, y dos a la vez se pisarían. `null` cuando está libre.
  static Future<void>? _cola;

  Future<T> _encolar<T>(Future<T> Function() accion) {
    final resultado = (_cola ?? Future<void>.value()).then((_) => accion());
    // Un fallo llega al llamante, pero no envenena la cola. Al vaciarse se
    // suelta: un future terminado arrastra la zona en la que se creó.
    late final Future<void> fin;
    fin = resultado.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_cola, fin)) _cola = null;
    });
    _cola = fin;
    return resultado;
  }

  /// Carga el perfil y los registros, cerrando los días pasados.
  Future<({Perfil? perfil, List<RegistroDia> registros})> cargar() {
    final ahora = _reloj();
    return _encolar(() async {
      final datos = await _leer();
      final perfil = datos.perfil;
      if (perfil == null) return datos;
      final registros = consolidar(perfil, datos.registros, ahora);
      await _guardarRegistros(registros);
      return (perfil: perfil, registros: registros);
    });
  }

  /// Guarda [perfil] tal cual, cerrando antes los días con la meta anterior.
  Future<void> guardarPerfil(Perfil perfil) {
    final ahora = _reloj();
    return _encolar(() async {
      final datos = await _leer();
      final anterior = datos.perfil;
      if (anterior != null) {
        await _guardarRegistros(consolidar(anterior, datos.registros, ahora));
      }
      final prefs = await SharedPreferences.getInstance();
      await _escribir(prefs, clavePerfil, jsonEncode(perfil.toJson()));
      cambios.value++;
    });
  }

  Future<void> despertar() => _anotar(anotarDespertar);

  Future<void> posposicion() => _anotar(anotarPosposicion);

  Future<void> _anotar(
    List<RegistroDia> Function(Perfil, List<RegistroDia>, DateTime) anotar,
  ) {
    // La hora es la de la llamada, no la del turno en la cola.
    final ahora = _reloj();
    return _encolar(() async {
      final datos = await _leer();
      final perfil = datos.perfil;
      if (perfil == null) return;
      final registros = consolidar(perfil, datos.registros, ahora);
      await _guardarRegistros(anotar(perfil, registros, ahora));
      cambios.value++;
    });
  }

  Future<({Perfil? perfil, List<RegistroDia> registros})> _leer() async {
    final prefs = await SharedPreferences.getInstance();
    final perfil = prefs.getString(clavePerfil);
    final registros = prefs.getString(claveRegistros);
    return (
      perfil: perfil == null
          ? null
          : Perfil.fromJson(jsonDecode(perfil) as Map<String, dynamic>),
      registros: registros == null
          ? <RegistroDia>[]
          : (jsonDecode(registros) as List<dynamic>)
                .map((e) => RegistroDia.fromJson(e as Map<String, dynamic>))
                .toList(),
    );
  }

  Future<void> _guardarRegistros(List<RegistroDia> registros) async {
    final prefs = await SharedPreferences.getInstance();
    await _escribir(
      prefs,
      claveRegistros,
      jsonEncode(registros.map((r) => r.toJson()).toList()),
    );
  }

  Future<void> _escribir(SharedPreferences prefs, String clave, String v) async {
    if (!await prefs.setString(clave, v)) {
      throw StateError('El teléfono no guardó los datos');
    }
  }
}

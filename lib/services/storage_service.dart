import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/alarma.dart';
import '../utils/constantes.dart';
import 'log_service.dart';

/// Servicio de persistencia para alarmas usando SharedPreferences.
///
/// Encapsula toda la lógica de lectura y escritura del almacenamiento local,
/// de modo que el resto de la app no necesita conocer los detalles de
/// serialización o las claves utilizadas.
class StorageService {
  /// Guarda la lista completa de alarmas y el siguiente ID disponible.
  ///
  /// Cada alarma se serializa como JSON individual y se almacena como
  /// una lista de strings.
  Future<void> guardarAlarmas(List<Alarma> alarmas, int nextId) async {
    final prefs = await SharedPreferences.getInstance();
    final lista = alarmas.map((a) => jsonEncode(a.toJson())).toList();
    final listaGuardada = await prefs.setStringList(claveAlarmas, lista);
    final idGuardado = await prefs.setInt(claveNextId, nextId);
    if (!listaGuardada || !idGuardado) {
      unawaited(LogService.instancia.registrar(
          '⚠ ERROR: el teléfono no guardó las alarmas'));
    }
  }

  /// Carga todas las alarmas almacenadas y el siguiente ID disponible.
  ///
  /// Retorna un mapa con las alarmas decodificadas y el valor de nextId.
  /// Si no hay datos almacenados, devuelve listas vacías.
  Future<({List<Alarma> alarmas, int nextId})> cargarAlarmas() async {
    final prefs = await SharedPreferences.getInstance();
    final lista = prefs.getStringList(claveAlarmas) ?? [];
    final alarmas = <Alarma>[];

    for (final entrada in lista) {
      try {
        final datos = jsonDecode(entrada) as Map<String, dynamic>;
        alarmas.add(Alarma.fromJson(datos));
      } catch (e) {
        // Solo el tipo: el mensaje cita el contenido guardado.
        unawaited(LogService.instancia.registrar(
            '⚠ ERROR: alarma guardada corrupta ignorada (${e.runtimeType})'));
      }
    }

    final nextId = prefs.getInt(claveNextId) ??
        (alarmas.isEmpty ? 1 : alarmas.map((a) => a.id).reduce((a, b) => a > b ? a : b) + 1);

    return (alarmas: alarmas, nextId: nextId);
  }

  /// Guarda el uptime del dispositivo de la sesión actual (ms desde el arranque).
  Future<void> guardarUptime(int uptimeMs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(claveUltimoUptime, uptimeMs);
  }

  /// Devuelve el uptime guardado en la sesión anterior, o null si no existe.
  Future<int?> cargarUptime() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(claveUltimoUptime);
  }

  /// Momento del último cierre de la app ya registrado, o null.
  Future<int?> cargarUltimoCierre() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(claveUltimoCierre);
  }

  Future<void> guardarUltimoCierre(int momentoMs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(claveUltimoCierre, momentoMs);
  }

  /// Marca el aviso de Inicio automático como atendido.
  Future<void> guardarAutostartAtendido() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(claveAutostartAtendido, true);
  }

  /// Devuelve true si el aviso de Inicio automático ya fue atendido.
  Future<bool> cargarAutostartAtendido() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(claveAutostartAtendido) ?? false;
  }
}

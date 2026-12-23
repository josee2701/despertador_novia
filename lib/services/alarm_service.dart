import 'dart:async';

import 'package:alarm/alarm.dart';
import 'package:alarm/utils/alarm_set.dart';
import 'package:flutter/foundation.dart';

import '../models/alarma.dart';
import '../utils/constantes.dart';
import '../utils/date_utils.dart';
import 'log_service.dart';

/// Servicio que interactúa con el package `alarm` para programar y detener
/// alarmas nativas en el dispositivo.
///
/// Este servicio traduce un modelo [Alarma] a [AlarmSettings] y delega
/// la programación real al package nativo.
class AlarmService {
  AlarmService({void Function(String evento)? registro})
      : _registro = registro ??
            ((evento) => unawaited(LogService.instancia.registrar(evento)));

  /// Sumidero del log de diagnóstico. Inyectable para poder verificar en las
  /// pruebas que los errores de programación quedan registrados.
  final void Function(String evento) _registro;

  /// Inicializa el package alarm. Debe llamarse antes de cualquier otra operación.
  Future<void> init() async {
    // Antes de init(): es quien entrega lo que el sistema decidió sin la app.
    _eventos ??= Alarm.events.listen((e) => _registro(textoEvento(e)));
    await Alarm.init();
    await Alarm.setWarningNotificationOnKill(
      'Tus alarmas pueden no sonar',
      'Cerraste la app. Ábrela de nuevo para que tus alarmas se reprogramen.',
    );
  }

  StreamSubscription<AlarmEvent>? _eventos;

  /// Línea del registro para un cambio que el sistema hizo por su cuenta.
  @visibleForTesting
  static String textoEvento(AlarmEvent evento) {
    String fecha(DateTime f) => '${f.day}/${f.month} ${formatearHoraAMPM(f)}';
    final motivo = switch (evento.cause) {
      AlarmEventCause.snooze => 'pospuesta desde la notificación',
      AlarmEventCause.platformRefusal => 'Android no la dejó sonar',
      AlarmEventCause.staleAtBoot => 'el teléfono estaba apagado a esa hora',
    };
    return switch (evento) {
      AlarmDropped() => '⚠ Alarma #${evento.id} NO SONÓ '
          '(${fecha(evento.scheduledFor)}): $motivo',
      AlarmMoved() => '⚠ Alarma #${evento.id} movida por el sistema a '
          '${fecha(evento.nextRingAt)}: $motivo',
    };
  }

  /// Crea la configuración nativa a partir de un modelo [Alarma].
  ///
  /// Sin `stopButton` a propósito: ese botón llamaba a [Alarm.stop] en nativo
  /// sin pasar por el presenter, saltándose el deslizamiento, la confirmación
  /// y la reprogramación de las recurrentes.
  AlarmSettings crearConfiguracion(Alarma alarma) {
    final horaTexto = formatearHoraAMPM(
      DateTime(2000, 1, 1, alarma.horaDelDia, alarma.minutoDelDia),
    );
    return AlarmSettings(
      id: alarma.id,
      dateTime: alarma.hora,
      assetAudioPath: archivoSonido,
      volumeSettings: const VolumeSettings.fixed(
        volume: 1.0,
        volumeEnforced: true,
        // El panel de volumen taparía hacia dónde hay que deslizar.
        showSystemUI: false,
      ),
      notificationSettings: NotificationSettings(
        title: 'Mi Despertador',
        body: alarma.pospuesta
            ? '${alarma.etiqueta} — Pospuesta (${formatearHoraAMPM(alarma.hora)})'
            : '${alarma.etiqueta} — $horaTexto',
        // Deslizar la notificación apagaba la alarma saltándose el deslizamiento
        // y la confirmación. Con false reaparece mientras siga sonando.
        androidStopAlarmOnDismiss: false,
      ),
      loopAudio: true,
      vibrate: true,
      androidFullScreenIntent: true,
      // Mostrar advertencia si el OS mata la app, mejora fiabilidad en Android agresivos.
      warningNotificationOnKill: true,
      // CRÍTICO: por defecto el package detiene la alarma cuando el usuario quita
      // la app de "Recientes" (onTaskRemoved → stopSelf), apagando el sonido a
      // los 1-2s. Con false el foreground service sigue sonando aunque se quite
      // la app de Recientes.
      androidStopAlarmOnTermination: false,
    );
  }

  /// Programa una alarma nativa en el sistema.
  ///
  /// Si la alarma ya existía, la reemplaza con la nueva configuración.
  Future<void> programar(Alarma alarma) async {
    try {
      if (!await Alarm.set(alarmSettings: crearConfiguracion(alarma))) {
        _registro('⚠ ERROR: el sistema no aceptó la alarma #${alarma.id}');
      }
    } catch (e) {
      _registro('⚠ ERROR al programar alarma #${alarma.id} '
          '"${alarma.etiqueta}": $e');
      rethrow;
    }
  }

  /// Detiene una alarma nativa por su ID.
  Future<void> detener(int id) async {
    await Alarm.stop(id);
  }

  /// Devuelve true si la alarma con ese ID está sonando en este momento.
  Future<bool> alarmIsRinging(int id) => Alarm.isRinging(id);

  /// Devuelve todas las alarmas actualmente programadas en el paquete nativo.
  Future<List<AlarmSettings>> getAlarmasNativas() => Alarm.getAlarms();

  /// Escucha el stream de alarmas que están sonando actualmente.
  Stream<AlarmSet> get ringingStream => Alarm.ringing;
}

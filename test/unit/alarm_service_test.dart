import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:alarm/alarm.dart';
import 'package:despertador_novia/models/alarma.dart';
import 'package:despertador_novia/services/alarm_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('crearConfiguracion: sin stopButton y con ajustes de fiabilidad', () {
    final alarma = Alarma(
      id: 1,
      hora: DateTime(2030, 1, 1, 7, 0),
      etiqueta: 'Test',
    );
    final c = AlarmService(registro: (_) {}).crearConfiguracion(alarma);
    expect(c.notificationSettings.stopButton, isNull);
    expect(c.androidStopAlarmOnTermination, isFalse);
    expect(c.loopAudio, isTrue);
    expect(c.androidFullScreenIntent, isTrue);
    expect(c.volumeSettings.showSystemUI, isFalse);
  });

  test('deslizar la notificación no apaga la alarma', () {
    final c = AlarmService(registro: (_) {}).crearConfiguracion(
      Alarma(id: 1, etiqueta: 'A', hora: DateTime(2030), horaDelDia: 0, minutoDelDia: 0),
    );
    expect(c.notificationSettings.androidStopAlarmOnDismiss, isFalse);
  });

  test('una alarma descartada por el sistema queda explicada', () {
    expect(
      AlarmService.textoEvento(AlarmDropped(
        id: 3,
        cause: AlarmEventCause.staleAtBoot,
        recordedAt: DateTime(2026, 12, 23, 8),
        scheduledFor: DateTime(2026, 12, 23, 6, 30),
      )),
      '⚠ Alarma #3 NO SONÓ (23/12 6:30 AM): '
      'el teléfono estaba apagado a esa hora',
    );
  });

  test('el sonido va dentro de la app, es un WAV y dura más de 10 s', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final c = AlarmService(registro: (_) {}).crearConfiguracion(
      Alarma(id: 1, etiqueta: 'A', hora: DateTime(2030)),
    );
    final wav = await rootBundle.load(c.assetAudioPath!);
    expect(String.fromCharCodes(wav.buffer.asUint8List(0, 4)), 'RIFF');
    final bytesPorSegundo = wav.getUint32(28, Endian.little);
    expect(wav.lengthInBytes / bytesPorSegundo, greaterThan(10));
  });
}

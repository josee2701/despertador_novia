import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:despertador_novia/services/log_service.dart';

/// Tests del LogService usando un archivo temporal real (dart:io), sin depender
/// de path_provider. Se prueba la escritura y, sobre todo, que el recorte NO se
/// haga en cada escritura (eficiencia) sino por lotes al superar el umbral.
void main() {
  late Directory dir;
  late File archivo;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('logtest');
    archivo = File('${dir.path}/diag.log');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('registrar guarda el evento en el archivo', () async {
    final log = LogService.paraPruebas(archivo);

    await log.registrar('Alarma #1 DISPARÓ');

    final contenido = await log.leerLog();
    expect(contenido.contains('Alarma #1 DISPARÓ'), isTrue);
  });

  test('recorta por lotes (no en cada escritura) conservando las recientes',
      () async {
    // maxLineas 5, margen 2 → recorta al superar 7 líneas.
    final log = LogService.paraPruebas(archivo, maxLineas: 5, margenRecorte: 2);

    for (var i = 0; i < 8; i++) {
      await log.registrar('evento $i');
    }

    // Con recorte por lotes debe recortar como mucho una vez, no 8 veces.
    expect(log.recortesRealizados, lessThanOrEqualTo(1));

    final contenido = await log.leerLog();
    expect(contenido.contains('evento 7'), isTrue,
        reason: 'debe conservar los eventos más recientes');
    expect(contenido.contains('evento 0'), isFalse,
        reason: 'debe descartar los eventos más antiguos');
  });

  test('limpiar reinicia el conteo: una escritura posterior no recorta',
      () async {
    // maxLineas 5, margen 2 → recorta al superar 7 líneas.
    final log = LogService.paraPruebas(archivo, maxLineas: 5, margenRecorte: 2);

    for (var i = 0; i < 6; i++) {
      await log.registrar('antes $i');
    }
    await log.limpiar();

    // Si el conteo no se reiniciara, 6 + 2 = 8 superaría el umbral.
    await log.registrar('despues 0');
    await log.registrar('despues 1');

    expect(log.recortesRealizados, 0);
    final contenido = await log.leerLog();
    expect(contenido.contains('antes 0'), isFalse);
    expect(contenido.contains('despues 1'), isTrue);
  });

  test('no recorta mientras no se supera el umbral', () async {
    final log = LogService.paraPruebas(archivo, maxLineas: 5, margenRecorte: 2);

    for (var i = 0; i < 5; i++) {
      await log.registrar('evento $i');
    }

    expect(log.recortesRealizados, 0);
    final contenido = await log.leerLog();
    expect(contenido.contains('evento 0'), isTrue);
  });

  test('un archivo con UTF-8 inválido y sin salto final sigue sirviendo',
      () async {
    // Línea cortada a mitad de un carácter multibyte.
    archivo.writeAsBytesSync([...'previo\ncortada '.codeUnits, 0xF0, 0x9F]);
    final log = LogService.paraPruebas(archivo);

    await log.registrar('nuevo');

    final lineas = (await log.leerLog()).trim().split('\n');
    expect(lineas, hasLength(3));
    expect(lineas.first, 'previo');
    expect(lineas.last, endsWith('] nuevo'));
  });

  test('recorta aunque haya bytes inválidos', () async {
    archivo.writeAsBytesSync([0xFF, 0x0A]);
    final log = LogService.paraPruebas(archivo);

    for (var i = 0; i < 10; i++) {
      await log.registrar('evento $i');
    }

    expect(log.recortesRealizados, greaterThan(0));
    expect(await log.leerLog(), contains('evento 9'));
  });

  test('si el recorte no puede escribir el temporal, el registro queda entero',
      () async {
    Directory('${archivo.path}.tmp').createSync();
    final log = LogService.paraPruebas(archivo);

    for (var i = 0; i < 10; i++) {
      await log.registrar('evento $i');
    }

    final contenido = await log.leerLog();
    expect(contenido, contains('evento 0'));
    expect(contenido, contains('evento 9'));
  });

  test('los errores idénticos seguidos se agrupan', () async {
    final log = LogService.paraPruebas(archivo, maxLineas: 100);

    for (var i = 0; i < 4; i++) {
      await log.registrar('💥 ERROR: x');
    }
    await log.registrar('otra cosa');

    final lineas = (await log.leerLog()).trim().split('\n');
    expect(lineas, hasLength(3));
    expect(lineas[1], startsWith('↑ repetido 3 veces más (última: '));
    expect(lineas[2], endsWith('otra cosa'));
  });

  test('leer anota las repeticiones pendientes y se siguen contando', () async {
    final log = LogService.paraPruebas(archivo, maxLineas: 100);
    await log.registrar('💥 x');
    await log.registrar('💥 x');

    expect(await log.leerLog(), contains('↑ repetido 1 vez más'));
    await log.registrar('💥 x');

    final contenido = await log.leerLog();
    expect('💥 x'.allMatches(contenido), hasLength(1));
    expect('↑ repetido 1 vez más'.allMatches(contenido), hasLength(2));
  });

  test('los eventos que no son errores nunca se agrupan', () async {
    final log = LogService.paraPruebas(archivo, maxLineas: 100);
    await log.registrar('App abierta');
    await log.registrar('App abierta');

    expect('App abierta'.allMatches(await log.leerLog()), hasLength(2));
  });

  test('limpiar olvida el error repetido', () async {
    final log = LogService.paraPruebas(archivo, maxLineas: 100);
    await log.registrar('💥 x');
    await log.registrar('💥 x');
    await log.limpiar();
    await log.registrar('💥 x');

    final contenido = await log.leerLog();
    expect(contenido, contains('💥 x'));
    expect(contenido, isNot(contains('repetido')));
  });
}

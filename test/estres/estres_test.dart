// Estrés y velocidad. Los límites son 10 veces o más lo medido en un portátil: solo
// deben saltar ante una regresión de orden de magnitud, no por un CI lento.
import 'dart:async';
import 'dart:io';

import 'package:despertador_novia/models/alarma.dart';
import 'package:despertador_novia/models/progreso.dart';
import 'package:despertador_novia/presenters/alarmas_presenter.dart';
import 'package:despertador_novia/screens/pantalla_progreso.dart';
import 'package:despertador_novia/services/audio_service.dart';
import 'package:despertador_novia/services/log_service.dart';
import 'package:despertador_novia/services/progreso_service.dart';
import 'package:despertador_novia/utils/constantes.dart';
import 'package:despertador_novia/utils/progreso.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../unit/presenter_test.dart'
    show
        FakeAlarmService,
        FakePermissionService,
        FakeProgresoService,
        FakeRecordatorioService,
        FakeStorageService,
        FakeView;
import '../widget/ayudas_progreso.dart';

/// package:test captura la traza de cada futuro encadenado y multiplica por 10
/// o más el coste de una cola larga: se mide fuera de su zona, como en la app.
/// Lo que corre aquí no debe lanzar (el error no volvería al test).
Future<T> _sinZonaDeTest<T>(Future<T> Function() accion) =>
    Zone.root.run(accion);

/// Imprime el tiempo y falla si supera [limiteMs].
void _medido(String que, Stopwatch s, int limiteMs) {
  final ms = s.elapsedMicroseconds / 1000;
  // ignore: avoid_print
  print('TIEMPO | $que | ${ms.toStringAsFixed(1)} ms');
  expect(ms, lessThan(limiteMs), reason: que);
}

/// Como el doble del presenter, pero detener también quita la programada.
class _Alarmas extends FakeAlarmService {
  @override
  Future<void> detener(int id) async {
    await super.detener(id);
    programadas.removeWhere((a) => a.id == id);
  }
}

/// 400 días cumplidos o no, terminando ayer.
List<RegistroDia> _registros(DateTime hoy) => [
  for (var i = 400; i > 0; i--)
    RegistroDia(
      dia: DateTime(hoy.year, hoy.month, hoy.day - i),
      posposiciones: i % 3,
      cumplida: i % 5 != 0,
    ),
];

Perfil _perfil(DateTime hoy) => perfilDePrueba(
  diasMeta: const [1, 2, 3, 4, 5, 6, 7],
  desde: DateTime(hoy.year, hoy.month, hoy.day - 400),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final hoy = DateTime(2026, 12, 23, 6, 30);

  group('LogService', () {
    late Directory dir;
    late LogService log;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('estres');
      log = LogService.paraPruebas(
        File('${dir.path}/diag.log'),
        maxLineas: 1000,
        margenRecorte: 100,
      );
    });

    tearDown(() => dir.deleteSync(recursive: true));

    // debugPrint estrangula la consola y ensuciaría la medida.
    final original = debugPrint;
    setUp(() => debugPrint = (m, {wrapWidth}) {});
    tearDown(() => debugPrint = original);

    test('3000 registrar concurrentes', () async {
      final s = Stopwatch()..start();
      await _sinZonaDeTest(
        () => Future.wait([
          for (var i = 0; i < 3000; i++) log.registrar('evento $i'),
        ]),
      );
      _medido('LogService: 3000 registrar() concurrentes', s, 10000);

      final lineas = (await log.leerLog()).trim().split('\n');
      expect(lineas.length, inInclusiveRange(1000, 1100));
      final formato = RegExp(
        r'^\[\d\d/\d\d/\d{4} \d\d:\d\d:\d\d\.\d{3}\] evento (\d+)$',
      );
      final numeros = [
        for (final l in lineas) int.parse(formato.firstMatch(l)!.group(1)!),
      ];
      expect(numeros, [for (var i = 3000 - lineas.length; i < 3000; i++) i]);

      s
        ..reset()
        ..start();
      await log.registrar('suelta');
      _medido('LogService: una escritura suelta (registro lleno)', s, 200);
    });

    test('1000 errores idénticos no expulsan lo anterior', () async {
      await log.registrar('evento útil');
      final s = Stopwatch()..start();
      await _sinZonaDeTest(
        () => Future.wait([
          for (var i = 0; i < 1000; i++) log.registrar('💥 ERROR: desborde'),
        ]),
      );
      _medido('LogService: 1000 errores idénticos', s, 500);

      final contenido = await log.leerLog();
      expect(contenido, contains('evento útil'));
      expect(contenido, contains('↑ repetido 999 veces más'));
      expect(contenido.trim().split('\n'), hasLength(3));
    });
  });

  group('Progreso', () {
    test('300 posposiciones y despertar concurrentes', () async {
      guardado(perfil: _perfil(hoy));
      final servicio = ProgresoService(reloj: () => hoy);

      final s = Stopwatch()..start();
      await _sinZonaDeTest(
        () => Future.wait([
          for (var i = 0; i < 150; i++) servicio.posposicion(),
          servicio.despertar(),
          for (var i = 0; i < 150; i++) servicio.posposicion(),
        ]),
      );
      _medido('ProgresoService: 300 posposicion() + despertar()', s, 35000);

      final ultimo = (await servicio.cargar()).registros.last;
      expect(ultimo.posposiciones, 300);
      expect(ultimo.cumplida, isTrue);
    });

    test('cargar, consolidar y resumir con 400 días', () async {
      final registros = _registros(hoy);
      guardado(perfil: _perfil(hoy), registros: registros);

      var s = Stopwatch()..start();
      final datos = await ProgresoService(reloj: () => hoy).cargar();
      _medido('ProgresoService.cargar() con 400 días', s, 200);
      expect(datos.registros, hasLength(400));

      s = Stopwatch()..start();
      final lista = consolidar(_perfil(hoy), registros, hoy);
      _medido('consolidar() con 400 días', s, 100);

      s = Stopwatch()..start();
      final resumen = resumir(lista);
      _medido('resumir() con 400 días', s, 50);
      expect(resumen.cumplidas + resumen.noCumplidas, 400);
    });
  });

  test('Presenter: 200 alarmas y 50 ciclos rápidos', () async {
    TestWidgetsFlutterBinding.instance.handleAppLifecycleStateChanged(
      AppLifecycleState.resumed,
    );
    final alarmas = _Alarmas();
    final storage = FakeStorageService()
      ..precargar([
        for (var i = 0; i < 200; i++)
          Alarma(
            id: i + 1,
            hora: DateTime(2030, 6, 1, i ~/ 60, i % 60),
            etiqueta: 'A$i',
            diasSemana: [1, 2, 3, 4, 5, 6, 7],
          ),
      ], nextId: 201);
    final presenter = AlarmasPresenter(
      view: FakeView(),
      alarmService: alarmas,
      storageService: storage,
      permissionService: FakePermissionService(),
      recordatorioService: FakeRecordatorioService(),
      progresoService: FakeProgresoService(),
      registro: (_) {},
    );
    addTearDown(presenter.dispose);

    var s = Stopwatch()..start();
    await presenter.iniciar();
    _medido('Presenter.iniciar() con 200 alarmas', s, 500);

    s = Stopwatch()..start();
    for (var i = 0; i < 50; i++) {
      final alarma = presenter.alarmas[i * 4];
      await presenter.toggleAlarma(alarma, false);
      await presenter.toggleAlarma(alarma, true);
      await presenter.posponerAlarma(alarma);
      await presenter.detenerAlarma(alarma);
    }
    _medido('Presenter: 50 ciclos activar/posponer/detener', s, 500);

    final ids = [for (var i = 1; i <= 200; i++) i];
    expect(presenter.alarmas.map((a) => a.id), ids);
    expect(presenter.alarmas.every((a) => a.activa && !a.pospuesta), isTrue);
    expect(alarmas.programadas.map((a) => a.id).toList()..sort(), ids);
  });

  test('AudioService: generar el WAV', () async {
    final dir = Directory.systemTemp.createTempSync('wav');
    const canal = MethodChannel('plugins.flutter.io/path_provider');
    final mensajero =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    mensajero.setMockMethodCallHandler(canal, (_) async => dir.path);
    addTearDown(() async {
      await LogService.instancia.leerLog(); // Espera la escritura pendiente.
      mensajero.setMockMethodCallHandler(canal, null);
      dir.deleteSync(recursive: true);
    });

    final s = Stopwatch()..start();
    await AudioService().prepararSonido();
    _medido('AudioService: generar y escribir el WAV', s, 500);

    // Cabecera de 44 bytes + 3 s de PCM mono de 16 bits a 44,1 kHz.
    expect(File('${dir.path}/$archivoSonido').lengthSync(), 44 + 44100 * 3 * 2);
  });

  testWidgets('PantallaProgreso con 400 días en Todo', (t) async {
    pantallaPequena(t);
    guardado(perfil: _perfil(hoy), registros: _registros(hoy));

    var s = Stopwatch()..start();
    await t.pumpWidget(
      app(
        PantallaProgreso(
          servicio: ProgresoService(reloj: () => hoy),
          reloj: () => hoy,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Todo'));
    await t.pumpAndSettle();
    await t.tap(find.text('Todo'));
    await t.pumpAndSettle();
    _medido('PantallaProgreso: abrir y filtrar Todo (400 días)', s, 10000);

    final posicion = t
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    var maximoFilas = 0;
    var pasos = 0;
    s = Stopwatch()..start();
    while (posicion.pixels < posicion.maxScrollExtent && pasos < 500) {
      posicion.jumpTo(
        (posicion.pixels + 300).clamp(0, posicion.maxScrollExtent),
      );
      await t.pump();
      final filas = find.byType(ListTile, skipOffstage: false).evaluate();
      if (filas.length > maximoFilas) maximoFilas = filas.length;
      pasos++;
    }
    _medido('PantallaProgreso: recorrer hasta el final', s, 20000);
    // ignore: avoid_print
    print('TIEMPO | filas construidas a la vez: $maximoFilas, pasos: $pasos');

    final masAntiguo = DateTime(hoy.year, hoy.month, hoy.day - 400);
    expect(
      find.text(
        '${nombresDias[masAntiguo.weekday - 1]} '
        '${masAntiguo.day}/${masAntiguo.month}',
      ),
      findsOneWidget,
    );
    expect(maximoFilas, lessThan(30));
    expect(t.takeException(), isNull);
  });
}

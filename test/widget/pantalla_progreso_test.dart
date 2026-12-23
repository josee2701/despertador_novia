import 'package:despertador_novia/models/progreso.dart';
import 'package:despertador_novia/screens/pantalla_perfil.dart';
import 'package:despertador_novia/screens/pantalla_progreso.dart';
import 'package:despertador_novia/services/progreso_service.dart';
import 'package:despertador_novia/utils/constantes.dart';
import 'package:despertador_novia/utils/progreso.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayudas_progreso.dart';

// Miércoles 23 de diciembre de 2026 a las 09:00.
var _ahora = DateTime(2026, 12, 23, 9);
DateTime _reloj() => _ahora;

RegistroDia _dia(int dia, bool? cumplida, {(int, int)? a, int pospuso = 0}) =>
    RegistroDia(
      dia: DateTime(2026, 12, dia),
      cumplida: cumplida,
      despertar: a == null ? null : DateTime(2026, 12, dia, a.$1, a.$2),
      posposiciones: pospuso,
    );

class _NoAnota extends ProgresoService {
  _NoAnota() : super(reloj: _reloj);

  @override
  Future<void> despertar() async => throw Exception('disco');
}

Future<void> _abrir(
  WidgetTester t, {
  double escala = 1,
  ProgresoService? servicio,
}) async {
  await t.pumpWidget(
    app(
      PantallaProgreso(reloj: _reloj, servicio: servicio),
      escala: escala,
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUp(() => _ahora = DateTime(2026, 12, 23, 9));

  testWidgets('sin perfil ofrece crear la meta y la muestra al volver', (
    t,
  ) async {
    guardado();
    await _abrir(t);

    await t.tap(find.text('Crear mi meta'));
    await t.pumpAndSettle();
    expect(find.byType(PantallaPerfil), findsOneWidget);
    await t.ensureVisible(find.text('Guardar meta'));
    await t.tap(find.text('Guardar meta'));
    await t.pumpAndSettle();

    expect(find.text('Crear mi meta'), findsNothing);
    expect(
      find.text('Empieza a contar en tu próximo día de meta'),
      findsOneWidget,
    );
    expect(find.textContaining('Hola'), findsNothing);
  });

  testWidgets('lista los días del más reciente al más antiguo', (t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    guardado(
      perfil: perfilDePrueba(),
      registros: [
        _dia(21, true, a: (6, 52)),
        _dia(22, false),
        _dia(23, null, pospuso: 2),
      ],
    );
    await _abrir(t);

    expect(find.text('Hola, Ana'), findsOneWidget);
    expect(find.text('Cumplida · 6:52 AM'), findsOneWidget);
    expect(find.text('No cumplida · sin registro'), findsOneWidget);
    expect(find.text('Pendiente · pospuso 2'), findsOneWidget);
    expect(
      t.getTopLeft(find.widgetWithText(ListTile, 'Mié 23/12')).dy,
      lessThan(t.getTopLeft(find.widgetWithText(ListTile, 'Lun 21/12')).dy),
    );
  });

  testWidgets('porcentaje, totales y rachas', (t) async {
    final registros = [
      _dia(18, true),
      _dia(21, false),
      _dia(22, true),
      _dia(23, true, pospuso: 1),
    ];
    guardado(
      perfil: perfilDePrueba(desde: DateTime(2026, 12, 18)),
      registros: [...registros, _dia(17, true)],
    );
    await _abrir(t);
    // Racha 2; la mejor (17 y 18) también.
    final s = resumir([_dia(17, true), ...registros]);
    expect(find.bySemanticsLabel('Racha: ${s.rachaActual}'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Mejor racha: ${s.mejorRacha}'),
      findsOneWidget,
    );
    // Porcentaje y totales son de la semana (desde el lunes 21).
    expect(find.text('67 %'), findsOneWidget);
    expect(find.text('2 cumplidas'), findsOneWidget);
    expect(find.text('1 no cumplida'), findsOneWidget);
    expect(find.text('1 posposición'), findsOneWidget);
  });

  testWidgets('con 3 cumplidas y 1 no, 75 %', (t) async {
    _ahora = DateTime(2026, 12, 25, 6);
    guardado(
      perfil: perfilDePrueba(),
      registros: [
        _dia(21, true),
        _dia(22, false),
        _dia(23, true),
        _dia(24, true),
      ],
    );
    await _abrir(t);
    expect(find.text('75 %'), findsOneWidget);
  });

  testWidgets('sin días cerrados no hay porcentaje', (t) async {
    guardado(perfil: perfilDePrueba(desde: DateTime(2026, 12, 23)));
    await _abrir(t);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('Semana y Mes filtran la lista y los totales', (t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    _ahora = DateTime(2027, 1, 25, 9);
    guardado(
      perfil: perfilDePrueba(desde: DateTime(2027, 1, 5)),
      registros: [RegistroDia(dia: DateTime(2027, 1, 5), cumplida: true)],
    );
    await _abrir(t);

    expect(find.text('Mar 5/1'), findsNothing);
    expect(find.text('Aún no hay días anotados'), findsOneWidget);
    expect(find.text('0 cumplidas'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);

    await t.tap(find.text('Mes'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Mar 5/1'), findsOneWidget);
    expect(find.text('1 cumplida'), findsOneWidget);
  });

  testWidgets('Todo muestra los meses anteriores', (t) async {
    _ahora = DateTime(2027, 1, 25, 9);
    guardado(
      perfil: perfilDePrueba(desde: DateTime(2027, 1, 25)),
      registros: [_dia(21, true)],
    );
    await _abrir(t);

    await t.tap(find.text('Mes'));
    await t.pumpAndSettle();
    expect(find.text('Lun 21/12'), findsNothing);

    await t.tap(find.text('Todo'));
    await t.pumpAndSettle();
    expect(find.text('Lun 21/12'), findsOneWidget);
    expect(find.text('1 cumplida'), findsOneWidget);
  });

  group('Ya estoy despierto', () {
    final boton = find.text('Ya estoy despierto');

    testWidgets('anota el día y el botón desaparece', (t) async {
      guardado(perfil: perfilDePrueba());
      _ahora = DateTime(2026, 12, 23, 6, 40);
      await _abrir(t);

      await t.tap(boton);
      await t.pumpAndSettle();
      expect(find.text('Cumplida · 6:40 AM'), findsOneWidget);
      expect(boton, findsNothing);
    });

    testWidgets('no existe en día sin meta', (t) async {
      guardado(perfil: perfilDePrueba(diasMeta: [1]));
      await _abrir(t);
      expect(boton, findsNothing);
    });

    testWidgets('no existe antes de las 3:00', (t) async {
      guardado(perfil: perfilDePrueba());
      _ahora = DateTime(2026, 12, 23, 2);
      await _abrir(t);
      expect(boton, findsNothing);
    });

    testWidgets('no existe si la meta empieza mañana', (t) async {
      guardado(perfil: perfilDePrueba(desde: DateTime(2026, 12, 24)));
      await _abrir(t);
      expect(boton, findsNothing);
    });

    testWidgets('al pulsar usa la hora del momento', (t) async {
      guardado(perfil: perfilDePrueba());
      _ahora = DateTime(2026, 12, 23, 6);
      await _abrir(t);
      _ahora = DateTime(2026, 12, 23, 7, 30);
      await t.tap(boton);
      await t.pumpAndSettle();
      expect(find.text('No cumplida · 7:30 AM'), findsOneWidget);
    });

    testWidgets('si falla, avisa y sigue ahí', (t) async {
      guardado(perfil: perfilDePrueba());
      await _abrir(t, servicio: _NoAnota());
      await t.tap(boton);
      await t.pumpAndSettle();
      expect(
        find.text('No se pudo guardar. Inténtalo de nuevo.'),
        findsOneWidget,
      );
      expect(boton, findsOneWidget);
    });
  });

  testWidgets('el lápiz abre el perfil', (t) async {
    guardado(perfil: perfilDePrueba());
    await _abrir(t);
    await t.tap(find.byTooltip('Editar mi meta'));
    await t.pumpAndSettle();
    expect(find.byType(PantallaPerfil), findsOneWidget);
  });

  testWidgets('se recarga cuando otra parte anota', (t) async {
    guardado(perfil: perfilDePrueba());
    _ahora = DateTime(2026, 12, 23, 6, 30);
    await _abrir(t);
    await ProgresoService(reloj: _reloj).despertar();
    await t.pumpAndSettle();
    expect(find.text('Cumplida · 6:30 AM'), findsOneWidget);
  });

  testWidgets('se recarga al volver a primer plano', (t) async {
    guardado(perfil: perfilDePrueba());
    await _abrir(t);
    _ahora = DateTime(2026, 12, 24, 9);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Mié 23/12'), findsOneWidget);
  });

  testWidgets('con datos dañados muestra el error y no escribe', (t) async {
    SharedPreferences.setMockInitialValues({claveRegistros: 'basura'});
    await _abrir(t);

    expect(find.text('No se pudieron leer tus datos'), findsOneWidget);
    expect(find.text('Crear mi meta'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {claveRegistros});
    expect(prefs.getString(claveRegistros), 'basura');
  });

  testWidgets('cabe en 320×568 con letra grande', (t) async {
    pantallaPequena(t);
    guardado(
      perfil: perfilDePrueba(nombre: 'María de los Ángeles Fernández'),
      registros: [
        _dia(21, false, a: (10, 25), pospuso: 12),
        _dia(22, true, a: (6, 52), pospuso: 3),
      ],
    );
    _ahora = DateTime(2026, 12, 23, 6);
    await _abrir(t, escala: 1.3);
    expect(t.takeException(), isNull);
  });

  testWidgets('muestra la meta y avisa si aún no empieza a contar', (t) async {
    guardado(
      perfil: perfilDePrueba(
        diasMeta: const [5, 1],
        desde: DateTime(2026, 12, 24),
      ),
    );
    await _abrir(t);
    expect(find.text('Meta: 7:00 AM · Lun, Vie'), findsOneWidget);
    expect(
      find.text('Empieza a contar en tu próximo día de meta'),
      findsOneWidget,
    );
    expect(find.text('Aún no hay días anotados'), findsNothing);
  });

  testWidgets('sin meta explica para qué sirve y cabe en 320×568', (t) async {
    pantallaPequena(t);
    guardado();
    await _abrir(t, escala: 1.3);
    expect(t.takeException(), isNull);
    expect(find.textContaining('Elige a qué hora'), findsOneWidget);
    expect(find.text('Crear mi meta').hitTestable(), findsOneWidget);
  });

  testWidgets('la gráfica acaba en el mismo cumplimiento y cabe', (t) async {
    pantallaPequena(t);
    guardado(
      perfil: perfilDePrueba(),
      registros: [
        _dia(21, false, a: (7, 25)),
        _dia(22, true, a: (6, 50)),
        _dia(23, null, pospuso: 1),
      ],
    );
    await _abrir(t, escala: 1.3);
    expect(t.takeException(), isNull);
    expect(find.bySemanticsLabel('Cumplimiento: 50 %'), findsOneWidget);
    await t.drag(find.byType(CustomScrollView), const Offset(0, -250));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(
      find.bySemanticsLabel(
        'Gráfica de cumplimiento acumulado: 0 % el Lun 21/12, 50 % el Mar 22/12',
      ),
      findsOneWidget,
    );
  });

  testWidgets('con un solo día cerrado no hay gráfica', (t) async {
    guardado(
      perfil: perfilDePrueba(desde: DateTime(2026, 12, 22)),
      registros: [_dia(22, true, a: (6, 50))],
    );
    await _abrir(t);
    expect(find.text('Cumplimiento acumulado'), findsNothing);
  });
}

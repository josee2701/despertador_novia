import 'package:despertador_novia/screens/pantalla_perfil.dart';
import 'package:despertador_novia/services/progreso_service.dart';
import 'package:despertador_novia/models/progreso.dart';
import 'package:despertador_novia/utils/constantes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayudas_progreso.dart';

// Lunes 21 de diciembre de 2026.
DateTime _temprano() => DateTime(2026, 12, 21, 6);

class _NoGuarda extends ProgresoService {
  @override
  Future<void> guardarPerfil(Perfil perfil) async => throw Exception('disco');
}

FilledButton _guardar(WidgetTester t) => t.widget<FilledButton>(
  find.ancestor(
    of: find.text('Guardar meta'),
    matching: find.byWidgetPredicate((w) => w is FilledButton),
  ),
);

Future<void> _tocar(WidgetTester t, String texto) async {
  await t.ensureVisible(find.text(texto));
  await t.pumpAndSettle();
  await t.tap(find.text(texto));
  await t.pumpAndSettle();
}

/// Abre el perfil como una ruta más, para comprobar que se cierra.
Future<void> _abrir(WidgetTester t, {ProgresoService? servicio}) async {
  await t.pumpWidget(
    app(
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  PantallaPerfil(servicio: servicio, reloj: _temprano),
            ),
          ),
          child: const Text('abrir'),
        ),
      ),
    ),
  );
  await _tocar(t, 'abrir');
}

void main() {
  testWidgets('al crear: 07:00, Lun–Vie y aviso de privacidad', (t) async {
    guardado();
    await _abrir(t);

    expect(find.text('7:00 AM'), findsOneWidget);
    final activos = t
        .widgetList<FilterChip>(find.byType(FilterChip))
        .map((c) => c.selected);
    expect(activos, [true, true, true, true, true, false, false]);
    expect(
      find.text(
        'Tus datos se guardan solo en este teléfono. '
        'Si desinstalas la app, se borran.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('sin días el botón está deshabilitado', (t) async {
    guardado();
    await _abrir(t);
    for (final dia in ['Lun', 'Mar', 'Mié', 'Jue', 'Vie']) {
      await _tocar(t, dia);
    }
    expect(_guardar(t).onPressed, isNull);
  });

  testWidgets('guardar persiste, cierra, y al reabrir aparece', (t) async {
    final registro = <String>[];
    final original = debugPrint;
    debugPrint = (m, {wrapWidth}) => registro.add(m ?? '');
    addTearDown(() => debugPrint = original);
    guardado();
    await _abrir(t);
    await t.enterText(find.byType(TextField), '  Ana  ');
    await _tocar(t, 'Sáb');
    await _tocar(t, 'Guardar meta');

    expect(find.byType(PantallaPerfil), findsNothing);
    final p = await perfilGuardado();
    expect(p.nombre, 'Ana');
    expect((p.metaHora, p.metaMinuto), (7, 0));
    expect(p.diasMeta, [1, 2, 3, 4, 5, 6]);
    expect(p.desde, DateTime(2026, 12, 21));
    // Se restaura aquí: flutter_test lo exige antes de terminar el test.
    debugPrint = original;
    expect(registro.join(), contains('Meta guardada: 7:00 AM, 6 día(s)'));
    expect(registro.join(), isNot(contains('Ana')));

    await _tocar(t, 'abrir');
    expect(find.text('Ana'), findsOneWidget);
    expect(
      t.widgetList<FilterChip>(find.byType(FilterChip)).elementAt(5).selected,
      isTrue,
    );
  });

  testWidgets('una meta antes de las 3:00 no se puede guardar', (t) async {
    guardado(perfil: perfilDePrueba(metaHora: 2, metaMinuto: 59));
    await _abrir(t);

    expect(find.text('2:59 AM'), findsOneWidget);
    expect(find.text('Elige una hora desde las 3:00 AM'), findsOneWidget);
    expect(_guardar(t).onPressed, isNull);
  });

  testWidgets('si guardar falla, avisa y sigue abierta', (t) async {
    guardado();
    await _abrir(t, servicio: _NoGuarda());
    await _tocar(t, 'Guardar meta');

    expect(
      find.text('No se pudo guardar. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(find.byType(PantallaPerfil), findsOneWidget);
    expect(_guardar(t).onPressed, isNotNull);
  });

  testWidgets('con datos dañados muestra el error y no escribe', (t) async {
    SharedPreferences.setMockInitialValues({clavePerfil: 'basura'});
    await _abrir(t);

    expect(find.text('No se pudieron leer tus datos'), findsOneWidget);
    expect(find.text('Guardar meta'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {clavePerfil});
    expect(prefs.getString(clavePerfil), 'basura');

    // Reintentar con los datos ya legibles muestra el formulario.
    await prefs.remove(clavePerfil);
    await _tocar(t, 'Reintentar');
    expect(find.text('Guardar meta'), findsOneWidget);
  });

  testWidgets('cabe en 320×568 con letra grande y teclado', (t) async {
    pantallaPequena(t);
    guardado(perfil: perfilDePrueba(metaHora: 2));
    await t.pumpWidget(app(PantallaPerfil(reloj: _temprano), escala: 1.3));
    await t.pumpAndSettle();

    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Guardar meta'));
    await t.pumpAndSettle();

    expect(t.takeException(), isNull);
    expect(find.text('Guardar meta').hitTestable(), findsOneWidget);
  });
}

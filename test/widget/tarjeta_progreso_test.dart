import 'package:despertador_novia/models/progreso.dart';
import 'package:despertador_novia/screens/pantalla_progreso.dart';
import 'package:despertador_novia/services/progreso_service.dart';
import 'package:despertador_novia/utils/constantes.dart';
import 'package:despertador_novia/widgets/tarjeta_progreso.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayudas_progreso.dart';

// Miércoles 23 de diciembre de 2026.
var _ahora = DateTime(2026, 12, 23, 6);
DateTime _reloj() => _ahora;

Future<void> _pintar(WidgetTester t, Widget hijo, {double escala = 1}) async {
  await t.pumpWidget(
    app(Scaffold(body: Column(children: [hijo])), escala: escala),
  );
  await t.pumpAndSettle();
}

void main() {
  setUp(() => _ahora = DateTime(2026, 12, 23, 6));

  testWidgets('muestra racha y semana, y responde al toque', (t) async {
    var toques = 0;
    await _pintar(
      t,
      TarjetaProgreso(
        datos: (racha: 3, cumplidas: 4, total: 5),
        onTap: () => toques++,
      ),
    );
    await t.tap(find.text('Racha: 3 días · Semana 4/5'));
    expect(toques, 1);
  });

  testWidgets('un solo día va en singular', (t) async {
    await _pintar(
      t,
      TarjetaProgreso(
        datos: (racha: 1, cumplidas: 1, total: 1),
        onTap: () {},
      ),
    );
    expect(find.text('Racha: 1 día · Semana 1/1'), findsOneWidget);
  });

  testWidgets('sin días cerrados esta semana no muestra 0/0', (t) async {
    await _pintar(
      t,
      TarjetaProgreso(datos: (racha: 0, cumplidas: 0, total: 0), onTap: () {}),
    );
    expect(find.text('Racha: 0 días'), findsOneWidget);
  });

  testWidgets('sin datos invita a ponerse una meta', (t) async {
    await _pintar(t, TarjetaProgreso(datos: null, onTap: () {}));
    expect(find.text('Ponte una meta'), findsOneWidget);
  });

  testWidgets('es compacta y cabe en 320×568 con letra grande', (t) async {
    pantallaPequena(t);
    await _pintar(
      t,
      TarjetaProgreso(
        datos: (racha: 400, cumplidas: 7, total: 7),
        onTap: () {},
      ),
      escala: 1.3,
    );
    expect(t.takeException(), isNull);
    expect(t.getSize(find.byType(TarjetaProgreso)).height, lessThanOrEqualTo(64));
  });

  testWidgets('racha global, semana desde el lunes, y se actualiza', (t) async {
    guardado(
      perfil: perfilDePrueba(desde: DateTime(2026, 12, 18)),
      registros: [
        for (final d in [18, 21, 22])
          RegistroDia(dia: DateTime(2026, 12, d), cumplida: true),
      ],
    );
    await _pintar(t, ResumenProgreso(reloj: _reloj));
    expect(find.text('Racha: 3 días · Semana 2/2'), findsOneWidget);

    await ProgresoService(reloj: _reloj).despertar();
    await t.pumpAndSettle();
    expect(find.text('Racha: 4 días · Semana 3/3'), findsOneWidget);

    // Al volver a primer plano otro día, el 24 sin anotar queda perdido.
    _ahora = DateTime(2026, 12, 25, 6);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('Racha: 0 días · Semana 3/4'), findsOneWidget);
  });

  testWidgets('sin perfil, al tocar abre el progreso', (t) async {
    guardado();
    await _pintar(t, ResumenProgreso(reloj: _reloj));
    await t.tap(find.text('Ponte una meta'));
    await t.pumpAndSettle();
    expect(find.byType(PantallaProgreso), findsOneWidget);
    expect(find.text('Crear mi meta'), findsOneWidget);
  });

  testWidgets('con datos dañados no inventa cifras ni escribe', (t) async {
    SharedPreferences.setMockInitialValues({clavePerfil: 'basura'});
    await _pintar(t, ResumenProgreso(reloj: _reloj));
    expect(find.text('Ponte una meta'), findsNothing);
    await t.tap(find.text('Mi progreso'));
    await t.pumpAndSettle();
    expect(find.text('No se pudieron leer tus datos'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(clavePerfil), 'basura');
    expect(prefs.getKeys(), {clavePerfil});
  });
}

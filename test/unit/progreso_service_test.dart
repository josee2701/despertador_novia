import 'package:despertador_novia/models/progreso.dart';
import 'package:despertador_novia/services/progreso_service.dart';
import 'package:despertador_novia/utils/constantes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Perfil _perfil({
  int metaHora = 7,
  List<int> diasMeta = const [1, 2, 3, 4, 5],
  DateTime? desde,
}) => Perfil(
  nombre: 'Ana',
  metaHora: metaHora,
  metaMinuto: 0,
  diasMeta: diasMeta,
  desde: desde ?? DateTime(2026, 12, 14), // lunes
);

void main() {
  late ProgresoService s;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Lunes 21 a las 06:30.
    s = ProgresoService(reloj: () => DateTime(2026, 12, 21, 6, 30));
  });

  test('cambios sube al guardar y anotar, no al cargar', () async {
    final antes = ProgresoService.cambios.value;
    await s.despertar(); // sin perfil no guarda nada
    expect(ProgresoService.cambios.value, antes);
    await s.guardarPerfil(_perfil());
    await s.despertar();
    await s.posposicion();
    await s.cargar();
    expect(ProgresoService.cambios.value, antes + 3);
  });

  test('guardar y cargar devuelve el mismo perfil', () async {
    await s.guardarPerfil(_perfil());
    final datos = await s.cargar();
    expect(datos.perfil!.toJson(), _perfil().toJson());
    // cargar() consolida: la semana anterior queda cerrada y guardada.
    expect(datos.registros, hasLength(5));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(claveRegistros), isNotNull);
  });

  test('sin perfil, despertar y posposicion no crean registros', () async {
    await s.despertar();
    await s.posposicion();
    final datos = await s.cargar();
    expect(datos.perfil, isNull);
    expect(datos.registros, isEmpty);
  });

  test('cambiar la meta no cambia un día ya cumplido', () async {
    await s.guardarPerfil(_perfil());
    await s.despertar();
    await s.guardarPerfil(_perfil(metaHora: 5));
    final hoy = (await s.cargar()).registros.last;
    expect(hoy.dia, DateTime(2026, 12, 21));
    expect(hoy.cumplida, isTrue);
  });

  test('añadir un día a la meta desde hoy no crea fallos pasados', () async {
    await s.guardarPerfil(_perfil());
    await s.guardarPerfil(
      _perfil(diasMeta: [1, 2, 3, 4, 5, 6], desde: DateTime(2026, 12, 21)),
    );
    final dias = (await s.cargar()).registros.map((r) => r.dia.day);
    expect(dias, [14, 15, 16, 17, 18]); // sin el sábado 19
  });

  test('las operaciones concurrentes no se pisan', () async {
    await s.guardarPerfil(_perfil());
    await Future.wait([s.posposicion(), s.despertar()]);
    final hoy = (await s.cargar()).registros.last;
    expect(hoy.posposiciones, 1);
    expect(hoy.cumplida, isNotNull);
  });

  test('JSON ilegible: lanza, no escribe y la cola sigue viva', () async {
    await s.guardarPerfil(_perfil());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(claveRegistros, 'basura');

    await expectLater(s.despertar(), throwsFormatException);
    expect(prefs.getString(claveRegistros), 'basura');

    await prefs.remove(claveRegistros);
    await s.despertar();
    expect((await s.cargar()).registros.last.cumplida, isTrue);
  });
}

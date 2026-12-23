import 'package:despertador_novia/models/progreso.dart';
import 'package:despertador_novia/services/progreso_service.dart';
import 'package:despertador_novia/services/storage_service.dart';
import 'package:despertador_novia/utils/constantes.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

/// Almacén que rechaza cualquier escritura.
class _AlmacenQueFalla extends InMemorySharedPreferencesStore {
  _AlmacenQueFalla() : super.empty();

  @override
  Future<bool> setValue(String valueType, String key, Object value) async =>
      false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> registro;
  final original = debugPrint;

  setUp(() {
    registro = [];
    // LogService escribe cada evento en debugPrint antes de tocar el disco.
    debugPrint = (m, {wrapWidth}) => registro.add(m ?? '');
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() => debugPrint = original);

  test('una alarma corrupta se registra sin su contenido', () async {
    SharedPreferences.setMockInitialValues({
      claveAlarmas: <String>['{"etiqueta":"secreto"'],
    });

    await StorageService().cargarAlarmas();

    expect(registro.join(), contains('corrupta ignorada (FormatException)'));
    expect(registro.join(), isNot(contains('secreto')));
  });

  test('si el teléfono no guarda las alarmas, queda registrado', () async {
    SharedPreferencesStorePlatform.instance = _AlmacenQueFalla();

    await StorageService().guardarAlarmas([], 1);

    expect(registro.join(), contains('no guardó las alarmas'));
  });

  test('guardar la meta lanza y no avisa cambios si no se escribe', () async {
    SharedPreferencesStorePlatform.instance = _AlmacenQueFalla();
    final antes = ProgresoService.cambios.value;

    await expectLater(
      ProgresoService().guardarPerfil(
        Perfil(
          nombre: 'Ana',
          metaHora: 7,
          metaMinuto: 0,
          diasMeta: const [1],
          desde: DateTime(2026, 12, 21),
        ),
      ),
      throwsStateError,
    );
    expect(ProgresoService.cambios.value, antes);
  });
}

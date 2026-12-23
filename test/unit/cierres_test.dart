import 'package:despertador_novia/utils/cierres.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('traduce cada motivo de ApplicationExitInfo', () {
    const esperados = {
      1: 'se cerró sola',
      2: 'el sistema la mató (señal 9)',
      3: 'el sistema la cerró por falta de memoria',
      4: 'error de la app',
      5: 'error nativo',
      6: 'la app se quedó bloqueada (ANR)',
      8: 'cambió un permiso',
      9: 'el sistema la cerró por consumo excesivo',
      10: 'cerrada o forzada por la persona o el fabricante',
      11: 'el usuario del teléfono se detuvo',
      13: 'otro motivo (13)',
    };
    for (final e in esperados.entries) {
      expect(motivoCierre(e.key, 9), e.value);
    }
  });

  test('la línea lleva la fecha y marca los graves', () {
    final momento = DateTime(2026, 12, 23, 7, 5, 9).millisecondsSinceEpoch;

    expect(
      textoCierre((momento: momento, motivo: 6, estado: 0, descripcion: null)),
      '⚠ Cierre anterior de la app (23/12/2026 07:05:09): '
      'la app se quedó bloqueada (ANR)',
    );
    expect(
      textoCierre((momento: momento, motivo: 1, estado: 0, descripcion: null)),
      'Cierre anterior de la app (23/12/2026 07:05:09): se cerró sola',
    );
  });

  test('incluye la explicación del sistema si la hay', () {
    expect(
      textoCierre((momento: 0, motivo: 10, estado: 0, descripcion: 'clean')),
      endsWith('el fabricante — clean'),
    );
  });
}

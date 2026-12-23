import 'package:flutter_test/flutter_test.dart';
import 'package:despertador_novia/models/progreso.dart';
import 'package:despertador_novia/utils/progreso.dart';

void main() {
  group('Perfil', () {
    test('sobrevive a fromJson(toJson())', () {
      final copia = Perfil.fromJson(
        Perfil(
          nombre: 'Ana',
          metaHora: 7,
          metaMinuto: 30,
          diasMeta: [1, 2, 3, 4, 5],
          desde: DateTime(2026, 12, 14),
        ).toJson(),
      );

      expect(copia.nombre, 'Ana');
      expect(copia.metaHora, 7);
      expect(copia.metaMinuto, 30);
      expect(copia.diasMeta, [1, 2, 3, 4, 5]);
      expect(copia.desde, DateTime(2026, 12, 14));
    });
  });

  group('RegistroDia', () {
    test('sobrevive a fromJson(toJson())', () {
      final copia = RegistroDia.fromJson(
        RegistroDia(
          dia: DateTime(2026, 12, 14),
          despertar: DateTime(2026, 12, 14, 6, 50),
          posposiciones: 2,
          cumplida: true,
        ).toJson(),
      );

      expect(copia.dia, DateTime(2026, 12, 14));
      expect(copia.despertar, DateTime(2026, 12, 14, 6, 50));
      expect(copia.posposiciones, 2);
      expect(copia.cumplida, isTrue);
    });

    test('pendiente: despertar y cumplida nulos sobreviven', () {
      final copia = RegistroDia.fromJson(
        RegistroDia(dia: DateTime(2026, 12, 14)).toJson(),
      );

      expect(copia.despertar, isNull);
      expect(copia.posposiciones, 0);
      expect(copia.cumplida, isNull);
    });

    test('dia se guarda sin hora', () {
      final registro = RegistroDia(dia: DateTime(2026, 12, 14, 23, 59));

      expect(registro.dia, DateTime(2026, 12, 14));
    });
  });

  test('diasMeta es una copia inmodificable', () {
    final dias = [1];
    final p = Perfil(
      nombre: 'Ana',
      metaHora: 7,
      metaMinuto: 0,
      diasMeta: dias,
      desde: DateTime(2026, 12, 14),
    );
    dias.add(2);
    expect(p.diasMeta, [1]);
    expect(() => p.diasMeta.add(3), throwsUnsupportedError);
  });

  group('regla de cumplimiento', () {
    final perfil = Perfil(
      nombre: 'Ana',
      metaHora: 7,
      metaMinuto: 0,
      diasMeta: [1, 2, 3, 4, 5],
      desde: DateTime(2026, 12, 14), // lunes
    );

    test('despertar a la hora meta cumple', () {
      final r = anotarDespertar(perfil, [], DateTime(2026, 12, 14, 7, 0));
      expect(r.single.cumplida, isTrue);
    });

    test('un minuto tarde no cumple', () {
      final r = anotarDespertar(perfil, [], DateTime(2026, 12, 14, 7, 1));
      expect(r.single.cumplida, isFalse);
    });

    test('antes de las 03:00 no se anota', () {
      final cuando = DateTime(2026, 12, 14, 2, 59);
      expect(anotarDespertar(perfil, [], cuando), isEmpty);
      expect(anotarPosposicion(perfil, [], cuando), isEmpty);
    });

    test('ni fines de semana ni antes de desde', () {
      expect(anotarDespertar(perfil, [], DateTime(2026, 12, 19, 7)), isEmpty);
      expect(anotarDespertar(perfil, [], DateTime(2026, 12, 11, 7)), isEmpty);
    });

    test('desde con hora se compara solo por fecha', () {
      final p = Perfil(
        nombre: 'Ana',
        metaHora: 7,
        metaMinuto: 0,
        diasMeta: [1],
        desde: DateTime(2026, 12, 14, 22),
      );
      final r = anotarDespertar(p, [], DateTime(2026, 12, 14, 6, 50));
      expect(r.single.cumplida, isTrue);
    });

    test('el primer resultado del día gana', () {
      var r = anotarDespertar(perfil, [], DateTime(2026, 12, 14, 6, 50));
      r = anotarDespertar(perfil, r, DateTime(2026, 12, 14, 9, 0));
      expect(r.single.despertar, DateTime(2026, 12, 14, 6, 50));
      expect(r.single.cumplida, isTrue);
    });

    test('posponer deja el día pendiente y cuenta', () {
      final r = anotarPosposicion(perfil, [], DateTime(2026, 12, 14, 6, 30));
      expect(r.single.posposiciones, 1);
      expect(r.single.cumplida, isNull);
    });

    test('posponer desde las 12:00 no cuenta', () {
      expect(
        anotarPosposicion(perfil, [], DateTime(2026, 12, 14, 12)),
        isEmpty,
      );
    });

    test('despertar tras posponer fija el resultado y conserva la cuenta', () {
      var r = anotarPosposicion(perfil, [], DateTime(2026, 12, 14, 6, 30));
      r = anotarDespertar(perfil, r, DateTime(2026, 12, 14, 6, 35));
      expect(r.single.cumplida, isTrue);
      expect(r.single.posposiciones, 1);
    });

    test('posponer con resultado ya anotado también cuenta', () {
      var r = anotarDespertar(perfil, [], DateTime(2026, 12, 14, 6, 50));
      r = anotarPosposicion(perfil, r, DateTime(2026, 12, 14, 8));
      expect(r.single.posposiciones, 1);
      expect(r.single.cumplida, isTrue);
      expect(r.single.despertar, DateTime(2026, 12, 14, 6, 50));
    });

    test('ordena por día sin mutar la lista de entrada', () {
      final entrada = List<RegistroDia>.unmodifiable([
        RegistroDia(dia: DateTime(2026, 12, 16), cumplida: true),
      ]);
      final r = anotarDespertar(perfil, entrada, DateTime(2026, 12, 15, 7));
      expect(r.map((e) => e.dia.day), [15, 16]);
      expect(entrada.length, 1);
    });
  });

  group('días perdidos y resumen', () {
    final perfil = Perfil(
      nombre: 'Ana',
      metaHora: 7,
      metaMinuto: 0,
      diasMeta: [1, 2, 3, 4, 5],
      desde: DateTime(2026, 12, 14), // lunes
    );

    test('consolidar cierra días pasados y salta el fin de semana', () {
      final r = consolidar(perfil, [], DateTime(2026, 12, 21, 6, 0));
      expect(r.length, 5);
      expect(r.every((d) => d.cumplida == false), isTrue);
    });

    test('un pendiente pasado se cierra y conserva las posposiciones', () {
      var r = anotarPosposicion(perfil, [], DateTime(2026, 12, 14, 6, 30));
      r = consolidar(perfil, r, DateTime(2026, 12, 15, 6, 0));
      expect(r.single.cumplida, isFalse);
      expect(r.single.posposiciones, 1);
    });

    test('conserva registros anteriores a desde y el pendiente de hoy', () {
      final r = consolidar(perfil, [
        RegistroDia(dia: DateTime(2026, 12, 1), cumplida: true),
        RegistroDia(dia: DateTime(2026, 12, 15), posposiciones: 1),
      ], DateTime(2026, 12, 15, 6, 0));
      expect(r.map((d) => d.dia.day), [1, 14, 15]);
      expect(r.map((d) => d.cumplida), [true, false, null]);
    });

    test('fecha adelantada años no genera una lista sin fin', () {
      expect(
        consolidar(perfil, [], DateTime(2040)).length,
        lessThanOrEqualTo(400),
      );
    });

    test('tras un salto de fecha se generan los días más recientes', () {
      final r = consolidar(perfil, [], DateTime(2040, 1, 4)); // miércoles
      expect(r.last.dia, DateTime(2040, 1, 3));
      expect(r.first.dia.isBefore(DateTime(2038, 11, 29)), isFalse);
    });

    test('al pasar de 400 registros se descartan los más antiguos', () {
      final viejos = [
        for (var i = 1; i <= 400; i++)
          RegistroDia(dia: DateTime(2025, 1, i), cumplida: true),
      ];
      final r = consolidar(perfil, viejos, DateTime(2026, 12, 15));
      expect(r.length, 400);
      expect(r.first.dia, DateTime(2025, 1, 2));
      expect(r.last.dia, DateTime(2026, 12, 14));
    });

    test('un reloj adelantado y corregido no deja fallos falsos', () {
      final hoy = DateTime(2026, 12, 21, 6, 0);
      var r = anotarPosposicion(perfil, [], hoy);
      r = consolidar(perfil, r, DateTime(2027, 1, 21, 6, 0));
      r = consolidar(perfil, r, hoy);
      r = anotarDespertar(perfil, r, hoy);
      expect(r.last.dia, DateTime(2026, 12, 21));
      expect(r.last.cumplida, isTrue);
      expect(r.last.posposiciones, 1);
    });

    test('racha ignora el pendiente de hoy', () {
      var r = anotarDespertar(perfil, [], DateTime(2026, 12, 14, 6, 0));
      r = anotarDespertar(perfil, r, DateTime(2026, 12, 15, 6, 0));
      r = anotarPosposicion(perfil, r, DateTime(2026, 12, 16, 6, 0));
      expect(resumir(r).rachaActual, 2);
    });

    test('desde filtra los totales, no las rachas', () {
      final r = [
        for (final (dia, ok) in [
          (14, true),
          (15, true),
          (16, true),
          (17, false),
          (18, true),
        ])
          RegistroDia(
            dia: DateTime(2026, 12, dia),
            cumplida: ok,
            posposiciones: 1,
          ),
      ];
      final s = resumir(r.reversed.toList(), desde: DateTime(2026, 12, 17, 9));
      expect(s.cumplidas, 1);
      expect(s.noCumplidas, 1);
      expect(s.posposiciones, 2);
      expect(s.rachaActual, 1);
      expect(s.mejorRacha, 3);
    });
  });

  group('calcularDesde', () {
    // Lunes 21 de diciembre de 2026.
    Perfil vigente({List<int> dias = const [1, 2, 3, 4, 5]}) => Perfil(
      nombre: 'Ana',
      metaHora: 7,
      metaMinuto: 0,
      diasMeta: dias,
      desde: DateTime(2026, 12, 14, 18),
    );

    test('crear antes de la hora empieza hoy', () {
      final d = calcularDesde(null, 7, 0, DateTime(2026, 12, 21, 6, 0));
      expect(d, DateTime(2026, 12, 21));
    });

    test('crear después de la hora empieza mañana', () {
      final d = calcularDesde(null, 7, 0, DateTime(2026, 12, 31, 7, 1));
      expect(d, DateTime(2027, 1, 1));
    });

    test('editar con la meta vigente empieza hoy, sin borrar el fallo', () {
      final d = calcularDesde(vigente(), 7, 0, DateTime(2026, 12, 21, 9, 0));
      expect(d, DateTime(2026, 12, 21));
    });

    test('añadir hoy como día nuevo ya pasada la hora empieza mañana', () {
      final d = calcularDesde(
        vigente(dias: [2, 3]),
        7,
        0,
        DateTime(2026, 12, 21, 9, 0),
      );
      expect(d, DateTime(2026, 12, 22));
    });

    test('una meta que empieza mañana todavía no regía hoy', () {
      final anterior = Perfil(
        nombre: '',
        metaHora: 7,
        metaMinuto: 0,
        diasMeta: [1],
        desde: DateTime(2026, 12, 22),
      );
      final d = calcularDesde(anterior, 7, 0, DateTime(2026, 12, 21, 9, 0));
      expect(d, DateTime(2026, 12, 22));
    });
  });

  test('serieCumplimiento: acumula, salta pendientes y respeta desde', () {
    RegistroDia d(int dia, bool? c) =>
        RegistroDia(dia: DateTime(2026, 12, dia), cumplida: c);
    // Desordenados a propósito.
    final r = [d(4, false), d(1, true), d(2, false), d(3, null), d(5, true)];
    expect(serieCumplimiento(r).map((p) => p.valor.round()), [100, 50, 33, 50]);
    expect(
      serieCumplimiento(r, desde: DateTime(2026, 12, 4)).map((p) => p.valor),
      [0, 50],
    );
    expect(serieCumplimiento([d(3, null)]), isEmpty);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:despertador_novia/models/progreso.dart';

void main() {
  group('Perfil', () {
    test('sobrevive a fromJson(toJson())', () {
      final copia = Perfil.fromJson(Perfil(
        nombre: 'Ana',
        metaHora: 7,
        metaMinuto: 30,
        diasMeta: [1, 2, 3, 4, 5],
        desde: DateTime(2026, 12, 14),
      ).toJson());

      expect(copia.nombre, 'Ana');
      expect(copia.metaHora, 7);
      expect(copia.metaMinuto, 30);
      expect(copia.diasMeta, [1, 2, 3, 4, 5]);
      expect(copia.desde, DateTime(2026, 12, 14));
    });
  });

  group('RegistroDia', () {
    test('sobrevive a fromJson(toJson())', () {
      final copia = RegistroDia.fromJson(RegistroDia(
        dia: DateTime(2026, 12, 14),
        despertar: DateTime(2026, 12, 14, 6, 50),
        posposiciones: 2,
        cumplida: true,
      ).toJson());

      expect(copia.dia, DateTime(2026, 12, 14));
      expect(copia.despertar, DateTime(2026, 12, 14, 6, 50));
      expect(copia.posposiciones, 2);
      expect(copia.cumplida, isTrue);
    });

    test('pendiente: despertar y cumplida nulos sobreviven', () {
      final copia = RegistroDia.fromJson(
          RegistroDia(dia: DateTime(2026, 12, 14)).toJson());

      expect(copia.despertar, isNull);
      expect(copia.posposiciones, 0);
      expect(copia.cumplida, isNull);
    });

    test('dia se guarda sin hora', () {
      final registro = RegistroDia(dia: DateTime(2026, 12, 14, 23, 59));

      expect(registro.dia, DateTime(2026, 12, 14));
    });
  });
}

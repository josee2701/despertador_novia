import 'dart:convert';

import 'package:despertador_novia/models/progreso.dart';
import 'package:despertador_novia/utils/constantes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App de pruebas; [escala] es el tamaño de letra del sistema.
Widget app(Widget hijo, {double escala = 1}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(escala)),
    child: child!,
  ),
  home: hijo,
);

/// El móvil pequeño de referencia: 320×568.
void pantallaPequena(WidgetTester t) {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Perfil perfilDePrueba({
  String nombre = 'Ana',
  int metaHora = 7,
  int metaMinuto = 0,
  List<int> diasMeta = const [1, 2, 3, 4, 5],
  DateTime? desde,
}) => Perfil(
  nombre: nombre,
  metaHora: metaHora,
  metaMinuto: metaMinuto,
  diasMeta: diasMeta,
  desde: desde ?? DateTime(2026, 12, 21),
);

void guardado({Perfil? perfil, List<RegistroDia> registros = const []}) {
  SharedPreferences.setMockInitialValues({
    if (perfil != null) clavePerfil: jsonEncode(perfil.toJson()),
    if (registros.isNotEmpty)
      claveRegistros: jsonEncode([for (final r in registros) r.toJson()]),
  });
}

Future<Perfil> perfilGuardado() async {
  final prefs = await SharedPreferences.getInstance();
  return Perfil.fromJson(
    jsonDecode(prefs.getString(clavePerfil)!) as Map<String, dynamic>,
  );
}

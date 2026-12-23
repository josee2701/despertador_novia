/// Un cierre anterior del proceso, según `ApplicationExitInfo` de Android.
typedef CierreApp = ({
  int momento,
  int motivo,
  int estado,
  String? descripcion,
});

/// Texto legible del motivo. Los números son las constantes `REASON_*`.
String motivoCierre(int motivo, int estado) => switch (motivo) {
      1 => 'se cerró sola',
      2 => 'el sistema la mató (señal $estado)',
      3 => 'el sistema la cerró por falta de memoria',
      4 => 'error de la app',
      5 => 'error nativo',
      6 => 'la app se quedó bloqueada (ANR)',
      8 => 'cambió un permiso',
      9 => 'el sistema la cerró por consumo excesivo',
      10 => 'cerrada o forzada por la persona o el fabricante',
      11 => 'el usuario del teléfono se detuvo',
      _ => 'otro motivo ($motivo)',
    };

/// Motivos que pueden dejar una alarma sin sonar.
const _graves = {2, 3, 4, 5, 6, 9, 10};

/// Línea del registro para un cierre.
String textoCierre(CierreApp c) {
  final f = DateTime.fromMillisecondsSinceEpoch(c.momento);
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${_graves.contains(c.motivo) ? "⚠ " : ""}Cierre anterior de la app '
      '(${dos(f.day)}/${dos(f.month)}/${f.year} '
      '${dos(f.hour)}:${dos(f.minute)}:${dos(f.second)}): '
      '${motivoCierre(c.motivo, c.estado)}'
      // El texto del fabricante suele decir quién la cerró (p. ej. MIUI).
      '${c.descripcion == null ? "" : " — ${c.descripcion}"}';
}

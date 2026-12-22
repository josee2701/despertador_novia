/// Perfil de la persona y su meta de despertar.
class Perfil {
  final String nombre;

  /// Hora límite (0–23) para considerar cumplida la meta.
  final int metaHora;

  final int metaMinuto;

  /// Días en que aplica la meta (1=Lunes, 7=Domingo).
  final List<int> diasMeta;

  /// Fecha a partir de la cual se lleva el registro.
  final DateTime desde;

  Perfil({
    required this.nombre,
    required this.metaHora,
    required this.metaMinuto,
    required List<int> diasMeta,
    required this.desde,
  }) : diasMeta = List.unmodifiable(diasMeta);

  Map<String, dynamic> toJson() => {
    'nombre': nombre,
    'metaHora': metaHora,
    'metaMinuto': metaMinuto,
    'diasMeta': diasMeta,
    'desde': desde.toIso8601String(),
  };

  factory Perfil.fromJson(Map<String, dynamic> json) => Perfil(
    nombre: json['nombre'] as String,
    metaHora: json['metaHora'] as int,
    metaMinuto: json['metaMinuto'] as int,
    diasMeta: (json['diasMeta'] as List<dynamic>).cast<int>().toList(),
    desde: DateTime.parse(json['desde'] as String),
  );
}

/// Resultado de un día con meta.
class RegistroDia {
  /// Fecha sin hora.
  final DateTime dia;

  /// Momento en que se levantó, si se anotó.
  final DateTime? despertar;

  final int posposiciones;

  /// `null` mientras el día está pendiente.
  final bool? cumplida;

  RegistroDia({
    required DateTime dia,
    this.despertar,
    this.posposiciones = 0,
    this.cumplida,
  }) : dia = DateTime(dia.year, dia.month, dia.day);

  Map<String, dynamic> toJson() => {
    'dia': dia.toIso8601String(),
    'despertar': despertar?.toIso8601String(),
    'posposiciones': posposiciones,
    'cumplida': cumplida,
  };

  factory RegistroDia.fromJson(Map<String, dynamic> json) {
    final despertar = json['despertar'] as String?;
    return RegistroDia(
      dia: DateTime.parse(json['dia'] as String),
      despertar: despertar == null ? null : DateTime.parse(despertar),
      posposiciones: json['posposiciones'] as int,
      cumplida: json['cumplida'] as bool?,
    );
  }
}

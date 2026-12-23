import 'dart:async';

import 'package:flutter/material.dart';

import '../models/progreso.dart';
import '../services/log_service.dart';
import '../services/progreso_service.dart';
import '../utils/constantes.dart';
import '../utils/date_utils.dart';
import '../utils/progreso.dart';

/// Nombre y meta de despertar. Todo se queda en el teléfono.
class PantallaPerfil extends StatefulWidget {
  const PantallaPerfil({super.key, this.servicio, this.reloj});

  final ProgresoService? servicio;
  final DateTime Function()? reloj;

  @override
  State<PantallaPerfil> createState() => _PantallaPerfilState();
}

class _PantallaPerfilState extends State<PantallaPerfil> {
  late final DateTime Function() _reloj = widget.reloj ?? DateTime.now;
  late final ProgresoService _servicio =
      widget.servicio ?? ProgresoService(reloj: _reloj);

  final _nombre = TextEditingController();
  TimeOfDay _hora = const TimeOfDay(hour: 7, minute: 0);
  final Set<int> _dias = {1, 2, 3, 4, 5};
  Perfil? _anterior;
  bool _cargando = true;
  bool _error = false;
  bool _guardando = false;

  /// Antes de las 03:00 el despertar no se anota.
  bool get _horaValida => _hora.hour >= 3;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = false;
    });
    try {
      final perfil = (await _servicio.cargar()).perfil;
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _anterior = perfil;
        if (perfil == null) return;
        _nombre.text = perfil.nombre;
        _hora = TimeOfDay(hour: perfil.metaHora, minute: perfil.metaMinuto);
        _dias
          ..clear()
          ..addAll(perfil.diasMeta);
      });
    } catch (e) {
      unawaited(LogService.instancia
          .registrar('⚠ ERROR al leer el perfil: ${e.runtimeType}'));
      // Sin formulario: guardar uno vacío pisaría lo que ya hay.
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = true;
      });
    }
  }

  Future<void> _elegirHora() async {
    final nueva = await showTimePicker(
      context: context,
      initialTime: _hora,
      helpText: 'Selecciona la hora',
      confirmText: 'Aceptar',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          timePickerTheme: TimePickerThemeData(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
        child: child!,
      ),
    );
    if (nueva != null && mounted) setState(() => _hora = nueva);
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final perfil = Perfil(
      nombre: _nombre.text.trim(),
      metaHora: _hora.hour,
      metaMinuto: _hora.minute,
      diasMeta: _dias.toList()..sort(),
      desde: calcularDesde(_anterior, _hora.hour, _hora.minute, _reloj()),
    );
    try {
      await _servicio.guardarPerfil(perfil);
      // Sin el nombre: el registro se comparte.
      unawaited(LogService.instancia.registrar(
          'Meta guardada: ${formatearHoraAMPM(DateTime(0, 1, 1, perfil.metaHora, perfil.metaMinuto))}, '
          '${perfil.diasMeta.length} día(s)'));
      if (!mounted) return;
      // Solo se cierra esta pantalla: encima puede haber una alarma sonando.
      final ruta = ModalRoute.of(context)!;
      if (ruta.isCurrent) {
        Navigator.pop(context);
      } else if (ruta.isActive) {
        Navigator.of(context).removeRoute(ruta);
      }
    } catch (e) {
      unawaited(LogService.instancia
          .registrar('⚠ ERROR al guardar la meta: ${e.runtimeType}'));
      if (!mounted) return;
      setState(() => _guardando = false);
      avisarNoGuardado(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mi meta')),
      body: SafeArea(
        child: _cargando
            ? const Center(child: CircularProgressIndicator())
            : _error
            ? ErrorDeDatos(onReintentar: _cargar)
            : _formulario(context),
      ),
    );
  }

  Widget _formulario(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nombre,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'Nombre (opcional)',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Quiero levantarme a las',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _elegirHora,
            icon: const Icon(Icons.schedule),
            label: Text(
              formatearHoraAMPM(DateTime(0, 1, 1, _hora.hour, _hora.minute)),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          if (!_horaValida)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Elige una hora desde las 3:00 AM',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (var dia = 1; dia <= 7; dia++)
                FilterChip(
                  label: Text(nombresDias[dia - 1]),
                  selected: _dias.contains(dia),
                  onSelected: (activo) => setState(
                    () => activo ? _dias.add(dia) : _dias.remove(dia),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('Cuenta cuando apagas la alarma, después de confirmar'),
          const SizedBox(height: 12),
          Text(
            'Tus datos se guardan solo en este teléfono. Si desinstalas la app, '
            'se borran.',
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _horaValida && _dias.isNotEmpty && !_guardando
                ? _guardar
                : null,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Guardar meta'),
          ),
        ],
      ),
    );
  }
}

/// Aviso común cuando no se puede escribir el perfil o el registro.
void avisarNoGuardado(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      const SnackBar(
        content: Text('No se pudo guardar. Inténtalo de nuevo.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Estado de error cuando lo guardado no se puede leer.
class ErrorDeDatos extends StatelessWidget {
  const ErrorDeDatos({super.key, required this.onReintentar});

  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            const Text(
              'No se pudieron leer tus datos',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onReintentar,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

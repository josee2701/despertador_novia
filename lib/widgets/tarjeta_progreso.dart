import 'dart:async';

import 'package:flutter/material.dart';

import '../screens/pantalla_progreso.dart';
import '../services/log_service.dart';
import '../services/progreso_service.dart';
import '../utils/progreso.dart';

/// Resumen de una línea de la meta.
class TarjetaProgreso extends StatelessWidget {
  const TarjetaProgreso({
    super.key,
    required this.datos,
    required this.onTap,
    this.fallo = false,
  });

  /// `null` si todavía no hay meta.
  final ({int racha, int cumplidas, int total})? datos;
  final VoidCallback onTap;

  /// No se pudo leer lo guardado: no se muestran cifras.
  final bool fallo;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final d = datos;
    final texto = fallo
        ? 'Mi progreso'
        : d == null
        ? 'Ponte una meta'
        : 'Racha: ${d.racha} ${d.racha == 1 ? 'día' : 'días'}'
              '${d.total == 0 ? '' : ' · Semana ${d.cumplidas}/${d.total}'}';

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      elevation: 0,
      color: esquema.primaryContainer.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(Icons.insights, size: 20, color: esquema.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      texto,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [TarjetaProgreso] con sus datos al día. Carga aparte de las alarmas, así
/// que ni las retrasa ni las rompe.
class ResumenProgreso extends StatefulWidget {
  const ResumenProgreso({super.key, this.servicio, this.reloj});

  final ProgresoService? servicio;
  final DateTime Function()? reloj;

  @override
  State<ResumenProgreso> createState() => _ResumenProgresoState();
}

class _ResumenProgresoState extends State<ResumenProgreso>
    with WidgetsBindingObserver {
  late final DateTime Function() _reloj = widget.reloj ?? DateTime.now;
  late final ProgresoService _servicio =
      widget.servicio ?? ProgresoService(reloj: _reloj);

  ({int racha, int cumplidas, int total})? _datos;
  bool _cargado = false;
  bool _fallo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProgresoService.cambios.addListener(_cargar);
    _cargar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ProgresoService.cambios.removeListener(_cargar);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Puede haber cambiado el día.
    if (state == AppLifecycleState.resumed) _cargar();
  }

  Future<void> _cargar() async {
    try {
      final (:perfil, :registros) = await _servicio.cargar();
      if (!mounted) return;
      final hoy = _reloj();
      final semana = resumir(
        registros,
        desde: DateTime(hoy.year, hoy.month, hoy.day - (hoy.weekday - 1)),
      );
      setState(() {
        _datos = perfil == null
            ? null
            : (
                racha: semana.rachaActual,
                cumplidas: semana.cumplidas,
                total: semana.cumplidas + semana.noCumplidas,
              );
        _cargado = true;
        _fallo = false;
      });
    } catch (e) {
      unawaited(LogService.instancia
          .registrar('⚠ ERROR al cargar el resumen de progreso: ${e.runtimeType}'));
      if (!mounted) return;
      setState(() {
        _cargado = true;
        _fallo = true;
      });
    }
  }

  Future<void> _abrir() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaProgreso(servicio: _servicio, reloj: _reloj),
      ),
    );
    if (mounted) await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    // Hueco del mismo alto para que la lista no salte al cargar.
    if (!_cargado) return const SizedBox(height: 56);
    return TarjetaProgreso(datos: _datos, fallo: _fallo, onTap: _abrir);
  }
}

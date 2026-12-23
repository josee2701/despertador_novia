import 'package:flutter/material.dart';

import '../models/progreso.dart';
import '../services/progreso_service.dart';
import '../utils/constantes.dart';
import '../utils/date_utils.dart';
import 'pantalla_perfil.dart';

/// Historial y resumen de la meta de despertar.
class PantallaProgreso extends StatefulWidget {
  const PantallaProgreso({super.key, this.servicio, this.reloj});

  final ProgresoService? servicio;
  final DateTime Function()? reloj;

  @override
  State<PantallaProgreso> createState() => _PantallaProgresoState();
}

class _PantallaProgresoState extends State<PantallaProgreso>
    with WidgetsBindingObserver {
  late final DateTime Function() _reloj = widget.reloj ?? DateTime.now;
  late final ProgresoService _servicio =
      widget.servicio ?? ProgresoService(reloj: _reloj);

  ({Perfil? perfil, List<RegistroDia> registros})? _datos;
  bool _error = false;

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
      final datos = await _servicio.cargar();
      if (!mounted) return;
      setState(() {
        _datos = datos;
        _error = false;
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    }
  }

  void _abrirPerfil() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaPerfil(servicio: _servicio, reloj: _reloj),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final datos = _datos;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi progreso'),
        actions: [
          if (!_error && datos?.perfil != null)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar mi meta',
              onPressed: _abrirPerfil,
            ),
        ],
      ),
      body: SafeArea(
        child: _error
            ? ErrorDeDatos(onReintentar: _cargar)
            : datos == null
            ? const Center(child: CircularProgressIndicator())
            : datos.perfil == null
            ? Center(
                child: FilledButton(
                  onPressed: _abrirPerfil,
                  child: const Text('Crear mi meta'),
                ),
              )
            : _progreso(context, datos.perfil!, datos.registros),
      ),
    );
  }

  Widget _progreso(
    BuildContext context,
    Perfil perfil,
    List<RegistroDia> registros,
  ) {
    final dias = registros.reversed.toList();
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          sliver: SliverList.list(
            children: [
              if (perfil.nombre.isNotEmpty)
                Text(
                  'Hola, ${perfil.nombre}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
        if (dias.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Aún no hay días anotados',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          SliverList.builder(
            itemCount: dias.length,
            itemBuilder: (context, i) => _FilaDia(registro: dias[i]),
          ),
      ],
    );
  }
}

/// Un día del historial: el estado se lee por icono y texto, no solo color.
class _FilaDia extends StatelessWidget {
  const _FilaDia({required this.registro});

  final RegistroDia registro;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final (icono, color, estado) = switch (registro.cumplida) {
      true => (Icons.check_circle, esquema.primary, 'Cumplida'),
      false => (Icons.cancel, esquema.error, 'No cumplida'),
      null => (Icons.hourglass_empty, esquema.outline, 'pendiente'),
    };
    final despertar = registro.despertar;
    final detalle = [
      estado,
      if (despertar != null)
        formatearHoraAMPM(despertar)
      else if (registro.cumplida == false)
        'sin registro',
      if (registro.posposiciones > 0) 'pospuso ${registro.posposiciones}',
    ].join(' · ');

    return ListTile(
      leading: Icon(icono, color: color),
      title: Text(
        '${nombresDias[registro.dia.weekday - 1]} ${registro.dia.day}',
      ),
      subtitle: Text(detalle),
    );
  }
}

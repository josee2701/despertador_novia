import 'dart:async';

import 'package:flutter/material.dart';

import '../models/progreso.dart';
import '../services/log_service.dart';
import '../services/progreso_service.dart';
import '../utils/constantes.dart';
import '../utils/date_utils.dart';
import '../utils/progreso.dart';
import '../widgets/grafica_cumplimiento.dart';
import 'pantalla_perfil.dart';

enum _Filtro { semana, mes, todo }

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
  _Filtro _filtro = _Filtro.semana;
  bool _anotando = false;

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
    } catch (e) {
      unawaited(LogService.instancia
          .registrar('⚠ ERROR al cargar el progreso: ${e.runtimeType}'));
      if (mounted) setState(() => _error = true);
    }
  }

  /// Hoy es día meta, sigue sin resultado y ya son las 3:00 o más.
  bool _puedeAnotar() {
    final perfil = _datos?.perfil;
    if (perfil == null) return false;
    final ahora = _reloj();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final desde = perfil.desde;
    return ahora.hour >= 3 &&
        !hoy.isBefore(DateTime(desde.year, desde.month, desde.day)) &&
        perfil.diasMeta.contains(hoy.weekday) &&
        !_datos!.registros.any((r) => r.dia == hoy && r.cumplida != null);
  }

  Future<void> _despertar() async {
    if (_anotando) return;
    // La pantalla pudo quedar abierta de un día para otro.
    if (!_puedeAnotar()) return _cargar();
    setState(() => _anotando = true);
    try {
      await _servicio.despertar();
      await _cargar();
    } catch (e) {
      unawaited(LogService.instancia
          .registrar('⚠ ERROR al anotar el despertar a mano: ${e.runtimeType}'));
      if (mounted) avisarNoGuardado(context);
    }
    if (mounted) setState(() => _anotando = false);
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
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(
                        Icons.wb_sunny_outlined,
                        size: 64,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Elige a qué hora quieres levantarte y mira aquí '
                        'cuántos días lo logras.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _abrirPerfil,
                        child: const Text('Crear mi meta'),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: _progreso(context, datos.perfil!, datos.registros),
                  ),
                  if (_puedeAnotar())
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _anotando ? null : _despertar,
                          icon: const Icon(Icons.wb_sunny_outlined),
                          label: const Text('Ya estoy despierto'),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _progreso(
    BuildContext context,
    Perfil perfil,
    List<RegistroDia> registros,
  ) {
    final hoy = _reloj();
    final desde = switch (_filtro) {
      _Filtro.semana => DateTime(
        hoy.year,
        hoy.month,
        hoy.day - (hoy.weekday - 1),
      ),
      _Filtro.mes => DateTime(hoy.year, hoy.month),
      _Filtro.todo => null,
    };
    final dias = registros.reversed
        .where((r) => desde == null || !r.dia.isBefore(desde))
        .toList();
    final resumen = resumir(registros, desde: desde);
    final serie = serieCumplimiento(registros, desde: desde);
    final cerrados = resumen.cumplidas + resumen.noCumplidas;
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
              Text(_textoMeta(perfil)),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Cifra('Racha', '${resumen.rachaActual}'),
                  _Cifra('Mejor racha', '${resumen.mejorRacha}'),
                  _Cifra(
                    'Cumplimiento',
                    cerrados == 0
                        ? '—'
                        : '${(resumen.cumplidas * 100 / cerrados).round()} %',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<_Filtro>(
                // La marca partía "Semana" en dos líneas en móviles estrechos.
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: _Filtro.semana, label: Text('Semana')),
                  ButtonSegment(value: _Filtro.mes, label: Text('Mes')),
                  ButtonSegment(value: _Filtro.todo, label: Text('Todo')),
                ],
                selected: {_filtro},
                onSelectionChanged: (s) => setState(() => _filtro = s.first),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                runSpacing: 4,
                children: [
                  _total(
                    Icons.check_circle,
                    _plural(resumen.cumplidas, 'cumplida', 'cumplidas'),
                  ),
                  _total(
                    Icons.cancel,
                    _plural(resumen.noCumplidas, 'no cumplida', 'no cumplidas'),
                  ),
                  _total(
                    Icons.snooze,
                    _plural(
                      resumen.posposiciones,
                      'posposición',
                      'posposiciones',
                    ),
                  ),
                ],
              ),
              // Con un solo día no hay línea que dibujar.
              if (serie.length > 1) ...[
                const SizedBox(height: 16),
                GraficaCumplimiento(serie: serie),
              ],
            ],
          ),
        ),
        if (dias.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                perfil.desde.isAfter(hoy)
                    ? 'Empieza a contar en tu próximo día de meta'
                    : 'Aún no hay días anotados',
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

/// "Meta: 7:00 AM · Lun, Mar, Mié".
String _textoMeta(Perfil p) {
  final hora = formatearHoraAMPM(DateTime(2000, 1, 1, p.metaHora, p.metaMinuto));
  final dias = p.diasMeta.length == 7
      ? 'Todos los días'
      : ([...p.diasMeta]..sort()).map((d) => nombresDias[d - 1]).join(', ');
  return 'Meta: $hora · $dias';
}

String _plural(int n, String uno, String varios) =>
    '$n ${n == 1 ? uno : varios}';

Widget _total(IconData icono, String texto) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(icono, size: 18),
    const SizedBox(width: 4),
    Flexible(child: Text(texto)),
  ],
);

/// Una de las tres cifras de cabecera.
class _Cifra extends StatelessWidget {
  const _Cifra(this.titulo, this.valor);

  final String titulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Expanded(
      child: Semantics(
        container: true,
        label: '$titulo: $valor',
        excludeSemantics: true,
        child: Card(
          elevation: 0,
          color: esquema.primaryContainer.withValues(alpha: 0.4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                Text(
                  valor,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: esquema.primary,
                  ),
                ),
                FittedBox(fit: BoxFit.scaleDown, child: Text(titulo)),
              ],
            ),
          ),
        ),
      ),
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
      null => (Icons.hourglass_empty, esquema.outline, 'Pendiente'),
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
        fechaCorta(registro.dia),
      ),
      subtitle: Text(detalle),
    );
  }
}

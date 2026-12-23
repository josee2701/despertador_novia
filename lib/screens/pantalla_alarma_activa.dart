import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/alarma.dart';
import '../utils/date_utils.dart';
import '../widgets/slide_desbloqueo.dart';

/// Pantalla de pantalla completa que se muestra cuando una alarma está sonando.
///
/// Diseño:
/// - Fondo con gradiente oscuro
/// - Etiqueta de la alarma centrada arriba
/// - Hora actual en grande en el centro
/// - Instrucción de dirección debajo de la hora
/// - Widget de deslizar invisible en la parte inferior
/// - Countdown de 5s tras desbloqueo exitoso
class PantallaAlarmaActiva extends StatefulWidget {
  final Alarma alarma;
  final VoidCallback onDetener;
  final VoidCallback onPosponer;
  final VoidCallback? onCerrarConConfirmacion; // ← NUEVO

  const PantallaAlarmaActiva({
    super.key,
    required this.alarma,
    required this.onDetener,
    required this.onPosponer,
    this.onCerrarConConfirmacion, // ← NUEVO
  });

  @override
  State<PantallaAlarmaActiva> createState() => _PantallaAlarmaActivaState();
}

class _PantallaAlarmaActivaState extends State<PantallaAlarmaActiva>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  bool _desbloqueado = false;
  int _countdownSegundos = 5;
  Timer? _countdownTimer;

  String _direccionTexto = '';

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pulseController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  /// Cierra esta pantalla. La ruta siempre se abre con `push` sobre
  /// `PantallaAlarmas`, así que `canPop()` es true; la guarda solo evita un
  /// `pop` de la ruta raíz.
  ///
  /// Deliberadamente NO hay respaldo con `SystemNavigator.pop()`: quienes nos
  /// llaman lanzan métodos async del presenter sin esperarlos (p. ej.
  /// `cerrarConConfirmacion` detiene, reprograma a +30 s y guarda), y cerrar
  /// la actividad aquí podría matar el aislado antes de programar la
  /// re-sonada de confirmación.
  void _cerrarPantallaAlarma() {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

  void _detener() {
    widget.onDetener();
    _cerrarPantallaAlarma();
  }

  void _posponer() {
    widget.onPosponer();
    _cerrarPantallaAlarma();
  }

  void _onDireccionCambiada(String direccion) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _direccionTexto = direccion);
    });
  }

  void _iniciarCountdown() {
    if (!mounted) return;
    setState(() {
      _desbloqueado = true;
      _countdownSegundos = _kDuracionCountdown;
    });

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_countdownSegundos <= 1) {
        t.cancel();
        if (mounted) {
          // Solo lanzar confirmación si (a) el callback existe Y (b) no es ya la confirmación.
          // Sin la segunda condición → loop infinito.
          if (widget.onCerrarConConfirmacion != null &&
              !widget.alarma.confirmacionPendiente) {
            widget.onCerrarConConfirmacion!();
            _cerrarPantallaAlarma(); // ← cerrar pantalla tras lanzar confirmación
          } else {
            _detener(); // confirmación final o sin callback → detenida definitivamente
          }
        }
      } else {
        if (mounted) setState(() => _countdownSegundos--);
      }
    });
  }

  /// Alto de la zona de arrastre, ajustado al espacio de la pantalla.
  ///
  /// Esta Column no tiene scroll: si el deslizador ocupa más de lo que sobra,
  /// los `Spacer` se quedan sin sitio y desborda. Reducirlo NO hace el gesto
  /// más fácil —lo que hay que deslizar es una constante del widget—, solo
  /// acorta el trecho en el que el control acompaña al dedo.
  double _alturaDeslizador(BuildContext context) {
    final alto = MediaQuery.sizeOf(context).height;
    if (alto >= 760) return 220;
    if (alto >= 660) return 170;
    return 120;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFF1a1a2e),
                Color(0xFF16213e),
                Color(0xFF0f3460),
              ],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 1),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.alarm,
                        color: Colors.white.withValues(alpha: 0.6),
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          widget.alarma.etiqueta,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                if (widget.alarma.diasSemana.isNotEmpty)
                  Text(
                    widget.alarma.diasSemana.length == 7
                        ? 'Todos los días'
                        : widget.alarma.diasSemana.length == 5 &&
                                !widget.alarma.diasSemana.contains(6) &&
                                !widget.alarma.diasSemana.contains(7)
                            ? 'Lunes a viernes'
                            : '${widget.alarma.diasSemana.length} días seleccionados',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 13,
                    ),
                  ),

                const Spacer(flex: 1),

                AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final scale = 1.0 + (_pulseController.value * 0.03);
                    return Transform.scale(
                      scale: scale,
                      child: child,
                    );
                  },
                  child: const RelojAlarma(),
                ),

                const Spacer(flex: 1),

                if (_desbloqueado)
                  _CountdownWidget(
                    segundos: _countdownSegundos,
                    esConfirmacion: widget.alarma.confirmacionPendiente,
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        'Para apagar, $_direccionTexto',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Desliza en esa dirección sobre el botón',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),

                const SizedBox(height: 32),

                if (!_desbloqueado)
                  SlideDesbloqueo(
                    onDesbloqueado: _iniciarCountdown,
                    umbral: 0.75,
                    onDireccionCambiada: _onDireccionCambiada,
                    altura: _alturaDeslizador(context),
                  ),

                const SizedBox(height: 24),

                if (!_desbloqueado) BotonPosponerRetardado(onPosponer: _posponer),

                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const int _kDuracionCountdown = 5;

class _CountdownWidget extends StatelessWidget {
  final int segundos;
  final bool esConfirmacion; // ← NUEVO

  const _CountdownWidget({
    required this.segundos,
    this.esConfirmacion = false, // ← NUEVO
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          esConfirmacion
              ? '¡Alarma apagada!'
              : '¡Casi! Volverá a sonar en 30 segundos',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.green.withValues(alpha: 0.9),
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 1.0, end: segundos / _kDuracionCountdown.toDouble()),
                duration: const Duration(milliseconds: 300),
                builder: (context, value, _) {
                  return CircularProgressIndicator(
                    value: value,
                    strokeWidth: 4,
                    backgroundColor: Colors.white.withValues(alpha: 0.1),
                    valueColor: AlwaysStoppedAnimation(
                      Colors.green.withValues(alpha: 0.8),
                    ),
                  );
                },
              ),
            ),
            Text(
              '$segundos',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w300,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          esConfirmacion ? '¡Buenos días!' : 'Así confirmas que estás despierto',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.4),
            fontSize: 13,
          ),
        ),
      ],
    );
  }
}

class FadeIn extends StatefulWidget {
  final Widget child;
  const FadeIn({super.key, required this.child});

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeIn,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _animation, child: widget.child);
  }
}

/// Reloj de la pantalla de alarma. Tiene su propio timer para que el
/// segundero solo reconstruya este widget y no el deslizador ni los botones.
class RelojAlarma extends StatefulWidget {
  const RelojAlarma({super.key});

  @override
  State<RelojAlarma> createState() => _RelojAlarmaState();
}

class _RelojAlarmaState extends State<RelojAlarma> {
  DateTime _ahora = DateTime.now();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _ahora = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final partes = partesHora12h(_ahora);
    final horas = partes.hora.toString();
    final minutos = partes.minuto.toString().padLeft(2, '0');
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '$horas:$minutos',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 88,
            fontWeight: FontWeight.w100,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          partes.periodo,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.6),
            fontSize: 22,
            fontWeight: FontWeight.w300,
          ),
        ),
      ],
    );
  }
}

/// Botón de emergencia "Posponer 5 min": aparece a los 10 s. Su timer vive
/// aquí para que su aparición no reconstruya el resto de la pantalla.
class BotonPosponerRetardado extends StatefulWidget {
  final VoidCallback onPosponer;
  const BotonPosponerRetardado({super.key, required this.onPosponer});

  @override
  State<BotonPosponerRetardado> createState() => _BotonPosponerRetardadoState();
}

class _BotonPosponerRetardadoState extends State<BotonPosponerRetardado> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return FadeIn(
      child: Center(
        child: OutlinedButton.icon(
          onPressed: widget.onPosponer,
          icon: const Icon(Icons.snooze),
          label: const Text('Posponer 5 min'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
            minimumSize: const Size(200, 56),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          ),
        ),
      ),
    );
  }
}

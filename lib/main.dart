import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'screens/pantalla_alarmas.dart';
import 'services/audio_service.dart';
import 'services/log_service.dart';

/// Punto de entrada de la aplicación.
///
/// Inicializa los servicios necesarios antes de lanzar la app:
/// - Captura global de errores hacia el registro de diagnóstico
/// - Genera el archivo de audio de la alarma
/// - Configura Flutter bindings
/// - Inicializa el SDK de anuncios móviles
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  _configurarCapturaDeErrores();

  // Dibujar de borde a borde (detrás de las barras de estado y navegación)
  // también en Android 14 o anterior, igual que Android 15+ hace por defecto.
  // Así todos los usuarios ven la misma UI; los insets los cubren Scaffold
  // y SafeArea.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  // Inicializar SDK de anuncios (no bloqueante)
  unawaited(MobileAds.instance.initialize());

  // Preparar el sonido de alarma antes de iniciar la UI
  await AudioService().prepararSonido();

  runApp(const MiDespertadorApp());
}

/// Engancha los handlers globales de error de Flutter al [LogService] para que
/// CUALQUIER comportamiento anormal (crashes, asserts, errores async) quede
/// registrado con marca de tiempo y aparezca en la pantalla de Diagnóstico.
void _configurarCapturaDeErrores() {
  // Errores del framework (build, layout, asserts de widgets como Scrollbar).
  final manejadorPrevio = FlutterError.onError;
  FlutterError.onError = (details) {
    manejadorPrevio?.call(details); // Mantiene la consola roja en debug.
    final lib = details.library == null ? '' : ' [${details.library}]';
    unawaited(LogService.instancia.registrar(
      '💥 ERROR$lib: ${details.exceptionAsString()}${_traza(details.stack)}',
    ));
  };

  // Errores asíncronos no capturados (fuera del árbol de widgets).
  WidgetsBinding.instance.platformDispatcher.onError = (error, stack) {
    unawaited(
      LogService.instancia
          .registrar('💥 ERROR no controlado: $error${_traza(stack)}'),
    );
    return false; // Deja que el sistema también lo procese.
  };
}

/// Primeras líneas de la traza, en una sola línea del registro.
String _traza(StackTrace? traza) => traza == null
    ? ''
    : ' | ${traza.toString().trim().split('\n').take(6).join(' | ')}';

/// Widget raíz de la aplicación.
///
/// Configura el tema Material 3 con el esquema de colores
/// y establece la pantalla principal.
class MiDespertadorApp extends StatelessWidget {
  const MiDespertadorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final esquema = ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0));
    return MaterialApp(
      title: 'Mi Despertador',
      debugShowCheckedModeBanner: false,
      // Siempre en español. La variante US es la que usa AM/PM en el selector
      // de hora, como el resto de la app.
      locale: const Locale('es', 'US'),
      supportedLocales: const [Locale('es', 'US')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: esquema,
        appBarTheme: AppBarTheme(
          backgroundColor: esquema.primary,
          foregroundColor: esquema.onPrimary,
          elevation: 0,
        ),
      ),
      home: const PantallaAlarmas(),
    );
  }
}

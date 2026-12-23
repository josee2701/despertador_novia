import 'package:flutter/material.dart';

import '../utils/date_utils.dart';

/// Azul de la marca: más vivo que `primary`, para que la línea destaque.
const _azul = Color(0xFF1565C0);
const _alto = 120.0;

/// Línea del porcentaje de cumplimiento acumulado, un punto por día de meta.
/// El detalle de cada día está en la lista de debajo.
class GraficaCumplimiento extends StatelessWidget {
  const GraficaCumplimiento({super.key, required this.serie});

  /// Al menos dos puntos.
  final List<({DateTime dia, double valor})> serie;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final estilo = TextStyle(fontSize: 11, color: esquema.onSurfaceVariant);
    final inicio = fechaCorta(serie.first.dia);
    final fin = fechaCorta(serie.last.dia);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label:
          'Gráfica de cumplimiento acumulado: '
          '${serie.first.valor.round()} % el $inicio, '
          '${serie.last.valor.round()} % el $fin',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cumplimiento acumulado',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: _alto,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final v in const ['100 %', '50 %', '0 %'])
                      Text(v, style: estilo),
                  ],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CustomPaint(
                    painter: _Linea(
                      [for (final p in serie) p.valor],
                      // Media línea de texto: alinea las guías con sus cifras.
                      margen: MediaQuery.textScalerOf(context).scale(11) * 0.6,
                      guia: esquema.outlineVariant,
                      fondo: Theme.of(context).scaffoldBackgroundColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(inicio, style: estilo),
              Text(fin, style: estilo),
            ],
          ),
        ],
      ),
    );
  }
}

class _Linea extends CustomPainter {
  _Linea(
    this.valores, {
    required this.margen,
    required this.guia,
    required this.fondo,
  });

  final List<double> valores;
  final double margen;
  final Color guia;
  final Color fondo;

  @override
  void paint(Canvas canvas, Size size) {
    final alto = size.height - margen * 2;
    // 6 px a los lados para que el punto final no se corte.
    final ancho = size.width - 12;
    double y(double v) => margen + alto * (1 - v / 100);

    final pincelGuia = Paint()..color = guia;
    for (final v in const [0.0, 50.0, 100.0]) {
      canvas.drawLine(Offset(0, y(v)), Offset(size.width, y(v)), pincelGuia);
    }

    final puntos = [
      for (var i = 0; i < valores.length; i++)
        Offset(6 + ancho * i / (valores.length - 1), y(valores[i])),
    ];
    canvas.drawPath(
      Path()..addPolygon(puntos, false),
      Paint()
        ..color = _azul
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    // Un punto por día solo mientras quepan; si no, únicamente el último.
    for (final p in puntos.length <= 12 ? puntos : [puntos.last]) {
      canvas.drawCircle(p, 6, Paint()..color = fondo);
      canvas.drawCircle(p, 4, Paint()..color = _azul);
    }
  }

  @override
  bool shouldRepaint(_Linea anterior) => true;
}

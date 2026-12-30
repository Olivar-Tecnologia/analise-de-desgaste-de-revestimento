import 'package:material_ui/material_ui.dart';
import '../models/ciclo_revestimento.dart';
import '../models/medicao.dart';
import '../theme/app_theme.dart';

class GraficoDesgaste extends StatelessWidget {
  final CicloRevestimento ciclo;
  final double alturaGrafico;
  final bool exibirTitulo;

  const GraficoDesgaste({
    super.key,
    required this.ciclo,
    this.alturaGrafico = 150.0,
    this.exibirTitulo = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    if (ciclo.medicoes.isEmpty) {
      return SizedBox(
        height: alturaGrafico,
        child: Center(
          child: Text(
            'Nenhuma medição registrada para este revestimento.',
            style: TextStyle(color: colors.textSecondary, fontSize: 12),
          ),
        ),
      );
    }

    final medicao0 = ciclo.medicaoInicial ?? ciclo.medicoes.first;
    final ultimaMedicao = ciclo.ultimaMedicao ?? medicao0;

    final corNovo = colors.isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
    final corAtual = colors.isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
    final corLimite = colors.danger;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (exibirTitulo)
              Text(
                'Perfil de Espessura (mm)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              )
            else
              const SizedBox(),
            Wrap(
              spacing: 12,
              children: [
                _buildLegendaItem('Novo (M0)', corNovo, false, colors),
                _buildLegendaItem('Atual', corAtual, false, colors),
                _buildLegendaItem('Limite Descarte', corLimite, true, colors),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: alturaGrafico,
          width: double.infinity,
          child: CustomPaint(
            painter: _GraficoDesgastePainter(
              ciclo: ciclo,
              medicao0: medicao0,
              ultimaMedicao: ultimaMedicao,
              colors: colors,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: pontosPadrao
              .map(
                (p) => Text(
                  'Ponto $p',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colors.textSecondary,
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _buildLegendaItem(String label, Color color, bool isDashed, AppColors colors) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 10, color: colors.textSecondary),
        ),
      ],
    );
  }
}

class _GraficoDesgastePainter extends CustomPainter {
  final CicloRevestimento ciclo;
  final Medicao medicao0;
  final Medicao ultimaMedicao;
  final AppColors colors;

  _GraficoDesgastePainter({
    required this.ciclo,
    required this.medicao0,
    required this.ultimaMedicao,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // Calcular limites max/min de espessura
    double maxEspessura = 10.0;
    for (final m in ciclo.medicoes) {
      for (final val in m.espessuras.values) {
        if (val > maxEspessura) maxEspessura = val;
      }
    }
    maxEspessura = (maxEspessura * 1.15).ceilToDouble();

    final paddingHorizontal = size.width * 0.1;
    final graphWidth = size.width - (paddingHorizontal * 2);
    final graphHeight = size.height - 20;

    double getX(int index) {
      if (pontosPadrao.length <= 1) return paddingHorizontal;
      return paddingHorizontal + (index / (pontosPadrao.length - 1)) * graphWidth;
    }

    double getY(double valor) {
      final ratio = (valor / maxEspessura).clamp(0.0, 1.0);
      return graphHeight - (ratio * graphHeight) + 10;
    }

    // Grid lines de fundo
    final gridPaint = Paint()
      ..color = colors.graphGrid
      ..strokeWidth = 1;

    for (int i = 0; i <= 4; i++) {
      final y = 10 + (i / 4) * graphHeight;
      canvas.drawLine(Offset(paddingHorizontal, y), Offset(size.width - paddingHorizontal, y), gridPaint);
    }

    // Linha limite de descarte (vermelha pontilhada)
    final limitePaint = Paint()
      ..color = colors.danger.withValues(alpha: 0.85)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final limitePath = Path();
    for (int i = 0; i < pontosPadrao.length; i++) {
      final p = pontosPadrao[i];
      final e0 = medicao0.espessuras[p] ?? 0.0;
      final lim = e0 * (ciclo.margemDescarte / 100.0);
      final x = getX(i);
      final y = getY(lim);

      if (i == 0) {
        limitePath.moveTo(x, y);
      } else {
        limitePath.lineTo(x, y);
      }
    }
    _drawDashedPath(canvas, limitePath, limitePaint);

    final corNovo = colors.isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
    final corAtual = colors.isDark ? const Color(0xFF34D399) : const Color(0xFF059669);

    // Linha M0 (Novo) - Azul
    final novoPaint = Paint()
      ..color = corNovo
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final novoDotPaint = Paint()
      ..color = corNovo
      ..style = PaintingStyle.fill;

    final novoPath = Path();
    for (int i = 0; i < pontosPadrao.length; i++) {
      final p = pontosPadrao[i];
      final e0 = medicao0.espessuras[p] ?? 0.0;
      final x = getX(i);
      final y = getY(e0);

      if (i == 0) {
        novoPath.moveTo(x, y);
      } else {
        novoPath.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3.5, novoDotPaint);
      _drawText(canvas, '${e0.toStringAsFixed(0)}mm', Offset(x, y - 12), corNovo);
    }
    canvas.drawPath(novoPath, novoPaint);

    // Linha Atual - Verde
    if (ciclo.medicoes.length > 1) {
      final atualPaint = Paint()
        ..color = corAtual
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;

      final atualDotPaint = Paint()
        ..color = corAtual
        ..style = PaintingStyle.fill;

      final atualPath = Path();
      for (int i = 0; i < pontosPadrao.length; i++) {
        final p = pontosPadrao[i];
        final eAtual = ultimaMedicao.espessuras[p] ?? 0.0;
        final x = getX(i);
        final y = getY(eAtual);

        if (i == 0) {
          atualPath.moveTo(x, y);
        } else {
          atualPath.lineTo(x, y);
        }
        canvas.drawCircle(Offset(x, y), 4.0, atualDotPaint);
        _drawText(canvas, '${eAtual.toStringAsFixed(0)}mm', Offset(x, y + 6), corAtual);
      }
      canvas.drawPath(atualPath, atualPaint);
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(offset.dx - (textPainter.width / 2), offset.dy),
    );
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    final metrics = path.computeMetrics();

    for (final metric in metrics) {
      double distance = 0.0;
      while (distance < metric.length) {
        final len = (distance + dashWidth < metric.length)
            ? dashWidth
            : metric.length - distance;
        final extract = metric.extractPath(distance, distance + len);
        canvas.drawPath(extract, paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GraficoDesgastePainter oldDelegate) {
    return oldDelegate.ciclo != ciclo || oldDelegate.colors.isDark != colors.isDark;
  }
}

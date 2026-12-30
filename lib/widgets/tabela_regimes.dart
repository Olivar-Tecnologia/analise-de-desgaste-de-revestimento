import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/calculo_resultado.dart';
import '../theme/app_theme.dart';

class TabelaRegimes extends StatelessWidget {
  final Map<double, ProjecaoRegime> projecoes;
  final String? pontoCritico;
  final double? horasRestantes;

  const TabelaRegimes({
    super.key,
    required this.projecoes,
    this.pontoCritico,
    this.horasRestantes,
  });

  @override
  Widget build(BuildContext context) {
    if (projecoes.isEmpty || horasRestantes == null) {
      return const SizedBox.shrink();
    }

    final colors = AppColors.of(context);
    final dateFormat = DateFormat('dd/MM/yyyy');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.innerBoxBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calendar_month, size: 16, color: colors.primaryLight),
              const SizedBox(width: 6),
              Text(
                'Projeção de Troca por Regime Operacional',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: colors.isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
                ),
              ),
            ],
          ),
          if (pontoCritico != null) ...[
            const SizedBox(height: 4),
            Text(
              'Baseado no ponto limitante ($pontoCritico) com ${horasRestantes!.toStringAsFixed(0)}h restantes',
              style: TextStyle(fontSize: 11, color: colors.textSecondary),
            ),
          ],
          const SizedBox(height: 10),
          Table(
            border: TableBorder(
              horizontalInside: BorderSide(color: colors.border, width: 0.8),
            ),
            columnWidths: const {
              0: FlexColumnWidth(1.2),
              1: FlexColumnWidth(1.2),
              2: FlexColumnWidth(1.4),
            },
            children: [
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('Regime',
                        style: TextStyle(fontSize: 11, color: colors.textMuted, fontWeight: FontWeight.w600)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('Dias Restantes',
                        style: TextStyle(fontSize: 11, color: colors.textMuted, fontWeight: FontWeight.w600)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('Data Prevista',
                        style: TextStyle(fontSize: 11, color: colors.textMuted, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              ...regimesOperacionaisPadrao.map((regime) {
                final projecao = projecoes[regime];
                final isPadrao = regime == regimeReferenciaPadrao;

                if (projecao == null) return const TableRow(children: [SizedBox(), SizedBox(), SizedBox()]);

                return TableRow(
                  decoration: isPadrao
                      ? BoxDecoration(
                          color: colors.isDark
                              ? const Color(0xFF1E293B).withValues(alpha: 0.5)
                              : const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(4),
                        )
                      : null,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        labelRegimeOperacional(regime),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isPadrao ? FontWeight.bold : FontWeight.normal,
                          color: isPadrao
                              ? (colors.isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB))
                              : colors.textPrimary,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        '${projecao.diasRestantes.toStringAsFixed(1)} dias',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: projecao.diasRestantes <= 7
                              ? colors.danger
                              : (projecao.diasRestantes <= 15 ? colors.warning : colors.success),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        dateFormat.format(projecao.dataEstimadaTroca),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isPadrao ? FontWeight.bold : FontWeight.w500,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../theme/app_theme.dart';

class CardEquipamento extends StatelessWidget {
  final Equipamento equipamento;
  final List<CicloRevestimento> ciclosAtivos;
  final VoidCallback onInstalarNovo;
  final VoidCallback onAtualizarHorimetro;
  final VoidCallback? onGerarRelatorio;
  final bool podeEditar;

  const CardEquipamento({
    super.key,
    required this.equipamento,
    required this.ciclosAtivos,
    required this.onInstalarNovo,
    required this.onAtualizarHorimetro,
    this.onGerarRelatorio,
    this.podeEditar = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isConico = equipamento.tipo == TipoEquipamento.conico;
    final isMobile = MediaQuery.of(context).size.width < 820;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
        boxShadow: colors.isDark
            ? null
            : [
                BoxShadow(
                  color: colors.shadowColor,
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMobile) ...[
            // Layout Mobile: Título no topo com largura total, botões abaixo em Wrap
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isConico
                        ? (colors.isDark
                              ? const Color(0xFF2563EB).withValues(alpha: 0.2)
                              : const Color(0xFFDBEAFE))
                        : (colors.isDark
                              ? const Color(0xFFEAB308).withValues(alpha: 0.2)
                              : const Color(0xFFFEF3C7)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isConico ? Icons.rotate_right : Icons.view_sidebar,
                    color: isConico
                        ? (colors.isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF1D4ED8))
                        : const Color(0xFFD97706),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        equipamento.nome,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Código: ${equipamento.codigo} · '
                        '${equipamento.tipo == TipoEquipamento.conico ? 'Britador Cônico' : 'Britador de Mandíbula'} · '
                        'Margem padrão: ${equipamento.margemDescartePadrao.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onGerarRelatorio != null)
                  OutlinedButton.icon(
                    onPressed: onGerarRelatorio,
                    icon: Icon(
                      Icons.description,
                      size: 16,
                      color: colors.primaryLight,
                    ),
                    label: const Text('Gerar Relatório (PDF / HTML)'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(color: colors.primary),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (podeEditar)
                  ElevatedButton.icon(
                    onPressed: onInstalarNovo,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Instalar Revestimento'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ] else ...[
            // Layout Desktop: Tudo em linha única
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isConico
                        ? (colors.isDark
                              ? const Color(0xFF2563EB).withValues(alpha: 0.2)
                              : const Color(0xFFDBEAFE))
                        : (colors.isDark
                              ? const Color(0xFFEAB308).withValues(alpha: 0.2)
                              : const Color(0xFFFEF3C7)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isConico ? Icons.rotate_right : Icons.view_sidebar,
                    color: isConico
                        ? (colors.isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF1D4ED8))
                        : const Color(0xFFD97706),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        equipamento.nome,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Código: ${equipamento.codigo} · '
                        '${equipamento.tipo == TipoEquipamento.conico ? 'Britador Cônico' : 'Britador de Mandíbula'} · '
                        'Margem padrão: ${equipamento.margemDescartePadrao.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onGerarRelatorio != null) ...[
                  OutlinedButton.icon(
                    onPressed: onGerarRelatorio,
                    icon: Icon(
                      Icons.description,
                      size: 16,
                      color: colors.primaryLight,
                    ),
                    label: const Text('Gerar Relatório (PDF / HTML)'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.primary,
                      side: BorderSide(color: colors.primary),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (podeEditar)
                  ElevatedButton.icon(
                    onPressed: onInstalarNovo,
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Instalar Revestimento'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),

          // Informações de componentes ativos
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.innerBoxBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Componentes ativos: ${ciclosAtivos.length} de ${equipamento.componentes.length}',
                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Wrap(
                  spacing: 6,
                  children: equipamento.componentes.map((c) {
                    final ativo = ciclosAtivos.any(
                      (ciclo) => ciclo.componenteCodigo == c.codigo,
                    );
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ativo
                            ? (colors.isDark
                                  ? const Color(0xFF065F46)
                                  : const Color(0xFFD1FAE5))
                            : (colors.isDark
                                  ? const Color(0xFF374151)
                                  : const Color(0xFFE2E8F0)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        c.nome,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: ativo
                              ? (colors.isDark
                                    ? const Color(0xFF6EE7B7)
                                    : const Color(0xFF047857))
                              : (colors.isDark
                                    ? const Color(0xFF9CA3AF)
                                    : const Color(0xFF64748B)),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/calculo_resultado.dart';
import '../models/ciclo_revestimento.dart';
import '../models/medicao.dart';
import '../services/calculo_service.dart';
import '../theme/app_theme.dart';
import 'dialog_nova_medicao.dart';
import 'grafico_desgaste.dart';
import 'tabela_regimes.dart';

class CardRevestimento extends StatefulWidget {
  final CicloRevestimento ciclo;
  final VoidCallback onNovaMedicao;
  final Function(String) onRemoverMedicao;
  final VoidCallback onDescartar;
  final VoidCallback onExcluir;

  const CardRevestimento({
    super.key,
    required this.ciclo,
    required this.onNovaMedicao,
    required this.onRemoverMedicao,
    required this.onDescartar,
    required this.onExcluir,
  });

  @override
  State<CardRevestimento> createState() => _CardRevestimentoState();
}

class _CardRevestimentoState extends State<CardRevestimento> {
  bool _mostrarTimeline = false;

  Color _corAlerta(AlertaVidaUtil alerta) {
    switch (alerta) {
      case AlertaVidaUtil.normal:
        return const Color(0xFF10B981); // Verde
      case AlertaVidaUtil.atencao:
        return const Color(0xFFF59E0B); // Amarelo
      case AlertaVidaUtil.critico:
        return const Color(0xFFEF4444); // Vermelho
      case AlertaVidaUtil.vencido:
        return const Color(0xFFDC2626); // Vermelho escuro
    }
  }

  String _textoAlerta(AlertaVidaUtil alerta) {
    switch (alerta) {
      case AlertaVidaUtil.normal:
        return 'Operação Normal';
      case AlertaVidaUtil.atencao:
        return 'Atenção: Desgaste Avançado';
      case AlertaVidaUtil.critico:
        return 'Crítico: Programar Troca';
      case AlertaVidaUtil.vencido:
        return 'Limite Ultrapassado';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final resultado = CalculoService.calcularCiclo(widget.ciclo);
    final dateFormat = DateFormat('dd/MM/yyyy');
    final isAtivo = widget.ciclo.status == StatusCiclo.ativo;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: colors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isAtivo
              ? _corAlerta(resultado.statusAlerta).withValues(alpha: colors.isDark ? 0.35 : 0.6)
              : colors.border,
          width: isAtivo ? 1.2 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabeçalho do Revestimento
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // CPF Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: colors.innerBoxBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'CPF',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: colors.textMuted,
                        ),
                      ),
                      Text(
                        widget.ciclo.cpf,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: colors.isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // Nome do Componente e Status
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            widget.ciclo.componenteNome,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (!isAtivo)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: colors.isDark ? const Color(0xFF374151) : const Color(0xFFE2E8F0),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'DESCARTADO',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: colors.textSecondary,
                                ),
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: _corAlerta(resultado.statusAlerta).withValues(alpha: colors.isDark ? 0.15 : 0.1),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: _corAlerta(resultado.statusAlerta).withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                _textoAlerta(resultado.statusAlerta),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _corAlerta(resultado.statusAlerta),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Instalação: ${dateFormat.format(widget.ciclo.dataInstalacao)} · '
                            '${widget.ciclo.medicoes.length} medições registradas · '
                            'Margem: ${widget.ciclo.margemDescarte.toStringAsFixed(0)}%',
                        style: TextStyle(fontSize: 11, color: colors.textSecondary),
                      ),
                      if ((widget.ciclo.fabricante?.isNotEmpty ?? false) ||
                          (widget.ciclo.perfil?.isNotEmpty ?? false) ||
                          (widget.ciclo.numeroDoc?.isNotEmpty ?? false)) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (widget.ciclo.fabricante?.isNotEmpty ?? false)
                              _buildMetaTag('Fab: ${widget.ciclo.fabricante}', colors),
                            if (widget.ciclo.perfil?.isNotEmpty ?? false)
                              _buildMetaTag('Perfil: ${widget.ciclo.perfil}', colors),
                            if (widget.ciclo.numeroDoc?.isNotEmpty ?? false)
                              _buildMetaTag('Doc SAP: ${widget.ciclo.numeroDoc}', colors),
                            if (widget.ciclo.horimetroInicialTractian != null)
                              _buildMetaTag(
                                'Tractian Ini: ${widget.ciclo.horimetroInicialTractian!.toStringAsFixed(0)}h',
                                colors,
                              ),
                          ],
                        ),
                      ],
                      if (widget.ciclo.observacoes?.trim().isNotEmpty ?? false) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Obs: ${widget.ciclo.observacoes!.trim()}',
                          style: TextStyle(
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Menu de ações
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert, color: colors.textSecondary, size: 20),
                  color: colors.cardSecondaryBg,
                  onSelected: (val) {
                    if (val == 'descartar') widget.onDescartar();
                    if (val == 'excluir') widget.onExcluir();
                  },
                  itemBuilder: (context) => [
                    if (isAtivo)
                      const PopupMenuItem(
                        value: 'descartar',
                        child: Row(
                          children: [
                            Icon(Icons.archive, size: 16, color: Color(0xFFFBBF24)),
                            SizedBox(width: 8),
                            Text('Registrar Descarte / Troca'),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'excluir',
                      child: Row(
                        children: [
                          Icon(Icons.delete, size: 16, color: Color(0xFFF87171)),
                          SizedBox(width: 8),
                          Text('Excluir Revestimento', style: TextStyle(color: Color(0xFFF87171))),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Card Destaque: Ponto Crítico e Horas Restantes
            if (resultado.horasRestantes != null && resultado.pontoCritico != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: _corAlerta(resultado.statusAlerta).withValues(alpha: colors.isDark ? 0.12 : 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _corAlerta(resultado.statusAlerta).withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(
                      resultado.statusAlerta == AlertaVidaUtil.critico || resultado.statusAlerta == AlertaVidaUtil.vencido
                          ? Icons.warning_amber_rounded
                          : Icons.info_outline,
                      color: _corAlerta(resultado.statusAlerta),
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ponto Limitante: ${resultado.pontoCritico} — ${resultado.horasRestantes!.toStringAsFixed(0)}h restantes',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: _corAlerta(resultado.statusAlerta),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${(resultado.horasRestantes! / regimeReferenciaPadrao).toStringAsFixed(1)} dias no regime padrão (18h/dia) · '
                                'Taxa global: ${resultado.resultadoPontoCritico?.taxaGlobal.toStringAsFixed(4) ?? 0} mm/h',
                            style: TextStyle(fontSize: 11, color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Resumo dos Pontos A, B, C, D
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
              decoration: BoxDecoration(
                color: colors.innerBoxBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: pontosPadrao.map((p) {
                  final r = resultado.porPonto[p];
                  if (r == null) return const SizedBox.shrink();
                  final isCritico = p == resultado.pontoCritico;

                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    decoration: BoxDecoration(
                      border: p != pontosPadrao.last
                          ? Border(bottom: BorderSide(color: colors.border, width: 0.8))
                          : null,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 22,
                          child: Text(
                            p,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: corPonto[p],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Novo ${r.espessuraNova.toStringAsFixed(0)}mm · '
                                'Atual ${r.espessuraAtual.toStringAsFixed(1)}mm · '
                                'Taxa ${r.taxaGlobal.toStringAsFixed(4)} mm/h',
                            style: TextStyle(
                              fontSize: 11,
                              color: isCritico ? colors.textPrimary : colors.textSecondary,
                              fontWeight: isCritico ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ),
                        Text(
                          r.horasRestantes != null
                              ? '${r.horasRestantes!.toStringAsFixed(0)}h (${(r.horasRestantes! / regimeReferenciaPadrao).toStringAsFixed(1)}d)'
                              : '—',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isCritico ? _corAlerta(resultado.statusAlerta) : colors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),

            // Gráfico de Desgaste
            GraficoDesgaste(ciclo: widget.ciclo),
            const SizedBox(height: 14),

            // Tabela de Projeções de Troca por Regime
            if (isAtivo && resultado.projecoesRegime.isNotEmpty) ...[
              TabelaRegimes(
                projecoes: resultado.projecoesRegime,
                pontoCritico: resultado.pontoCritico,
                horasRestantes: resultado.horasRestantes,
              ),
              const SizedBox(height: 14),
            ],

            // Botão para exibir Timeline de Medições
            InkWell(
              onTap: () => setState(() => _mostrarTimeline = !_mostrarTimeline),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  children: [
                    Icon(
                      _mostrarTimeline ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Histórico de Medições (${widget.ciclo.medicoes.length})',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),

            if (_mostrarTimeline) ...[
              const SizedBox(height: 8),
              _buildTimelineMedicoes(dateFormat, colors),
            ],

            const SizedBox(height: 12),

            // Botão Principal: Nova Medição Ultrassom
            if (isAtivo)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.onNovaMedicao,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Adicionar Medição Ultrassom (Campo)'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    side: BorderSide(color: colors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaTag(String text, AppColors colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: colors.innerBoxBg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: colors.primaryLight,
        ),
      ),
    );
  }

  Widget _buildTimelineMedicoes(DateFormat dateFormat, AppColors colors) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.innerBoxBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: widget.ciclo.medicoes.asMap().entries.map((entry) {
          final idx = entry.key;
          final m = entry.value;

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.cardBg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: m.tipo == TipoMedicao.inicial
                        ? (colors.isDark ? const Color(0xFF2563EB).withValues(alpha: 0.3) : const Color(0xFFDBEAFE))
                        : (colors.isDark ? const Color(0xFF10B981).withValues(alpha: 0.3) : const Color(0xFFD1FAE5)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'M$idx',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: m.tipo == TipoMedicao.inicial
                          ? (colors.isDark ? Colors.white : const Color(0xFF1D4ED8))
                          : (colors.isDark ? Colors.white : const Color(0xFF047857)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${dateFormat.format(m.data)} · Horímetro: ${m.horimetro.toStringAsFixed(0)}h',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: colors.textPrimary),
                          ),
                          Text(
                            m.tipo.shortLabel,
                            style: TextStyle(fontSize: 10, color: colors.textSecondary),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'A: ${m.espessuras['A']?.toStringAsFixed(1) ?? '—'}mm  |  '
                            'B: ${m.espessuras['B']?.toStringAsFixed(1) ?? '—'}mm  |  '
                            'C: ${m.espessuras['C']?.toStringAsFixed(1) ?? '—'}mm  |  '
                            'D: ${m.espessuras['D']?.toStringAsFixed(1) ?? '—'}mm',
                        style: TextStyle(fontSize: 11, color: colors.textSecondary),
                      ),
                      if (m.observacoes.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Obs: ${m.observacoes}',
                          style: TextStyle(fontSize: 10, fontStyle: FontStyle.italic, color: colors.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.ciclo.medicoes.length > 1 && m.tipo != TipoMedicao.inicial)
                  IconButton(
                    icon: Icon(Icons.close, size: 16, color: colors.textSecondary),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => widget.onRemoverMedicao(m.id),
                    tooltip: 'Remover medição',
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

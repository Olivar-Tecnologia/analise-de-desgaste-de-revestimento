import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../models/registro_troca.dart';
import '../services/historico_trocas_service.dart';
import '../theme/app_theme.dart';
import 'card_revestimento.dart';

class HistoricoTrocasView extends StatefulWidget {
  final List<Equipamento> equipamentos;
  final List<RegistroTroca> registros;
  final List<CicloRevestimento> ciclos;
  final VoidCallback onRegistrarTrocaManual;
  final Function(CicloRevestimento ciclo)? onRegistrarTrocaCiclo;
  final Function(RegistroTroca registro)? onEditarRegistro;
  final Function(String id) onExcluirRegistro;
  final bool podeEditar;

  const HistoricoTrocasView({
    super.key,
    required this.equipamentos,
    required this.registros,
    required this.ciclos,
    required this.onRegistrarTrocaManual,
    this.onRegistrarTrocaCiclo,
    this.onEditarRegistro,
    required this.onExcluirRegistro,
    this.podeEditar = false,
  });

  @override
  State<HistoricoTrocasView> createState() => _HistoricoTrocasViewState();
}

class _HistoricoTrocasViewState extends State<HistoricoTrocasView> {
  String _equipFiltro = 'TODOS';
  String _pecaFiltro = 'TODAS';
  String _fabFiltro = 'TODOS';
  int? _anoFiltro;
  RegistroTroca? _barraSelecionada;

  final NumberFormat _nfInt = NumberFormat('#,##0', 'pt_BR');
  final NumberFormat _nfDec = NumberFormat('#,##0.0', 'pt_BR');
  final DateFormat _df = DateFormat('dd/MM/yyyy');
  final DateFormat _dfCurto = DateFormat('MM/yy');

  List<String> get _pecasDisponiveis {
    if (_equipFiltro == 'TODOS') {
      final set = <String>{};
      for (final eq in widget.equipamentos) {
        for (final c in eq.componentes) {
          set.add(c.nome);
        }
      }
      return set.toList();
    }
    final eq = widget.equipamentos.firstWhere(
      (e) => e.id == _equipFiltro,
      orElse: () => widget.equipamentos.first,
    );
    return eq.componentes.map((c) => c.nome).toList();
  }

  List<String> get _fabricantesDisponiveis {
    final combinados =
        HistoricoTrocasService.combinarComCiclosAtivos(widget.registros, widget.ciclos);
    final set = <String>{};
    for (final r in combinados) {
      if (!r.isSubstituido && !r.isEmUso) continue;
      if (_equipFiltro != 'TODOS' && r.equipamentoId != _equipFiltro) continue;
      if (_pecaFiltro != 'TODAS' && r.componenteNome != _pecaFiltro) continue;
      set.add(HistoricoTrocasService.normalizarFabricante(r.fabricante));
    }
    final list = set.toList()..sort();
    return list;
  }

  Color _corDesempenho(DesempenhoTroca d, AppColors colors) {
    switch (d) {
      case DesempenhoTroca.acima:
        return colors.success;
      case DesempenhoTroca.naMedia:
        return colors.primaryLight;
      case DesempenhoTroca.abaixo:
        return colors.danger;
      case DesempenhoTroca.foraDaMedia:
        return colors.warning;
      case DesempenhoTroca.emUso:
        return colors.success;
      case DesempenhoTroca.semReferencia:
        return colors.textMuted;
    }
  }

  String _textoDesempenho(DesempenhoTroca d, double horas, double media) {
    if (d == DesempenhoTroca.emUso) {
      return 'EM USO';
    }
    if (d == DesempenhoTroca.foraDaMedia) {
      return '> 1000h (Fora da média)';
    }
    if (d == DesempenhoTroca.semReferencia || media <= 0) return 'Sem ref.';
    final pct = HistoricoTrocasService.variacaoPercentual(horas, media);
    final sinal = pct >= 0 ? '+' : '';
    final pctStr = '$sinal${pct.toStringAsFixed(1).replaceAll('.', ',')}%';
    switch (d) {
      case DesempenhoTroca.acima:
        return 'Acima ($pctStr)';
      case DesempenhoTroca.naMedia:
        return 'Na Média ($pctStr)';
      case DesempenhoTroca.abaixo:
        return 'Abaixo ($pctStr)';
      case DesempenhoTroca.foraDaMedia:
        return '> 1000h (Fora da média)';
      case DesempenhoTroca.emUso:
        return 'EM USO';
      case DesempenhoTroca.semReferencia:
        return '—';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final largura = MediaQuery.of(context).size.width;
    final isWide = largura >= 1080;

    final pecas = _pecasDisponiveis;
    if (_pecaFiltro != 'TODAS' && !pecas.contains(_pecaFiltro)) {
      _pecaFiltro = 'TODAS';
    }
    final fabs = _fabricantesDisponiveis;
    if (_fabFiltro != 'TODOS' && !fabs.contains(_fabFiltro)) {
      _fabFiltro = 'TODOS';
    }

    final analise = HistoricoTrocasService.analisar(
      todosRegistros: widget.registros,
      ciclosAtivos: widget.ciclos,
      equipamentoId: _equipFiltro,
      componenteNome: _pecaFiltro,
      fabricante: _fabFiltro,
      anoFiltro: _anoFiltro,
    );

    if (_anoFiltro != null &&
        !analise.evolucaoAnual.any((a) => a.ano == _anoFiltro)) {
      _anoFiltro = null;
    }

    if (_barraSelecionada != null &&
        !analise.registrosCronologicos.any((r) => r.id == _barraSelecionada!.id)) {
      _barraSelecionada = null;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Cabeçalho
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Histórico de Trocas & Evolução Anual',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Base padrão: Horímetro Tractian LOA · Apenas Substituídos (≤ 1.000h) · Referência: Média (±5%)',
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
            if (widget.podeEditar)
              ElevatedButton.icon(
                onPressed: widget.onRegistrarTrocaManual,
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Registrar Troca Manual'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: colors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),

        // 2. Filtros (Britador, Peça/Lado e Fornecedor)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.cardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildLinhaFiltro(
                titulo: 'Britador:',
                colors: colors,
                chips: [
                  _buildChipFiltro(
                    label: 'Todos',
                    selected: _equipFiltro == 'TODOS',
                    colors: colors,
                    onTap: () => setState(() {
                      _equipFiltro = 'TODOS';
                      _pecaFiltro = 'TODAS';
                    }),
                  ),
                  ...widget.equipamentos.map((e) => _buildChipFiltro(
                        label: e.id,
                        selected: _equipFiltro == e.id,
                        colors: colors,
                        onTap: () => setState(() {
                          _equipFiltro = e.id;
                          _pecaFiltro = 'TODAS';
                        }),
                      )),
                ],
              ),
              const SizedBox(height: 8),
              _buildLinhaFiltro(
                titulo: 'Peça / Lado:',
                colors: colors,
                chips: [
                  _buildChipFiltro(
                    label: 'Todas',
                    selected: _pecaFiltro == 'TODAS',
                    colors: colors,
                    onTap: () => setState(() => _pecaFiltro = 'TODAS'),
                  ),
                  ...pecas.map((p) => _buildChipFiltro(
                        label: p,
                        selected: _pecaFiltro == p,
                        colors: colors,
                        onTap: () => setState(() => _pecaFiltro = p),
                      )),
                ],
              ),
              const SizedBox(height: 8),
              _buildLinhaFiltro(
                titulo: 'Fornecedor:',
                colors: colors,
                chips: [
                  _buildChipFiltro(
                    label: 'Todos',
                    selected: _fabFiltro == 'TODOS',
                    colors: colors,
                    onTap: () => setState(() => _fabFiltro = 'TODOS'),
                  ),
                  ...fabs.map((f) => _buildChipFiltro(
                        label: f,
                        selected: _fabFiltro == f,
                        colors: colors,
                        onTap: () => setState(() {
                          _fabFiltro = _fabFiltro == f ? 'TODOS' : f;
                        }),
                      )),
                ],
              ),
              if (analise.evolucaoAnual.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildLinhaFiltro(
                  titulo: 'Ano:',
                  colors: colors,
                  chips: [
                    _buildChipFiltro(
                      label: 'Todos',
                      selected: _anoFiltro == null,
                      colors: colors,
                      onTap: () => setState(() => _anoFiltro = null),
                    ),
                    ...analise.evolucaoAnual.map((a) => _buildChipFiltro(
                          label: '${a.ano}',
                          selected: _anoFiltro == a.ano,
                          colors: colors,
                          onTap: () => setState(() {
                            _anoFiltro = _anoFiltro == a.ano ? null : a.ano;
                          }),
                        )),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 3. KPIs de Desempenho
        _buildKpisGrid(analise, isWide, largura, colors),
        const SizedBox(height: 14),

        // 4. Gráficos em Barras
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: _buildCardGraficoEvolucaoAnual(analise, colors)),
              const SizedBox(width: 14),
              Expanded(flex: 7, child: _buildCardGraficoCronologico(analise, colors)),
            ],
          )
        else ...[
          _buildCardGraficoEvolucaoAnual(analise, colors),
          const SizedBox(height: 14),
          _buildCardGraficoCronologico(analise, colors),
        ],
        const SizedBox(height: 14),

        // 5. Tabela Detalhada (Espelho da Planilha Excel)
        _buildTabelaHistorico(analise, colors),
      ],
    );
  }

  Widget _buildLinhaFiltro({
    required String titulo,
    required List<Widget> chips,
    required AppColors colors,
  }) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 6,
      children: [
        SizedBox(
          width: 82,
          child: Text(
            titulo,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: colors.textSecondary,
            ),
          ),
        ),
        ...chips,
      ],
    );
  }

  Widget _buildChipFiltro({
    required String label,
    required bool selected,
    required AppColors colors,
    required VoidCallback onTap,
  }) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      selectedColor: colors.primarySurface,
      backgroundColor: colors.cardSecondaryBg,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
        color: selected ? colors.primaryLight : colors.textSecondary,
      ),
      side: BorderSide(
        color: selected ? colors.primary : colors.border,
      ),
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildKpisGrid(
    AnaliseHistoricoTrocas analise,
    bool isWide,
    double largura,
    AppColors colors,
  ) {
    final ultima = analise.ultimaTroca;
    final corUltima = _corDesempenho(analise.desempenhoUltimaTroca, colors);
    final badgeUltima = ultima != null
        ? _textoDesempenho(
            analise.desempenhoUltimaTroca,
            ultima.horasBase,
            analise.mediaReferencia,
          )
        : '—';

    ResumoAnual? anoAlvo;
    ResumoAnual? anoBaseComp;
    if (analise.evolucaoAnual.isNotEmpty) {
      if (_anoFiltro != null) {
        final idx = analise.evolucaoAnual.indexWhere((a) => a.ano == _anoFiltro);
        if (idx >= 0) {
          anoAlvo = analise.evolucaoAnual[idx];
          if (idx > 0) anoBaseComp = analise.evolucaoAnual[idx - 1];
        }
      } else {
        anoAlvo = analise.evolucaoAnual.last;
        if (analise.evolucaoAnual.length >= 2) {
          anoBaseComp = analise.evolucaoAnual[analise.evolucaoAnual.length - 2];
        }
      }
    }

    String evolucaoValor = '—';
    String evolucaoSub = 'Sem dados suficientes';
    Color evolucaoCor = colors.textSecondary;
    IconData evolucaoIcone = Icons.trending_flat;

    if (anoAlvo != null && anoAlvo.variacaoPercentualAnterior != null && anoBaseComp != null) {
      final pct = anoAlvo.variacaoPercentualAnterior!;
      final positivo = pct >= 0;
      final sinal = positivo ? '+' : '';
      evolucaoValor = '$sinal${pct.toStringAsFixed(1).replaceAll('.', ',')}%';
      evolucaoSub =
          '${anoAlvo.ano} (${_nfInt.format(anoAlvo.mediaHoras.round())}h) vs ${anoBaseComp.ano} (${_nfInt.format(anoBaseComp.mediaHoras.round())}h)';
      evolucaoCor = positivo ? colors.success : colors.danger;
      evolucaoIcone = positivo ? Icons.trending_up : Icons.trending_down;
    } else if (anoAlvo != null) {
      evolucaoValor = '${_nfInt.format(anoAlvo.mediaHoras.round())} h';
      evolucaoSub = 'Ano ${anoAlvo.ano} (${anoAlvo.quantidade} trocas) · sem ano anterior';
      evolucaoCor = colors.primaryLight;
    }

    final cards = [
      _buildKpiCard(
        colors: colors,
        titulo: 'MÉDIA HISTÓRICA (TRACTIAN)',
        valor: '${_nfInt.format(analise.mediaFiltrada.round())} h',
        subtitulo:
            'Ref. Conjunto: ${_nfInt.format(analise.mediaReferencia.round())} h (exclui > 1.000h)',
        icone: Icons.query_stats,
        corIcone: colors.primaryLight,
      ),
      _buildKpiCard(
        colors: colors,
        titulo: 'ÚLTIMA TROCA VS. MÉDIA (±5%)',
        valor: ultima != null ? '${_nfInt.format(ultima.horasBase.round())} h' : '—',
        subtitulo: ultima != null
            ? '${ultima.equipamentoId} · ${ultima.componenteNome} · ${HistoricoTrocasService.normalizarFabricante(ultima.fabricante)} (${_df.format(ultima.dataReferencia)})'
            : 'Nenhuma troca válida',
        icone: Icons.compare_arrows,
        corIcone: corUltima,
        valorCor: corUltima,
        badgeTexto: ultima != null ? badgeUltima : null,
        badgeCor: corUltima,
      ),
      _buildKpiCard(
        colors: colors,
        titulo: 'EVOLUÇÃO ANUAL (MÉDIA)',
        valor: evolucaoValor,
        subtitulo: evolucaoSub,
        icone: evolucaoIcone,
        corIcone: evolucaoCor,
        valorCor: evolucaoCor,
      ),
      _buildKpiCard(
        colors: colors,
        titulo: 'SUBSTITUIÇÕES & TONELAGEM',
        valor: '${analise.registrosTabela.length} trocas',
        subtitulo: analise.mediaTonRom > 0
            ? 'Média ROM: ${_nfInt.format(analise.mediaTonRom.round())} t'
            : 'Sem registro de ROM',
        icone: Icons.inventory_2_outlined,
        corIcone: colors.success,
      ),
    ];

    if (isWide) {
      return Row(
        children: cards
            .map((c) => Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: c,
                  ),
                ))
            .toList(),
      );
    }

    if (largura >= 640) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 8),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 8),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return Column(
      children: cards
          .map((c) => Padding(padding: const EdgeInsets.only(bottom: 8), child: c))
          .toList(),
    );
  }

  Widget _buildKpiCard({
    required AppColors colors,
    required String titulo,
    required String valor,
    required String subtitulo,
    required IconData icone,
    required Color corIcone,
    Color? valorCor,
    String? badgeTexto,
    Color? badgeCor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.4,
                    color: colors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icone, size: 17, color: corIcone),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                valor,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: valorCor ?? colors.textPrimary,
                ),
              ),
              if (badgeTexto != null && badgeCor != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: badgeCor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: badgeCor.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      badgeTexto,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: badgeCor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Text(
            subtitulo,
            style: TextStyle(fontSize: 11, color: colors.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  /// Gráfico 1 (Opção 1): Evolução Anual da Vida Útil Média (2024, 2025, 2026...)
  Widget _buildCardGraficoEvolucaoAnual(
      AnaliseHistoricoTrocas analise, AppColors colors) {
    final anos = analise.evolucaoAnual;
    final mediaGeralAnual = anos.isNotEmpty
        ? HistoricoTrocasService.calcularMedia(
            analise.registrosCronologicos.isNotEmpty && _anoFiltro == null
                ? analise.registrosCronologicos.map((r) => r.horasBase).toList()
                : anos.map((a) => a.mediaHoras).toList(),
          )
        : 0.0;
    final double refLinha = analise.mediaReferencia > 0
        ? analise.mediaReferencia
        : mediaGeralAnual;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Evolução Anual da Vida Útil Média',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (_anoFiltro != null)
                TextButton(
                  onPressed: () => setState(() => _anoFiltro = null),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Limpar ano', style: TextStyle(fontSize: 11)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _legendaItem(const Color(0xFF3B82F6), 'Média do Ano (h)', colors),
              _legendaItem(const Color(0xFF10B981),
                  'Média Geral (${_nfInt.format(refLinha.round())}h)', colors),
            ],
          ),
          const SizedBox(height: 12),
          if (anos.isEmpty)
            SizedBox(
              height: 220,
              child: Center(
                child: Text(
                  'Sem substituições válidas (≤ 1.000h) para este filtro.',
                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final double largura = math.max(constraints.maxWidth, anos.length * 95.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: GestureDetector(
                    onTapUp: (details) {
                      const double leftPad = 42.0;
                      const double rightPad = 14.0;
                      final double chartW = largura - leftPad - rightPad;
                      final double dx = details.localPosition.dx - leftPad;
                      if (dx >= 0 && dx <= chartW) {
                        final idx = (dx / (chartW / anos.length)).floor();
                        if (idx >= 0 && idx < anos.length) {
                          final anoClicado = anos[idx].ano;
                          setState(() {
                            _anoFiltro = _anoFiltro == anoClicado ? null : anoClicado;
                          });
                        }
                      }
                    },
                    child: SizedBox(
                      width: largura,
                      height: 230,
                      child: CustomPaint(
                        painter: _EvolucaoAnualBarChartPainter(
                          anos: anos,
                          mediaGeral: refLinha,
                          anoSelecionado: _anoFiltro,
                          isDark: colors.isDark,
                          textColor: colors.textSecondary,
                          gridColor: colors.border,
                          corPositiva: colors.success,
                          corNegativa: colors.danger,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          if (anos.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Dica: clique em um ano no gráfico para filtrar a tabela e o histórico ao lado.',
              style: TextStyle(fontSize: 10.5, color: colors.textMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCardGraficoCronologico(
      AnaliseHistoricoTrocas analise, AppColors colors) {
    final lista = analise.registrosCronologicos;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Histórico das Trocas vs. Média (±5%)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${lista.length} registro(s) ≤ 1.000h',
                style: TextStyle(fontSize: 11, color: colors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _legendaItem(colors.success, 'Acima (> +5%)', colors),
              _legendaItem(colors.primaryLight, 'Na Média (±5%)', colors),
              _legendaItem(colors.danger, 'Abaixo (< -5%)', colors),
            ],
          ),
          const SizedBox(height: 12),
          if (lista.isEmpty)
            SizedBox(
              height: 220,
              child: Center(
                child: Text(
                  'Nenhuma troca válida (≤ 1.000h) para este filtro.',
                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                const double barSlotWidth = 48.0;
                final double largura = math.max(
                  constraints.maxWidth,
                  lista.length * barSlotWidth + 40.0,
                );
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: lista.length * barSlotWidth > constraints.maxWidth,
                  child: GestureDetector(
                    onTapUp: (details) {
                      const double leftPad = 38.0;
                      const double rightPad = 14.0;
                      final double chartW = largura - leftPad - rightPad;
                      final double dx = details.localPosition.dx - leftPad;
                      if (dx >= 0 && dx <= chartW) {
                        final idx = (dx / (chartW / lista.length)).floor();
                        if (idx >= 0 && idx < lista.length) {
                          setState(() {
                            _barraSelecionada = lista[idx];
                          });
                        }
                      }
                    },
                    child: SizedBox(
                      width: largura,
                      height: 230,
                      child: CustomPaint(
                        painter: _CronologicoBarChartPainter(
                          registros: lista,
                          mediaRef: analise.mediaReferencia,
                          selecionadoId: _barraSelecionada?.id,
                          dfCurto: _dfCurto,
                          isDark: colors.isDark,
                          textColor: colors.textSecondary,
                          gridColor: colors.border,
                          corAcima: colors.success,
                          corNaMedia: colors.primaryLight,
                          corAbaixo: colors.danger,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          if (_barraSelecionada != null) ...[
            const SizedBox(height: 8),
            _buildDetalheBarraSelecionada(_barraSelecionada!, analise.mediaReferencia, colors),
          ] else if (lista.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Dica: clique em qualquer barra para inspecionar os detalhes daquela troca.',
              style: TextStyle(fontSize: 10.5, color: colors.textMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetalheBarraSelecionada(
    RegistroTroca r,
    double mediaRef,
    AppColors colors,
  ) {
    final des = HistoricoTrocasService.avaliarRegistro(r, mediaRef);
    final cor = _corDesempenho(des, colors);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.innerBoxBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  '${r.equipamentoId} · ${r.componenteNome}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  'Fab: ${HistoricoTrocasService.normalizarFabricante(r.fabricante)}',
                  style: TextStyle(fontSize: 11.5, color: colors.textSecondary),
                ),
                Text(
                  r.isEmUso ? 'Status: Em uso' : 'Saída: ${_df.format(r.dataReferencia)}',
                  style: TextStyle(fontSize: 11.5, color: colors.textSecondary),
                ),
                Text(
                  'Tractian: ${_nfInt.format(r.horasBase.round())}h',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: cor),
                ),
                if (r.horasTrabalhadasProd != null)
                  Text(
                    'Prod: ${_nfDec.format(r.horasTrabalhadasProd)}h',
                    style: TextStyle(fontSize: 11.5, color: colors.textSecondary),
                  ),
                if (r.tonRomProcessada != null)
                  Text(
                    'ROM: ${_nfInt.format(r.tonRomProcessada!.round())} t',
                    style: TextStyle(fontSize: 11.5, color: colors.textSecondary),
                  ),
                Text(
                  _textoDesempenho(des, r.horasBase, mediaRef),
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: cor),
                ),
                if (r.observacoes.isNotEmpty)
                  Text(
                    'Obs: ${r.observacoes}',
                    style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: colors.textMuted),
                  ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 16, color: colors.textSecondary),
            onPressed: () => setState(() => _barraSelecionada = null),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabelaHistorico(AnaliseHistoricoTrocas analise, AppColors colors) {
    final rows = analise.registrosTabela;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Tabela de Trocas Realizadas (${rows.length})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                'Horímetro Tractian LOA + Horímetro Prod (inclui > 1.000h apenas para consulta)',
                style: TextStyle(fontSize: 11, color: colors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Nenhum registro de troca substituída para os filtros aplicados.',
                  style: TextStyle(fontSize: 13, color: colors.textSecondary),
                ),
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 38,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 52,
                columnSpacing: 14,
                horizontalMargin: 10,
                headingRowColor: WidgetStateProperty.all(colors.innerBoxBg),
                border: TableBorder.all(color: colors.border, width: 0.7),
                headingTextStyle: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: colors.textSecondary,
                ),
                dataTextStyle: TextStyle(
                  fontSize: 11.5,
                  color: colors.textPrimary,
                ),
                columns: const [
                  DataColumn(label: Text('Equip.')),
                  DataColumn(label: Text('Peça / Lado')),
                  DataColumn(label: Text('Nº Doc')),
                  DataColumn(label: Text('Entrada')),
                  DataColumn(label: Text('Saída')),
                  DataColumn(label: Text('Tractian Ini/Fim')),
                  DataColumn(label: Text('Horas Tractian'), numeric: true),
                  DataColumn(label: Text('Prod Ini/Fim')),
                  DataColumn(label: Text('Horas Prod'), numeric: true),
                  DataColumn(label: Text('Dias'), numeric: true),
                  DataColumn(label: Text('Ton ROM (t)'), numeric: true),
                  DataColumn(label: Text('Ton/h'), numeric: true),
                  DataColumn(label: Text('Perfil')),
                  DataColumn(label: Text('Fabricante')),
                  DataColumn(label: Text('Vs. Média (±5%)')),
                  DataColumn(label: Text('Observações')),
                  DataColumn(label: Text('Ações')),
                ],
                rows: rows.map((r) {
                  final des = HistoricoTrocasService.avaliarRegistro(
                    r,
                    analise.mediaReferencia,
                  );
                  final cor = _corDesempenho(des, colors);
                  final txtDes = _textoDesempenho(
                    des,
                    r.horasBase,
                    analise.mediaReferencia,
                  );

                  final tractIniFim = r.isEmUso
                      ? (r.horimetroInicialTractian != null
                          ? '${_nfInt.format(r.horimetroInicialTractian!.round())} → —'
                          : '—')
                      : ((r.horimetroInicialTractian != null &&
                              r.horimetroFinalTractian != null)
                          ? '${_nfInt.format(r.horimetroInicialTractian!.round())} → ${_nfInt.format(r.horimetroFinalTractian!.round())}'
                          : '—');

                  final prodIniFim = r.isEmUso
                      ? (r.horimetroInicialProd != null
                          ? '${_nfDec.format(r.horimetroInicialProd!)} → —'
                          : '—')
                      : ((r.horimetroInicialProd != null && r.horimetroFinalProd != null)
                          ? '${_nfDec.format(r.horimetroInicialProd!)} → ${_nfDec.format(r.horimetroFinalProd!)}'
                          : '—');

                  final int diasExibir = r.isEmUso
                      ? DateTime.now().difference(r.dataEntrada).inDays.clamp(0, 99999)
                      : r.diasEmOperacao;

                  final cicloVinculado = r.cpfCiclo != null
                      ? widget.ciclos.where((c) => c.cpf == r.cpfCiclo).firstOrNull
                      : null;

                  final bool registroPersistido =
                      widget.registros.any((reg) => reg.id == r.id);

                  return DataRow(
                    cells: [
                      DataCell(Text(r.equipamentoId,
                          style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text(r.componenteNome)),
                      DataCell(Text(r.numeroDoc.isNotEmpty ? r.numeroDoc : '—')),
                      DataCell(Text(_df.format(r.dataEntrada))),
                      DataCell(
                        r.isEmUso
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colors.success.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'Em uso',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: colors.success,
                                  ),
                                ),
                              )
                            : Text(_df.format(r.dataReferencia)),
                      ),
                      DataCell(Text(tractIniFim,
                          style: TextStyle(fontSize: 11, color: colors.textSecondary))),
                      DataCell(Text(
                        r.horasTrabalhadasTractian != null
                            ? '${_nfInt.format(r.horasTrabalhadasTractian!.round())} h'
                            : '—',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: r.isOutlierAcima1000 ? colors.warning : colors.primaryLight,
                        ),
                      )),
                      DataCell(Text(prodIniFim,
                          style: TextStyle(fontSize: 11, color: colors.textSecondary))),
                      DataCell(Text(
                        r.horasTrabalhadasProd != null
                            ? '${_nfDec.format(r.horasTrabalhadasProd!)} h'
                            : '—',
                        style: TextStyle(
                          color: (r.horasTrabalhadasProd ?? 0) > 1000
                              ? colors.warning
                              : colors.textPrimary,
                        ),
                      )),
                      DataCell(Text('$diasExibir d')),
                      DataCell(Text(
                        r.tonRomProcessada != null
                            ? _nfInt.format(r.tonRomProcessada!.round())
                            : '—',
                      )),
                      DataCell(Text(
                        r.tonPorHora != null ? _nfDec.format(r.tonPorHora!) : '—',
                      )),
                      DataCell(Text(r.perfil.isNotEmpty ? r.perfil : '—')),
                      DataCell(Text(
                        HistoricoTrocasService.normalizarFabricante(r.fabricante),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      )),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: cor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: cor.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            txtDes,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: cor,
                            ),
                          ),
                        ),
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 220),
                          child: Text(
                            r.observacoes.isNotEmpty ? r.observacoes : '—',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                            style: TextStyle(fontSize: 11, color: colors.textSecondary),
                          ),
                        ),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.podeEditar && widget.onEditarRegistro != null)
                              IconButton(
                                icon: Icon(Icons.edit_outlined, size: 17, color: colors.textSecondary),
                                tooltip: 'Editar registro',
                                onPressed: () => widget.onEditarRegistro!(r),
                              ),
                            if (widget.podeEditar &&
                                r.isEmUso &&
                                cicloVinculado != null &&
                                widget.onRegistrarTrocaCiclo != null)
                              IconButton(
                                icon: Icon(Icons.swap_horiz, size: 17, color: colors.warning),
                                tooltip: 'Registrar troca / descarte (CPF ${cicloVinculado.cpf})',
                                onPressed: () => widget.onRegistrarTrocaCiclo!(cicloVinculado),
                              ),
                            if (cicloVinculado != null)
                              IconButton(
                                icon: Icon(Icons.timeline, size: 17, color: colors.primaryLight),
                                tooltip: 'Ver medições de ultrassom (CPF ${cicloVinculado.cpf})',
                                onPressed: () => _abrirDetalhesUltrassom(cicloVinculado),
                              ),
                            if (widget.podeEditar && registroPersistido)
                              IconButton(
                                icon: Icon(Icons.delete_outline, size: 17, color: colors.danger),
                                tooltip: 'Excluir registro do histórico',
                                onPressed: () => _confirmarExclusao(r),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  void _abrirDetalhesUltrassom(CicloRevestimento ciclo) {
    final colors = AppColors.of(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.cardSecondaryBg,
        title: Text('Detalhes do Ultrassom — CPF ${ciclo.cpf}'),
        content: SizedBox(
          width: 680,
          child: SingleChildScrollView(
            child: CardRevestimento(
              ciclo: ciclo,
              onNovaMedicao: () {},
              onRemoverMedicao: (_) {},
              onDescartar: () {},
              onExcluir: () {},
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarExclusao(RegistroTroca r) async {
    final colors = AppColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.cardSecondaryBg,
        title: const Text('Confirmar Exclusão'),
        content: Text(
          'Excluir do histórico o registro de ${r.componenteNome} (${r.equipamentoId} · ${_df.format(r.dataReferencia)})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancelar', style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: colors.danger),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) {
      widget.onExcluirRegistro(r.id);
    }
  }

  Widget _legendaItem(Color cor, String texto, AppColors colors) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 4),
        Text(texto, style: TextStyle(fontSize: 10.5, color: colors.textSecondary)),
      ],
    );
  }
}

/// Painter do Gráfico 1 (Opção 1): Evolução Anual da Vida Útil Média com Selo de Evolução (%)
class _EvolucaoAnualBarChartPainter extends CustomPainter {
  final List<ResumoAnual> anos;
  final double mediaGeral;
  final int? anoSelecionado;
  final bool isDark;
  final Color textColor;
  final Color gridColor;
  final Color corPositiva;
  final Color corNegativa;

  _EvolucaoAnualBarChartPainter({
    required this.anos,
    required this.mediaGeral,
    required this.anoSelecionado,
    required this.isDark,
    required this.textColor,
    required this.gridColor,
    required this.corPositiva,
    required this.corNegativa,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPad = 42.0;
    const double rightPad = 14.0;
    const double topPad = 36.0; // espaço extra para badge de variação + valor
    const double bottomPad = 40.0;

    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;
    if (chartW <= 0 || chartH <= 0 || anos.isEmpty) return;

    double maxY = mediaGeral;
    for (final a in anos) {
      if (a.mediaHoras > maxY) maxY = a.mediaHoras;
    }
    maxY = maxY > 0 ? maxY * 1.18 : 100.0;

    double yPos(double v) => topPad + chartH - (v / maxY) * chartH;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;

    for (int i = 0; i <= 4; i++) {
      final val = (maxY / 4) * i;
      final y = yPos(val);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: val.toStringAsFixed(0),
          style: TextStyle(fontSize: 9.5, color: textColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 5, y - tp.height / 2));
    }

    final slotW = chartW / anos.length;
    final barW = math.min(44.0, slotW * 0.52).clamp(20.0, 44.0);

    for (int i = 0; i < anos.length; i++) {
      final a = anos[i];
      final cx = leftPad + slotW * i + slotW / 2;
      final isDimmed = anoSelecionado != null && anoSelecionado != a.ano;
      final alpha = isDimmed ? 0.35 : 1.0;

      final yTop = yPos(a.mediaHoras);
      final barColor = const Color(0xFF3B82F6).withValues(alpha: alpha);

      final rect = RRect.fromRectAndCorners(
        Rect.fromLTRB(cx - barW / 2, yTop, cx + barW / 2, topPad + chartH),
        topLeft: const Radius.circular(5),
        topRight: const Radius.circular(5),
      );
      canvas.drawRRect(rect, Paint()..color = barColor);

      if (anoSelecionado == a.ano) {
        canvas.drawRRect(
          rect,
          Paint()
            ..color = isDark ? Colors.white : const Color(0xFF1D4ED8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }

      // Valor médio no topo da barra
      final valTp = TextPainter(
        text: TextSpan(
          text: '${a.mediaHoras.round()}h',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: (isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8))
                .withValues(alpha: alpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      valTp.paint(canvas, Offset(cx - valTp.width / 2, yTop - 15));

      // Badge de evolução (% vs ano anterior) acima do valor
      if (a.variacaoPercentualAnterior != null) {
        final pct = a.variacaoPercentualAnterior!;
        final positivo = pct >= 0;
        final corBadge = (positivo ? corPositiva : corNegativa).withValues(alpha: alpha);
        final sinal = positivo ? '+' : '';
        final badgeTxt = '$sinal${pct.round()}%';

        final badgeTp = TextPainter(
          text: TextSpan(
            text: badgeTxt,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              color: corBadge,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final pillRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, yTop - 25),
            width: badgeTp.width + 10,
            height: 15,
          ),
          const Radius.circular(4),
        );
        canvas.drawRRect(
          pillRect,
          Paint()..color = corBadge.withValues(alpha: 0.14 * alpha),
        );
        badgeTp.paint(
          canvas,
          Offset(cx - badgeTp.width / 2, yTop - 25 - badgeTp.height / 2),
        );
      }

      // Rótulo do Ano + quantidade (n=...)
      final anoTp = TextPainter(
        text: TextSpan(
          text: '${a.ano}\n(n=${a.quantidade})',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: anoSelecionado == a.ano ? FontWeight.bold : FontWeight.w600,
            color: textColor.withValues(alpha: alpha),
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotW + 8);
      anoTp.paint(canvas, Offset(cx - anoTp.width / 2, topPad + chartH + 5));
    }

    // Linha horizontal tracejada da Média Geral
    if (mediaGeral > 0) {
      final yRef = yPos(mediaGeral);
      final refPaint = Paint()
        ..color = const Color(0xFF10B981)
        ..strokeWidth = 1.6;
      const double dash = 5.0;
      const double space = 3.0;
      double x = leftPad;
      while (x < size.width - rightPad) {
        final endX = math.min(x + dash, size.width - rightPad);
        canvas.drawLine(Offset(x, yRef), Offset(endX, yRef), refPaint);
        x += dash + space;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _EvolucaoAnualBarChartPainter oldDelegate) => true;
}

/// Painter do Gráfico 2: Histórico Cronológico vs Média (±5%)
class _CronologicoBarChartPainter extends CustomPainter {
  final List<RegistroTroca> registros;
  final double mediaRef;
  final String? selecionadoId;
  final DateFormat dfCurto;
  final bool isDark;
  final Color textColor;
  final Color gridColor;
  final Color corAcima;
  final Color corNaMedia;
  final Color corAbaixo;

  _CronologicoBarChartPainter({
    required this.registros,
    required this.mediaRef,
    required this.selecionadoId,
    required this.dfCurto,
    required this.isDark,
    required this.textColor,
    required this.gridColor,
    required this.corAcima,
    required this.corNaMedia,
    required this.corAbaixo,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPad = 38.0;
    const double rightPad = 14.0;
    const double topPad = 24.0;
    const double bottomPad = 40.0;

    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;
    if (chartW <= 0 || chartH <= 0 || registros.isEmpty) return;

    double maxY = mediaRef * 1.1;
    for (final r in registros) {
      if (r.horasBase > maxY) maxY = r.horasBase;
    }
    maxY = maxY > 0 ? maxY * 1.15 : 100.0;

    double yPos(double v) => topPad + chartH - (v / maxY) * chartH;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;

    for (int i = 0; i <= 4; i++) {
      final val = (maxY / 4) * i;
      final y = yPos(val);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width - rightPad, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: val.toStringAsFixed(0),
          style: TextStyle(fontSize: 9.5, color: textColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 4, y - tp.height / 2));
    }

    // Faixa de tolerância ±5% ao redor da média
    if (mediaRef > 0) {
      final ySup = yPos(mediaRef * 1.05);
      final yInf = yPos(mediaRef * 0.95);
      canvas.drawRect(
        Rect.fromLTRB(leftPad, ySup, size.width - rightPad, yInf),
        Paint()..color = corNaMedia.withValues(alpha: 0.12),
      );
    }

    final slotW = chartW / registros.length;
    final barW = math.min(28.0, slotW * 0.62).clamp(10.0, 28.0);

    for (int i = 0; i < registros.length; i++) {
      final r = registros[i];
      final cx = leftPad + slotW * i + slotW / 2;
      final des = HistoricoTrocasService.avaliarDesempenho(r.horasBase, mediaRef);

      Color barColor;
      switch (des) {
        case DesempenhoTroca.acima:
          barColor = corAcima;
          break;
        case DesempenhoTroca.naMedia:
          barColor = corNaMedia;
          break;
        case DesempenhoTroca.abaixo:
          barColor = corAbaixo;
          break;
        case DesempenhoTroca.foraDaMedia:
        case DesempenhoTroca.emUso:
        case DesempenhoTroca.semReferencia:
          barColor = textColor;
          break;
      }

      final yTop = yPos(r.horasBase);
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTRB(cx - barW / 2, yTop, cx + barW / 2, topPad + chartH),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      );
      canvas.drawRRect(rect, Paint()..color = barColor.withValues(alpha: 0.88));

      if (selecionadoId == r.id) {
        canvas.drawRRect(
          rect,
          Paint()
            ..color = isDark ? Colors.white : Colors.black
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }

      // Valor no topo
      final valTp = TextPainter(
        text: TextSpan(
          text: '${r.horasBase.round()}',
          style: TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.bold,
            color: barColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      valTp.paint(canvas, Offset(cx - valTp.width / 2, yTop - 12));

      // Rótulo embaixo: Mês/Ano + Fornecedor abreviado
      final fab = HistoricoTrocasService.normalizarFabricante(r.fabricante);
      final fabCurto = fab.length > 5 ? fab.substring(0, 5) : fab;
      final lblTp = TextPainter(
        text: TextSpan(
          text: '${dfCurto.format(r.dataReferencia)}\n$fabCurto',
          style: TextStyle(fontSize: 8.5, color: textColor),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotW + 6);
      lblTp.paint(canvas, Offset(cx - lblTp.width / 2, topPad + chartH + 5));
    }

    // Linha tracejada da Média
    if (mediaRef > 0) {
      final yMed = yPos(mediaRef);
      final paintMed = Paint()
        ..color = isDark ? Colors.white70 : Colors.black54
        ..strokeWidth = 1.4;
      const double dash = 5.0;
      const double space = 3.0;
      double x = leftPad;
      while (x < size.width - rightPad) {
        final endX = math.min(x + dash, size.width - rightPad);
        canvas.drawLine(Offset(x, yMed), Offset(endX, yMed), paintMed);
        x += dash + space;
      }
      final medTp = TextPainter(
        text: TextSpan(
          text: 'Média: ${mediaRef.round()}h',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : Colors.black87,
            backgroundColor: isDark ? const Color(0xCC0F1115) : const Color(0xCCFFFFFF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      medTp.paint(canvas, Offset(leftPad + 6, yMed - medTp.height - 2));
    }
  }

  @override
  bool shouldRepaint(covariant _CronologicoBarChartPainter oldDelegate) => true;
}

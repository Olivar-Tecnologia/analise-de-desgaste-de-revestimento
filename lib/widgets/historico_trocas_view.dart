import 'dart:math' as math;
import 'package:flutter/material.dart';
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
  final Function(String id) onExcluirRegistro;

  const HistoricoTrocasView({
    super.key,
    required this.equipamentos,
    required this.registros,
    required this.ciclos,
    required this.onRegistrarTrocaManual,
    required this.onExcluirRegistro,
  });

  @override
  State<HistoricoTrocasView> createState() => _HistoricoTrocasViewState();
}

class _HistoricoTrocasViewState extends State<HistoricoTrocasView> {
  String _equipFiltro = 'TODOS';
  String _pecaFiltro = 'TODAS';
  String _fabFiltro = 'TODOS';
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
    final set = <String>{};
    for (final r in widget.registros) {
      if (!r.isSubstituido) continue;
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
      case DesempenhoTroca.naMediana:
        return colors.primaryLight;
      case DesempenhoTroca.abaixo:
        return colors.danger;
      case DesempenhoTroca.semReferencia:
        return colors.textMuted;
    }
  }

  String _textoDesempenho(DesempenhoTroca d, double horas, double mediana) {
    if (d == DesempenhoTroca.semReferencia || mediana <= 0) return 'Sem ref.';
    final pct = HistoricoTrocasService.variacaoPercentual(horas, mediana);
    final sinal = pct >= 0 ? '+' : '';
    final pctStr = '$sinal${pct.toStringAsFixed(1).replaceAll('.', ',')}%';
    switch (d) {
      case DesempenhoTroca.acima:
        return 'Acima ($pctStr)';
      case DesempenhoTroca.naMediana:
        return 'Na Mediana ($pctStr)';
      case DesempenhoTroca.abaixo:
        return 'Abaixo ($pctStr)';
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
      equipamentoId: _equipFiltro,
      componenteNome: _pecaFiltro,
      fabricante: _fabFiltro,
    );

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
                  'Histórico de Trocas & Comparativo de Fornecedores',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Base padrão: Horímetro Tractian LOA · Apenas Substituídos · Referência: Mediana (±5%)',
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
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
              Expanded(flex: 5, child: _buildCardGraficoFornecedores(analise, colors)),
              const SizedBox(width: 14),
              Expanded(flex: 7, child: _buildCardGraficoCronologico(analise, colors)),
            ],
          )
        else ...[
          _buildCardGraficoFornecedores(analise, colors),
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
            analise.medianaReferencia,
          )
        : '—';

    final recorde = analise.registroRecorde;

    final cards = [
      _buildKpiCard(
        colors: colors,
        titulo: 'MEDIANA HISTÓRICA (TRACTIAN)',
        valor: '${_nfInt.format(analise.medianaFiltrada.round())} h',
        subtitulo:
            'Média: ${_nfInt.format(analise.mediaFiltrada.round())} h · Ref. Conjunto: ${_nfInt.format(analise.medianaReferencia.round())} h',
        icone: Icons.query_stats,
        corIcone: colors.primaryLight,
      ),
      _buildKpiCard(
        colors: colors,
        titulo: 'ÚLTIMA TROCA VS. MEDIANA (±5%)',
        valor: ultima != null ? '${_nfInt.format(ultima.horasBase.round())} h' : '—',
        subtitulo: ultima != null
            ? '${ultima.equipamentoId} · ${ultima.componenteNome} · ${HistoricoTrocasService.normalizarFabricante(ultima.fabricante)} (${_df.format(ultima.dataSaida)})'
            : 'Nenhuma troca registrada',
        icone: Icons.compare_arrows,
        corIcone: corUltima,
        valorCor: corUltima,
        badgeTexto: ultima != null ? badgeUltima : null,
        badgeCor: corUltima,
      ),
      _buildKpiCard(
        colors: colors,
        titulo: 'MAIOR TEMPO DE OPERAÇÃO',
        valor: recorde != null ? '${_nfInt.format(recorde.horasBase.round())} h' : '—',
        subtitulo: recorde != null
            ? '${HistoricoTrocasService.normalizarFabricante(recorde.fabricante)} · ${recorde.equipamentoId} ${recorde.componenteNome} (${_df.format(recorde.dataSaida)})'
            : 'Sem dados',
        icone: Icons.emoji_events_outlined,
        corIcone: const Color(0xFFF59E0B),
      ),
      _buildKpiCard(
        colors: colors,
        titulo: 'SUBSTITUIÇÕES & TONELAGEM',
        valor: '${analise.registrosTabela.length} trocas',
        subtitulo: analise.medianaTonRom > 0
            ? 'Mediana ROM: ${_nfInt.format(analise.medianaTonRom.round())} t'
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

  Widget _buildCardGraficoFornecedores(
      AnaliseHistoricoTrocas analise, AppColors colors) {
    final resumos = analise.resumosPorFornecedor;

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
                  'Comparativo por Fornecedor (Mediana vs. Maior Tempo)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _legendaItem(const Color(0xFF3B82F6), 'Mediana (h)', colors),
              _legendaItem(const Color(0xFFF59E0B), 'Maior Tempo / Recorde (h)', colors),
              _legendaItem(const Color(0xFF10B981), 'Mediana Geral (${_nfInt.format(analise.medianaReferencia.round())}h)', colors),
            ],
          ),
          const SizedBox(height: 12),
          if (resumos.isEmpty)
            SizedBox(
              height: 220,
              child: Center(
                child: Text(
                  'Sem substituições para este filtro.',
                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final double largura = math.max(constraints.maxWidth, resumos.length * 88.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: GestureDetector(
                    onTapUp: (details) {
                      final idx = (details.localPosition.dx / (largura / resumos.length)).floor();
                      if (idx >= 0 && idx < resumos.length) {
                        final fab = resumos[idx].fabricante;
                        setState(() {
                          _fabFiltro = _fabFiltro == fab ? 'TODOS' : fab;
                        });
                      }
                    },
                    child: SizedBox(
                      width: largura,
                      height: 230,
                      child: CustomPaint(
                        painter: _FornecedorBarChartPainter(
                          resumos: resumos,
                          medianaGeral: analise.medianaReferencia,
                          fabricanteSelecionado: _fabFiltro,
                          isDark: colors.isDark,
                          textColor: colors.textSecondary,
                          gridColor: colors.border,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          if (resumos.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Dica: clique em um fornecedor no gráfico para filtrar a tabela e o histórico ao lado.',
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
                  'Histórico das Trocas vs. Mediana (±5%)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${lista.length} registro(s)',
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
              _legendaItem(colors.primaryLight, 'Na Mediana (±5%)', colors),
              _legendaItem(colors.danger, 'Abaixo (< -5%)', colors),
            ],
          ),
          const SizedBox(height: 12),
          if (lista.isEmpty)
            SizedBox(
              height: 220,
              child: Center(
                child: Text(
                  'Nenhuma troca registrada para este filtro.',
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
                      const double leftPad = 36.0;
                      const double rightPad = 12.0;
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
                          medianaRef: analise.medianaReferencia,
                          selecionadoId: _barraSelecionada?.id,
                          dfCurto: _dfCurto,
                          isDark: colors.isDark,
                          textColor: colors.textSecondary,
                          gridColor: colors.border,
                          corAcima: colors.success,
                          corNaMediana: colors.primaryLight,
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
            _buildDetalheBarraSelecionada(_barraSelecionada!, analise.medianaReferencia, colors),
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
    double medianaRef,
    AppColors colors,
  ) {
    final des = HistoricoTrocasService.avaliarDesempenho(r.horasBase, medianaRef);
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
                  'Saída: ${_df.format(r.dataSaida)}',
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
                  _textoDesempenho(des, r.horasBase, medianaRef),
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
                'Horímetro Tractian LOA + Horímetro Prod',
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
                  DataColumn(label: Text('Vs. Mediana (±5%)')),
                  DataColumn(label: Text('Observações')),
                  DataColumn(label: Text('Ações')),
                ],
                rows: rows.map((r) {
                  final des = HistoricoTrocasService.avaliarDesempenho(
                    r.horasBase,
                    analise.medianaReferencia,
                  );
                  final cor = _corDesempenho(des, colors);
                  final txtDes = _textoDesempenho(
                    des,
                    r.horasBase,
                    analise.medianaReferencia,
                  );

                  final tractIniFim = (r.horimetroInicialTractian != null &&
                          r.horimetroFinalTractian != null)
                      ? '${_nfInt.format(r.horimetroInicialTractian!.round())} → ${_nfInt.format(r.horimetroFinalTractian!.round())}'
                      : '—';

                  final prodIniFim =
                      (r.horimetroInicialProd != null && r.horimetroFinalProd != null)
                          ? '${_nfDec.format(r.horimetroInicialProd!)} → ${_nfDec.format(r.horimetroFinalProd!)}'
                          : '—';

                  final cicloVinculado = r.cpfCiclo != null
                      ? widget.ciclos.where((c) => c.cpf == r.cpfCiclo).firstOrNull
                      : null;

                  return DataRow(
                    cells: [
                      DataCell(Text(r.equipamentoId,
                          style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text(r.componenteNome)),
                      DataCell(Text(r.numeroDoc.isNotEmpty ? r.numeroDoc : '—')),
                      DataCell(Text(_df.format(r.dataEntrada))),
                      DataCell(Text(_df.format(r.dataSaida))),
                      DataCell(Text(tractIniFim,
                          style: TextStyle(fontSize: 11, color: colors.textSecondary))),
                      DataCell(Text(
                        r.horasTrabalhadasTractian != null
                            ? '${_nfInt.format(r.horasTrabalhadasTractian!.round())} h'
                            : '—',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: colors.primaryLight,
                        ),
                      )),
                      DataCell(Text(prodIniFim,
                          style: TextStyle(fontSize: 11, color: colors.textSecondary))),
                      DataCell(Text(
                        r.horasTrabalhadasProd != null
                            ? '${_nfDec.format(r.horasTrabalhadasProd!)} h'
                            : '—',
                      )),
                      DataCell(Text('${r.diasEmOperacao} d')),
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
                            if (cicloVinculado != null)
                              IconButton(
                                icon: Icon(Icons.timeline, size: 17, color: colors.primaryLight),
                                tooltip: 'Ver medições de ultrassom (CPF ${cicloVinculado.cpf})',
                                onPressed: () => _abrirDetalhesUltrassom(cicloVinculado),
                              ),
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
          'Excluir do histórico a troca de ${r.componenteNome} (${r.equipamentoId} · ${_df.format(r.dataSaida)})?',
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

/// Painter do Gráfico 1: Comparativo de Fornecedores (Mediana vs Maior Tempo)
class _FornecedorBarChartPainter extends CustomPainter {
  final List<ResumoFornecedor> resumos;
  final double medianaGeral;
  final String fabricanteSelecionado;
  final bool isDark;
  final Color textColor;
  final Color gridColor;

  _FornecedorBarChartPainter({
    required this.resumos,
    required this.medianaGeral,
    required this.fabricanteSelecionado,
    required this.isDark,
    required this.textColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double leftPad = 42.0;
    const double rightPad = 14.0;
    const double topPad = 24.0;
    const double bottomPad = 40.0;

    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;
    if (chartW <= 0 || chartH <= 0 || resumos.isEmpty) return;

    double maxY = medianaGeral;
    for (final r in resumos) {
      if (r.maxHoras > maxY) maxY = r.maxHoras;
      if (r.medianaHoras > maxY) maxY = r.medianaHoras;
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
      tp.paint(canvas, Offset(leftPad - tp.width - 5, y - tp.height / 2));
    }

    final slotW = chartW / resumos.length;
    final barW = math.min(24.0, (slotW - 14) / 2).clamp(10.0, 24.0);
    const double gap = 4.0;

    for (int i = 0; i < resumos.length; i++) {
      final r = resumos[i];
      final cx = leftPad + slotW * i + slotW / 2;
      final isDimmed = fabricanteSelecionado != 'TODOS' &&
          fabricanteSelecionado != r.fabricante;
      final alpha = isDimmed ? 0.35 : 1.0;

      // Barra Mediana
      final yMed = yPos(r.medianaHoras);
      final rectMed = RRect.fromRectAndCorners(
        Rect.fromLTRB(cx - gap / 2 - barW, yMed, cx - gap / 2, topPad + chartH),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      );
      canvas.drawRRect(
        rectMed,
        Paint()..color = const Color(0xFF3B82F6).withValues(alpha: alpha),
      );

      // Barra Maior Tempo (Recorde)
      final yMax = yPos(r.maxHoras);
      final rectMax = RRect.fromRectAndCorners(
        Rect.fromLTRB(cx + gap / 2, yMax, cx + gap / 2 + barW, topPad + chartH),
        topLeft: const Radius.circular(3),
        topRight: const Radius.circular(3),
      );
      canvas.drawRRect(
        rectMax,
        Paint()..color = const Color(0xFFF59E0B).withValues(alpha: alpha),
      );

      // Rótulos no topo das barras
      _drawBarLabel(
        canvas,
        '${r.medianaHoras.round()}h',
        cx - gap / 2 - barW / 2,
        yMed - 13,
        isDark ? const Color(0xFF93C5FD).withValues(alpha: alpha) : const Color(0xFF1D4ED8).withValues(alpha: alpha),
      );
      _drawBarLabel(
        canvas,
        '${r.maxHoras.round()}h',
        cx + gap / 2 + barW / 2,
        yMax - 13,
        isDark ? const Color(0xFFFCD34D).withValues(alpha: alpha) : const Color(0xFFB45309).withValues(alpha: alpha),
      );

      // Rótulo do Fornecedor + quantidade
      final fabTp = TextPainter(
        text: TextSpan(
          text: '${r.fabricante}\n(n=${r.quantidade})',
          style: TextStyle(
            fontSize: 10,
            fontWeight: fabricanteSelecionado == r.fabricante
                ? FontWeight.bold
                : FontWeight.w600,
            color: textColor.withValues(alpha: alpha),
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotW + 8);
      fabTp.paint(canvas, Offset(cx - fabTp.width / 2, topPad + chartH + 5));
    }

    // Linha horizontal tracejada da Mediana Geral
    if (medianaGeral > 0) {
      final yRef = yPos(medianaGeral);
      final refPaint = Paint()
        ..color = const Color(0xFF10B981)
        ..strokeWidth = 1.6;
      _drawDashedLine(canvas, Offset(leftPad, yRef), Offset(size.width - rightPad, yRef), refPaint);
    }
  }

  void _drawBarLabel(Canvas canvas, String text, double cx, double topY, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(cx - tp.width / 2, topY));
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const double dash = 5.0;
    const double space = 3.0;
    double x = p1.dx;
    while (x < p2.dx) {
      final endX = math.min(x + dash, p2.dx);
      canvas.drawLine(Offset(x, p1.dy), Offset(endX, p1.dy), paint);
      x += dash + space;
    }
  }

  @override
  bool shouldRepaint(covariant _FornecedorBarChartPainter oldDelegate) => true;
}

/// Painter do Gráfico 2: Histórico Cronológico vs Mediana (±5%)
class _CronologicoBarChartPainter extends CustomPainter {
  final List<RegistroTroca> registros;
  final double medianaRef;
  final String? selecionadoId;
  final DateFormat dfCurto;
  final bool isDark;
  final Color textColor;
  final Color gridColor;
  final Color corAcima;
  final Color corNaMediana;
  final Color corAbaixo;

  _CronologicoBarChartPainter({
    required this.registros,
    required this.medianaRef,
    required this.selecionadoId,
    required this.dfCurto,
    required this.isDark,
    required this.textColor,
    required this.gridColor,
    required this.corAcima,
    required this.corNaMediana,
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

    double maxY = medianaRef * 1.1;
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

    // Faixa de tolerância ±5% ao redor da mediana
    if (medianaRef > 0) {
      final ySup = yPos(medianaRef * 1.05);
      final yInf = yPos(medianaRef * 0.95);
      canvas.drawRect(
        Rect.fromLTRB(leftPad, ySup, size.width - rightPad, yInf),
        Paint()..color = corNaMediana.withValues(alpha: 0.12),
      );
    }

    final slotW = chartW / registros.length;
    final barW = math.min(28.0, slotW * 0.62).clamp(10.0, 28.0);

    for (int i = 0; i < registros.length; i++) {
      final r = registros[i];
      final cx = leftPad + slotW * i + slotW / 2;
      final des = HistoricoTrocasService.avaliarDesempenho(r.horasBase, medianaRef);

      Color barColor;
      switch (des) {
        case DesempenhoTroca.acima:
          barColor = corAcima;
          break;
        case DesempenhoTroca.naMediana:
          barColor = corNaMediana;
          break;
        case DesempenhoTroca.abaixo:
          barColor = corAbaixo;
          break;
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
          text: '${dfCurto.format(r.dataSaida)}\n$fabCurto',
          style: TextStyle(fontSize: 8.5, color: textColor),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotW + 6);
      lblTp.paint(canvas, Offset(cx - lblTp.width / 2, topPad + chartH + 5));
    }

    // Linha tracejada da Mediana
    if (medianaRef > 0) {
      final yMed = yPos(medianaRef);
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
          text: 'Mediana: ${medianaRef.round()}h',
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

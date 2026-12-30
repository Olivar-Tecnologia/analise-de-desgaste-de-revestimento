import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/calculo_resultado.dart';
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../models/evento_mandibula.dart';
import '../models/medicao.dart';
import '../models/registro_troca.dart';
import '../services/calculo_service.dart';
import '../services/predicao_mandibula_service.dart';
import '../theme/app_theme.dart';
import 'grafico_desgaste.dart';

class DashboardCockpitView extends StatefulWidget {
  final List<Equipamento> equipamentos;
  final List<CicloRevestimento> ciclos;
  final List<RegistroTroca> historicoTrocas;
  final Function(String equipamentoId) onVerDetalhesEquipamento;
  final Function(Equipamento equip, List<CicloRevestimento> ciclosDoEquip) onAbrirModalRelatorio;
  final Function(Equipamento equip)? onAtualizarHorimetro;

  const DashboardCockpitView({
    super.key,
    required this.equipamentos,
    required this.ciclos,
    this.historicoTrocas = const [],
    required this.onVerDetalhesEquipamento,
    required this.onAbrirModalRelatorio,
    this.onAtualizarHorimetro,
  });

  @override
  State<DashboardCockpitView> createState() => _DashboardCockpitViewState();
}

class _DashboardCockpitViewState extends State<DashboardCockpitView> {
  double _regimeHorasDia = regimeReferenciaPadrao;
  final Map<String, String> _componenteSelecionadoPorEquip = {};

  final NumberFormat _nfInt = NumberFormat('#,##0', 'pt_BR');
  final DateFormat _df = DateFormat('dd/MM/yyyy');

  @override
  Widget build(BuildContext context) {
    final largura = MediaQuery.of(context).size.width;
    final colors = AppColors.of(context);

    // Calcular dados analíticos de todos os britadores
    final Map<String, List<CicloRevestimento>> ciclosPorEquip = {};
    final Map<String, List<CalculoCicloResultado>> resultadosPorEquip = {};
    final Map<String, CalculoCicloResultado?> gargaloPorEquip = {};
    final Map<String, List<PredicaoMandibulaResultado>> predicoesMandibulaPorEquip = {};
    final Map<String, PredicaoMandibulaResultado?> gargaloMandibulaPorEquip = {};

    for (final equip in widget.equipamentos) {
      final ativos = widget.ciclos
          .where((c) => c.equipamentoId == equip.id && c.status == StatusCiclo.ativo)
          .toList();
      ciclosPorEquip[equip.id] = ativos;

      if (equip.tipo == TipoEquipamento.mandibula) {
        final preds = ativos
            .map((c) => PredicaoMandibulaService.calcular(
                  ciclo: c,
                  historicoTrocas: widget.historicoTrocas,
                  regimeHorasDia: _regimeHorasDia,
                ))
            .toList();
        predicoesMandibulaPorEquip[equip.id] = preds;
        resultadosPorEquip[equip.id] = [];

        PredicaoMandibulaResultado? gargaloM;
        double? menorHorasM;
        for (final p in preds) {
          if (p.horasRestantes != null) {
            if (menorHorasM == null || p.horasRestantes! < menorHorasM) {
              menorHorasM = p.horasRestantes;
              gargaloM = p;
            }
          }
        }
        gargaloMandibulaPorEquip[equip.id] = gargaloM;
        gargaloPorEquip[equip.id] = null;
      } else {
        final resultados = ativos.map((c) => CalculoService.calcularCiclo(c)).toList();
        resultadosPorEquip[equip.id] = resultados;
        predicoesMandibulaPorEquip[equip.id] = [];
        gargaloMandibulaPorEquip[equip.id] = null;

        CalculoCicloResultado? gargalo;
        double? menorHoras;
        for (final res in resultados) {
          if (res.horasRestantes != null) {
            if (menorHoras == null || res.horasRestantes! < menorHoras) {
              menorHoras = res.horasRestantes;
              gargalo = res;
            }
          }
        }
        gargaloPorEquip[equip.id] = gargalo;
      }
    }

    // Identificar a próxima parada global de toda a planta (cônicos + BR-01)
    CicloRevestimento? cicloProximaParadaGlobal;
    Equipamento? equipProximaParada;
    double? menorHorasGlobal;
    DateTime? dataBaseProximaParada;
    String? pontoCriticoGlobal;

    for (final equip in widget.equipamentos) {
      final gargalo = gargaloPorEquip[equip.id];
      if (gargalo != null && gargalo.horasRestantes != null) {
        if (menorHorasGlobal == null || gargalo.horasRestantes! < menorHorasGlobal) {
          menorHorasGlobal = gargalo.horasRestantes;
          cicloProximaParadaGlobal = gargalo.ciclo;
          equipProximaParada = equip;
          dataBaseProximaParada = gargalo.ciclo.ultimaMedicao?.data;
          pontoCriticoGlobal = gargalo.pontoCritico;
        }
      }
      final gargaloM = gargaloMandibulaPorEquip[equip.id];
      if (gargaloM != null && gargaloM.horasRestantes != null) {
        if (menorHorasGlobal == null || gargaloM.horasRestantes! < menorHorasGlobal) {
          menorHorasGlobal = gargaloM.horasRestantes;
          cicloProximaParadaGlobal = gargaloM.ciclo;
          equipProximaParada = equip;
          dataBaseProximaParada = gargaloM.dataReferenciaAtual;
          pontoCriticoGlobal = 'Média histórica (${gargaloM.totalInversoes} inv.)';
        }
      }
    }

    // Calcular taxa média global
    double somaTaxas = 0.0;
    int qtdTaxas = 0;
    for (final lista in resultadosPorEquip.values) {
      for (final res in lista) {
        if (res.pontoCritico != null) {
          final pRes = res.porPonto[res.pontoCritico];
          if (pRes != null && pRes.taxaGlobal > 0) {
            somaTaxas += pRes.taxaGlobal;
            qtdTaxas++;
          }
        }
      }
    }
    final double taxaMediaGlobal = qtdTaxas > 0 ? somaTaxas / qtdTaxas : 0.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. BARRA SUPERIOR DE KPIS GLOBAIS DA PLANTA (COCKPIT EXECUTIVO)
          _buildCockpitHeader(
            cicloProximaParada: cicloProximaParadaGlobal,
            horasProximaParada: menorHorasGlobal,
            dataBaseProximaParada: dataBaseProximaParada,
            pontoCriticoGlobal: pontoCriticoGlobal,
            equipProximaParada: equipProximaParada,
            taxaMediaGlobal: taxaMediaGlobal,
            totalEquipamentos: widget.equipamentos.length,
            isMobile: largura < 880,
          ),
          const SizedBox(height: 20),

          // 2. CABEÇALHO DA SEÇÃO DE PAINÉIS & SELETOR DE REGIME
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 4,
                    height: 18,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'VISÃO OPERACIONAL POR BRITADOR (BR-01 AO BR-04)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
              // Seletor de Regime Operacional de Referência
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.cardBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule, size: 14, color: colors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      'Regime: ',
                      style: TextStyle(fontSize: 11, color: colors.textSecondary),
                    ),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<double>(
                        value: _regimeHorasDia,
                        dropdownColor: colors.cardSecondaryBg,
                        isDense: true,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: colors.primaryLight,
                        ),
                        items: regimesOperacionaisPadrao
                            .map((reg) => DropdownMenuItem<double>(
                                  value: reg,
                                  child: Text(labelRegimeOperacional(reg)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _regimeHorasDia = val);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 3. QUATRO PAINÉIS HORIZONTAIS DOS BRITADORES (BR-01 A BR-04)
          ...widget.equipamentos.map((equip) {
            final ciclosDoEquip = ciclosPorEquip[equip.id] ?? [];
            final resultados = resultadosPorEquip[equip.id] ?? [];
            final gargalo = gargaloPorEquip[equip.id];

            return _buildPainelHorizontalBritador(
              equipamento: equip,
              ciclosAtivos: ciclosDoEquip,
              resultados: resultados,
              resultadoGargalo: gargalo,
              predicoesMandibula: predicoesMandibulaPorEquip[equip.id] ?? [],
              gargaloMandibula: gargaloMandibulaPorEquip[equip.id],
              regime: _regimeHorasDia,
              larguraTotal: largura,
            );
          }),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // BARRA DE KPIS GLOBAIS (COCKPIT EXECUTIVO)
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildCockpitHeader({
    required CicloRevestimento? cicloProximaParada,
    required double? horasProximaParada,
    required DateTime? dataBaseProximaParada,
    required String? pontoCriticoGlobal,
    required Equipamento? equipProximaParada,
    required double taxaMediaGlobal,
    required int totalEquipamentos,
    required bool isMobile,
  }) {
    final agora = DateTime.now();

    String proxParadaTitulo = 'N/D';
    String proxParadaSub = 'Sem paradas iminentes';
    Color proxParadaCor = const Color(0xFF10B981);

    if (cicloProximaParada != null &&
        equipProximaParada != null &&
        horasProximaParada != null) {
      final double horas = horasProximaParada;
      final double dias = horas / _regimeHorasDia;
      final dataBase = dataBaseProximaParada ?? agora;
      final dtPrev = dataBase.add(Duration(minutes: (dias * 24 * 60).round()));

      proxParadaTitulo = '${equipProximaParada.id} · ${_df.format(dtPrev)}';
      proxParadaSub =
          '${cicloProximaParada.componenteNome} (${dias.toStringAsFixed(0)} dias restantes)';

      if (dias < 15) {
        proxParadaCor = const Color(0xFFEF4444);
      } else if (dias < 35) {
        proxParadaCor = const Color(0xFFF59E0B);
      } else {
        proxParadaCor = const Color(0xFF10B981);
      }
    }

    final String compCriticoNome = cicloProximaParada != null
        ? '${cicloProximaParada.componenteNome} (${equipProximaParada?.id})'
        : 'Nenhum';

    final String pontoCriticoStr = pontoCriticoGlobal != null
        ? (pontoCriticoGlobal.contains('Média')
            ? pontoCriticoGlobal
            : 'Ponto Limitante: $pontoCriticoGlobal')
        : 'Operação estável';

    final List<Widget> kpiCards = [
      _buildKpiCard(
        titulo: 'BRITADORES EM OPERAÇÃO',
        valor: '$totalEquipamentos / $totalEquipamentos',
        subtitulo: '100% da britagem ativa',
        icone: Icons.precision_manufacturing_outlined,
        corIcone: const Color(0xFF3B82F6),
      ),
      _buildKpiCard(
        titulo: 'PRÓXIMA PARADA DA USINA',
        valor: proxParadaTitulo,
        subtitulo: proxParadaSub,
        icone: Icons.event_available_outlined,
        corIcone: proxParadaCor,
        valorCor: proxParadaCor,
      ),
      _buildKpiCard(
        titulo: 'REVESTIMENTO LIMITANTE',
        valor: compCriticoNome,
        subtitulo: pontoCriticoStr,
        icone: Icons.warning_amber_rounded,
        corIcone: const Color(0xFFF59E0B),
      ),
      _buildKpiCard(
        titulo: 'TAXA MÉDIA DE DESGASTE',
        valor: taxaMediaGlobal > 0 ? '${taxaMediaGlobal.toStringAsFixed(4).replaceAll('.', ',')} mm/h' : '0,0000 mm/h',
        subtitulo: 'Base: medições de ultrassom',
        icone: Icons.speed_outlined,
        corIcone: const Color(0xFF10B981),
      ),
    ];

    if (isMobile) {
      return Column(
        children: kpiCards
            .map((card) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: card,
                ))
            .toList(),
      );
    }

    return Row(
      children: kpiCards
          .map((card) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: card,
                ),
              ))
          .toList(),
    );
  }

  Widget _buildKpiCard({
    required String titulo,
    required String valor,
    required String subtitulo,
    required IconData icone,
    required Color corIcone,
    Color? valorCor,
  }) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.cardBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
        boxShadow: colors.isDark ? null : [BoxShadow(color: colors.shadowColor, blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: corIcone.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icone, color: corIcone, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.3,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  valor,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: valorCor ?? colors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitulo,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: colors.textMuted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // PAINEL HORIZONTAL POR BRITADOR (OPÇÃO 3)
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildPainelHorizontalBritador({
    required Equipamento equipamento,
    required List<CicloRevestimento> ciclosAtivos,
    required List<CalculoCicloResultado> resultados,
    required CalculoCicloResultado? resultadoGargalo,
    List<PredicaoMandibulaResultado> predicoesMandibula = const [],
    PredicaoMandibulaResultado? gargaloMandibula,
    required double regime,
    required double larguraTotal,
  }) {
    final agora = DateTime.now();
    final isConico = equipamento.tipo == TipoEquipamento.conico;

    // Componente atualmente selecionado no chip do britador para exibição do gráfico
    String? compSelecionado = _componenteSelecionadoPorEquip[equipamento.id];
    if (compSelecionado == null && ciclosAtivos.isNotEmpty) {
      compSelecionado = isConico
          ? (resultadoGargalo?.ciclo.componenteCodigo ?? ciclosAtivos.first.componenteCodigo)
          : (gargaloMandibula?.ciclo.componenteCodigo ?? ciclosAtivos.first.componenteCodigo);
      _componenteSelecionadoPorEquip[equipamento.id] = compSelecionado;
    }

    final cicloGrafico = ciclosAtivos.firstWhere(
      (c) => c.componenteCodigo == compSelecionado,
      orElse: () => ciclosAtivos.isNotEmpty ? ciclosAtivos.first : _criarCicloPlaceholder(equipamento),
    );

    final PredicaoMandibulaResultado? predSelecionada = !isConico && ciclosAtivos.isNotEmpty
        ? predicoesMandibula
            .where((p) => p.ciclo.componenteCodigo == cicloGrafico.componenteCodigo)
            .firstOrNull
        : null;

    // Horímetro da última medição (cônico) ou último evento/inicial (mandíbula)
    final double? horimetroUltimaMedicao = isConico
        ? (cicloGrafico.ultimaMedicao?.horimetro ?? cicloGrafico.medicaoInicial?.horimetro)
        : (predSelecionada?.horimetroAtual ??
            cicloGrafico.horimetroInicialTractian ??
            cicloGrafico.medicaoInicial?.horimetro);
    final bool isNovo = isConico
        ? (horimetroUltimaMedicao == null || horimetroUltimaMedicao <= 0)
        : ((predSelecionada?.horasRodadas ?? 0) <= 0 &&
            (horimetroUltimaMedicao == null || horimetroUltimaMedicao <= 0));
    final String horimetroExibicao = isNovo ? 'Novo' : '${_nfInt.format(horimetroUltimaMedicao)} h';
    final String compNomeSelecionado = cicloGrafico.componenteNome;

    // Cálculos do componente limitante do britador
    final double? horasRestGargalo = isConico
        ? resultadoGargalo?.horasRestantes
        : gargaloMandibula?.horasRestantes;
    final double? diasRestGargalo = horasRestGargalo != null ? horasRestGargalo / regime : null;
    final DateTime dataBaseGargalo = isConico
        ? (resultadoGargalo?.ciclo.ultimaMedicao?.data ?? agora)
        : (gargaloMandibula?.dataReferenciaAtual ?? agora);
    final DateTime? dataPrevistaTroca = diasRestGargalo != null
        ? dataBaseGargalo.add(Duration(minutes: (diasRestGargalo * 24 * 60).round()))
        : null;

    // Determinar badge de status geral do britador
    Color badgeCor = const Color(0xFF10B981);
    String badgeTexto = 'OPERAÇÃO NORMAL';
    if (!isConico &&
        gargaloMandibula?.ultimoFechamento?.statusFechamento == StatusFechamento.semCurso) {
      badgeCor = const Color(0xFFEF4444);
      badgeTexto = 'CRÍTICO (SEM CURSO 3.1/2")';
    } else if (diasRestGargalo != null) {
      if (diasRestGargalo < 15) {
        badgeCor = const Color(0xFFEF4444);
        badgeTexto = 'CRÍTICO (< 15 DIAS)';
      } else if (diasRestGargalo < 35) {
        badgeCor = const Color(0xFFF59E0B);
        badgeTexto = 'ATENÇÃO (< 35 DIAS)';
      }
    } else if (ciclosAtivos.isEmpty) {
      badgeCor = const Color(0xFF6B7280);
      badgeTexto = 'SEM REVESTIMENTO ATIVO';
    }

    // Responsividade
    final bool isDesktop = larguraTotal >= 1150;
    final bool isTablet = larguraTotal >= 840 && larguraTotal < 1150;
    final colors = AppColors.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
        boxShadow: colors.isDark ? null : [BoxShadow(color: colors.shadowColor, blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: isDesktop
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Coluna 1: Identificação & Horímetro
                SizedBox(
                  width: 230,
                  child: _buildColunaIdentificacao(
                    equipamento: equipamento,
                    isConico: isConico,
                    badgeTexto: badgeTexto,
                    badgeCor: badgeCor,
                    horimetroExibicao: horimetroExibicao,
                    isNovo: isNovo,
                    compNomeSelecionado: compNomeSelecionado,
                  ),
                ),
                const SizedBox(width: 14),

                // Coluna 2: Revestimentos Instalados
                SizedBox(
                  width: 220,
                  child: _buildColunaRevestimentosInstalados(
                    equipamento: equipamento,
                    ciclosAtivos: ciclosAtivos,
                    resultados: resultados,
                    resultadoGargalo: resultadoGargalo,
                    gargaloMandibula: gargaloMandibula,
                    compSelecionado: compSelecionado,
                  ),
                ),
                const SizedBox(width: 14),

                // Coluna 3: Gráfico em Linha (cônicos) ou Painel Mandíbula (BR-01)
                Expanded(
                  child: isConico
                      ? _buildColunaGraficoLinha(cicloGrafico)
                      : _buildColunaMandibulasLista(
                          predicoesMandibula: predicoesMandibula,
                          gargaloMandibula: gargaloMandibula,
                          cicloFallback: cicloGrafico,
                          regime: regime,
                        ),
                ),
                const SizedBox(width: 14),

                // Coluna 4: Card de Alerta & Previsão de Troca
                SizedBox(
                  width: 230,
                  child: _buildColunaPrevisaoTroca(
                    equipamento: equipamento,
                    ciclosAtivos: ciclosAtivos,
                    resultadoGargalo: resultadoGargalo,
                    diasRestGargalo: diasRestGargalo,
                    dataPrevistaTroca: dataPrevistaTroca,
                    badgeCor: badgeCor,
                  ),
                ),
              ],
            )
          : (isTablet
              ? Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildColunaIdentificacao(
                            equipamento: equipamento,
                            isConico: isConico,
                            badgeTexto: badgeTexto,
                            badgeCor: badgeCor,
                            horimetroExibicao: horimetroExibicao,
                            isNovo: isNovo,
                            compNomeSelecionado: compNomeSelecionado,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildColunaRevestimentosInstalados(
                            equipamento: equipamento,
                            ciclosAtivos: ciclosAtivos,
                            resultados: resultados,
                            resultadoGargalo: resultadoGargalo,
                            gargaloMandibula: gargaloMandibula,
                            compSelecionado: compSelecionado,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 3,
                          child: isConico
                              ? _buildColunaGraficoLinha(cicloGrafico)
                              : _buildColunaMandibulasLista(
                                  predicoesMandibula: predicoesMandibula,
                                  gargaloMandibula: gargaloMandibula,
                                  cicloFallback: cicloGrafico,
                                  regime: regime,
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: _buildColunaPrevisaoTroca(
                            equipamento: equipamento,
                            ciclosAtivos: ciclosAtivos,
                            resultadoGargalo: resultadoGargalo,
                            diasRestGargalo: diasRestGargalo,
                            dataPrevistaTroca: dataPrevistaTroca,
                            badgeCor: badgeCor,
                          ),
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildColunaIdentificacao(
                      equipamento: equipamento,
                      isConico: isConico,
                      badgeTexto: badgeTexto,
                      badgeCor: badgeCor,
                      horimetroExibicao: horimetroExibicao,
                      isNovo: isNovo,
                      compNomeSelecionado: compNomeSelecionado,
                    ),
                    const SizedBox(height: 10),
                    _buildColunaRevestimentosInstalados(
                      equipamento: equipamento,
                      ciclosAtivos: ciclosAtivos,
                      resultados: resultados,
                      resultadoGargalo: resultadoGargalo,
                      gargaloMandibula: gargaloMandibula,
                      compSelecionado: compSelecionado,
                    ),
                    const SizedBox(height: 10),
                    isConico
                        ? _buildColunaGraficoLinha(cicloGrafico)
                        : _buildColunaMandibulasLista(
                            predicoesMandibula: predicoesMandibula,
                            gargaloMandibula: gargaloMandibula,
                            cicloFallback: cicloGrafico,
                            regime: regime,
                          ),
                    const SizedBox(height: 10),
                    _buildColunaPrevisaoTroca(
                      equipamento: equipamento,
                      ciclosAtivos: ciclosAtivos,
                      resultadoGargalo: resultadoGargalo,
                      diasRestGargalo: diasRestGargalo,
                      dataPrevistaTroca: dataPrevistaTroca,
                      badgeCor: badgeCor,
                    ),
                  ],
                )),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // BLOCO 1: IDENTIFICAÇÃO E HORÍMETRO
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildColunaIdentificacao({
    required Equipamento equipamento,
    required bool isConico,
    required String badgeTexto,
    required Color badgeCor,
    required String horimetroExibicao,
    required bool isNovo,
    required String compNomeSelecionado,
  }) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: isConico
                    ? (colors.isDark ? const Color(0xFF2563EB).withValues(alpha: 0.2) : const Color(0xFFDBEAFE))
                    : (colors.isDark ? const Color(0xFFEAB308).withValues(alpha: 0.2) : const Color(0xFFFEF3C7)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                isConico ? Icons.rotate_right : Icons.view_sidebar,
                color: isConico
                    ? (colors.isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8))
                    : const Color(0xFFD97706),
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    equipamento.nome,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: colors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    isConico ? 'Britador Cônico' : 'Britador de Mandíbula',
                    style: TextStyle(fontSize: 10.5, color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Display Digital de Horímetro da Última Medição do Revestimento Selecionado
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: colors.innerBoxBg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isNovo
                  ? colors.success.withValues(alpha: 0.4)
                  : colors.primary.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                compNomeSelecionado.isNotEmpty ? 'HORÍMETRO ($compNomeSelecionado)' : 'HORÍMETRO',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.3,
                  color: colors.textSecondary,
                ),
              ),
              Text(
                horimetroExibicao,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  fontFamily: isNovo ? null : 'monospace',
                  color: isNovo
                      ? (colors.isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                      : (colors.isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),

        // Badge de Status
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: badgeCor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: badgeCor.withValues(alpha: 0.4)),
          ),
          child: Text(
            badgeTexto,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.bold,
              color: badgeCor,
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // BLOCO 2: REVESTIMENTOS INSTALADOS
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildColunaRevestimentosInstalados({
    required Equipamento equipamento,
    required List<CicloRevestimento> ciclosAtivos,
    required List<CalculoCicloResultado> resultados,
    required CalculoCicloResultado? resultadoGargalo,
    PredicaoMandibulaResultado? gargaloMandibula,
    required String? compSelecionado,
  }) {
    final colors = AppColors.of(context);
    if (ciclosAtivos.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colors.innerBoxBg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.border),
        ),
        child: Center(
          child: Text(
            'Nenhum revestimento instalado.',
            style: TextStyle(fontSize: 11, color: colors.textMuted),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'REVESTIMENTOS INSTALADOS',
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        ...ciclosAtivos.map((ciclo) {
          final isSelected = ciclo.componenteCodigo == compSelecionado;
          final isGargalo = equipamento.tipo == TipoEquipamento.conico
              ? ciclo == resultadoGargalo?.ciclo
              : ciclo == gargaloMandibula?.ciclo;
          final int qtdInv = ciclo.eventosMandibula
              .where((e) => e.tipo == TipoEventoMandibula.inversao)
              .length;
          final horimetroUltima = equipamento.tipo == TipoEquipamento.mandibula
              ? (ciclo.eventosMandibula.isNotEmpty
                  ? ciclo.eventosMandibula.last.horimetro
                  : (ciclo.horimetroInicialTractian ?? ciclo.medicaoInicial?.horimetro))
              : (ciclo.ultimaMedicao?.horimetro ?? ciclo.medicaoInicial?.horimetro);
          final bool cicloIsNovo = horimetroUltima == null || horimetroUltima <= 0;
          final String textoHorimetro = cicloIsNovo ? 'Novo' : '${_nfInt.format(horimetroUltima)} h';
          final String extraInv = equipamento.tipo == TipoEquipamento.mandibula
              ? ' · $qtdInv inv.'
              : '';

          return InkWell(
            onTap: () {
              setState(() {
                _componenteSelecionadoPorEquip[equipamento.id] = ciclo.componenteCodigo;
              });
            },
            borderRadius: BorderRadius.circular(6),
            child: Container(
              margin: const EdgeInsets.only(bottom: 5),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? colors.primary.withValues(alpha: 0.15)
                    : colors.innerBoxBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isSelected ? colors.primary : colors.border,
                  width: isSelected ? 1.2 : 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                    size: 13,
                    color: isSelected ? colors.primaryLight : colors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              ciclo.componenteNome,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: isSelected ? colors.textPrimary : colors.textSecondary,
                              ),
                            ),
                            if (isGargalo)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDC2626),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                                child: const Text(
                                  'GARGALO',
                                  style: TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'CPF: ${ciclo.cpf} · $textoHorimetro$extraInv',
                          style: TextStyle(
                            fontSize: 10,
                            color: cicloIsNovo
                                ? (colors.isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                                : colors.textSecondary,
                            fontWeight: cicloIsNovo ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // BLOCO 3: GRÁFICO EM LINHA DE PERFIL DE ESPESSURA
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildColunaMandibulasLista({
    required List<PredicaoMandibulaResultado> predicoesMandibula,
    required PredicaoMandibulaResultado? gargaloMandibula,
    required CicloRevestimento cicloFallback,
    required double regime,
  }) {
    final colors = AppColors.of(context);
    if (predicoesMandibula.isEmpty) {
      return _buildItemMandibula(
        ciclo: cicloFallback,
        pred: null,
        isGargalo: false,
        regime: regime,
        colors: colors,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: predicoesMandibula.asMap().entries.map((entry) {
        final idx = entry.key;
        final pred = entry.value;
        final isGargalo = gargaloMandibula != null &&
            pred.ciclo.cpf == gargaloMandibula.ciclo.cpf;
        return Padding(
          padding: EdgeInsets.only(bottom: idx < predicoesMandibula.length - 1 ? 8 : 0),
          child: _buildItemMandibula(
            ciclo: pred.ciclo,
            pred: pred,
            isGargalo: isGargalo,
            regime: regime,
            colors: colors,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildItemMandibula({
    required CicloRevestimento ciclo,
    required PredicaoMandibulaResultado? pred,
    required bool isGargalo,
    required double regime,
    required AppColors colors,
  }) {
    final int totalInv = pred?.totalInversoes ?? 0;
    final double horasRodadas = pred?.horasRodadas ?? 0.0;
    final double? mediaRef = pred?.mediaHistoricaHoras;
    final double pctUso =
        (mediaRef != null && mediaRef > 0) ? (horasRodadas / mediaRef).clamp(0.0, 1.0) : 0.0;
    final fechamento = pred?.ultimoFechamento;
    final double? diasRest =
        pred?.horasRestantes != null ? pred!.horasRestantes! / regime : null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      ciclo.componenteNome,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: (totalInv > 0 ? colors.primary : colors.textSecondary)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        totalInv == 0 ? '1ª Posição (0 inv.)' : 'Já invertida (${totalInv}x)',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: totalInv > 0 ? colors.primaryLight : colors.textSecondary,
                        ),
                      ),
                    ),
                    if (isGargalo)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Text(
                          'GARGALO',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    if (pred?.alertaInversaoProxima ?? false)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: colors.warning.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Inversão próxima',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: colors.warning,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                diasRest != null ? '≈ ${diasRest.toStringAsFixed(0)}d' : 'CPF: ${ciclo.cpf}',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            fechamento != null
                ? 'Fechamento: ${fechamento.aberturaPolegadas ?? '3.1/2"'} (${fechamento.statusFechamento?.label ?? ''}) · Verificado há ${pred?.diasDesdeUltimaInspecao ?? 0}d'
                : 'Fechamento (3.1/2"): Aguardando inspeção em campo',
            style: TextStyle(fontSize: 10, color: colors.textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                pred?.fonteMedia ?? 'Sem histórico',
                style: TextStyle(fontSize: 10, color: colors.textMuted),
              ),
              Text(
                mediaRef != null
                    ? '${horasRodadas.toStringAsFixed(0)}h / ${mediaRef.toStringAsFixed(0)}h'
                    : '${horasRodadas.toStringAsFixed(0)}h rodadas',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: pctUso,
              minHeight: 5,
              backgroundColor: colors.border,
              valueColor: AlwaysStoppedAnimation<Color>(
                pctUso >= 0.9 ? colors.danger : (pctUso >= 0.75 ? colors.warning : colors.primaryLight),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColunaGraficoLinha(CicloRevestimento ciclo) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.innerBoxBg,
        borderRadius: BorderRadius.circular(8),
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
                  'Perfil de Espessura — ${ciclo.componenteNome}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'CPF: ${ciclo.cpf}',
                style: TextStyle(fontSize: 9.5, color: colors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          GraficoDesgaste(
            ciclo: ciclo,
            alturaGrafico: 105,
            exibirTitulo: false,
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // BLOCO 4: PREVISÃO DE TROCA E AÇÕES RÁPIDAS
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildColunaPrevisaoTroca({
    required Equipamento equipamento,
    required List<CicloRevestimento> ciclosAtivos,
    required CalculoCicloResultado? resultadoGargalo,
    required double? diasRestGargalo,
    required DateTime? dataPrevistaTroca,
    required Color badgeCor,
  }) {
    final String dataTrocaStr = dataPrevistaTroca != null ? _df.format(dataPrevistaTroca) : 'Em análise';
    final String diasStr = diasRestGargalo != null ? '≈ ${diasRestGargalo.toStringAsFixed(0)} dias' : 'Sem medições';
    final colors = AppColors.of(context);

    // Barra de progresso estimada (ex: 75% vida útil se desgastou 25%)
    double percentualVidaUtil = 1.0;
    if (diasRestGargalo != null) {
      percentualVidaUtil = (diasRestGargalo / 120.0).clamp(0.05, 1.0);
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.innerBoxBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PREVISÃO DE TROCA',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                  color: colors.textSecondary,
                ),
              ),
              Icon(Icons.calendar_month_outlined, size: 14, color: badgeCor),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            dataTrocaStr,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: badgeCor,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            diasStr,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),

          // Barra de progresso de vida útil
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: percentualVidaUtil,
              backgroundColor: colors.border,
              color: badgeCor,
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 10),

          // Botões de Ação
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => widget.onVerDetalhesEquipamento(equipamento.id),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primaryLight,
                    side: BorderSide(color: colors.primary, width: 0.9),
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                    minimumSize: const Size(0, 30),
                  ),
                  child: const Text(
                    'Ver Detalhes',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: () => widget.onAbrirModalRelatorio(equipamento, ciclosAtivos),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                tooltip: 'Relatório Técnico PDF/HTML',
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                padding: const EdgeInsets.all(6),
                style: IconButton.styleFrom(
                  backgroundColor: colors.cardSecondaryBg,
                  foregroundColor: colors.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  CicloRevestimento _criarCicloPlaceholder(Equipamento equip) {
    return CicloRevestimento(
      cpf: '${equip.codigo}010126',
      equipamentoId: equip.id,
      componenteCodigo: '01',
      componenteNome: equip.componentes.isNotEmpty ? equip.componentes.first.nome : 'Revestimento',
      dataInstalacao: DateTime.now(),
      margemDescarte: equip.margemDescartePadrao,
      medicoes: [
        Medicao(
          id: 'm0_placeholder',
          data: DateTime.now(),
          horimetro: equip.horimetroAtual,
          tipo: TipoMedicao.inicial,
          espessuras: Map<String, double>.from(equip.medidasNovasPadrao),
        ),
      ],
    );
  }
}

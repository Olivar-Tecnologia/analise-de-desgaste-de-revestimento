import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/calculo_resultado.dart';
import '../models/ciclo_revestimento.dart';
import '../models/evento_mandibula.dart';
import '../models/medicao.dart';
import '../models/registro_troca.dart';
import '../services/calculo_service.dart';
import '../services/predicao_mandibula_service.dart';
import '../theme/app_theme.dart';
import 'dialog_nova_medicao.dart';
import 'grafico_desgaste.dart';
import 'tabela_regimes.dart';

class CardRevestimento extends StatefulWidget {
  final CicloRevestimento ciclo;
  final List<RegistroTroca> historicoTrocas;
  final VoidCallback onNovaMedicao;
  final Function(String) onRemoverMedicao;
  final Function(TipoEventoMandibula tipo)? onNovoEventoMandibula;
  final Function(String eventoId)? onRemoverEventoMandibula;
  final VoidCallback onDescartar;
  final VoidCallback onExcluir;
  final bool podeEditar;

  const CardRevestimento({
    super.key,
    required this.ciclo,
    this.historicoTrocas = const [],
    required this.onNovaMedicao,
    required this.onRemoverMedicao,
    this.onNovoEventoMandibula,
    this.onRemoverEventoMandibula,
    required this.onDescartar,
    required this.onExcluir,
    this.podeEditar = false,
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
    final isMandibula = widget.ciclo.equipamentoId == 'BR-01';
    final resultado = CalculoService.calcularCiclo(widget.ciclo);
    final predicaoMandibula = isMandibula
        ? PredicaoMandibulaService.calcular(
            ciclo: widget.ciclo,
            historicoTrocas: widget.historicoTrocas,
          )
        : null;
    final statusAlertaExibir =
        predicaoMandibula?.statusAlerta ?? resultado.statusAlerta;
    final dateFormat = DateFormat('dd/MM/yyyy');
    final isAtivo = widget.ciclo.status == StatusCiclo.ativo;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: colors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isAtivo
              ? _corAlerta(
                  statusAlertaExibir,
                ).withValues(alpha: colors.isDark ? 0.35 : 0.6)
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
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
                          color: colors.isDark
                              ? const Color(0xFF93C5FD)
                              : const Color(0xFF1D4ED8),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.isDark
                                    ? const Color(0xFF374151)
                                    : const Color(0xFFE2E8F0),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _corAlerta(
                                  statusAlertaExibir,
                                ).withValues(alpha: colors.isDark ? 0.15 : 0.1),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: _corAlerta(
                                    statusAlertaExibir,
                                  ).withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                _textoAlerta(statusAlertaExibir),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _corAlerta(statusAlertaExibir),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isMandibula
                            ? 'Instalação: ${dateFormat.format(widget.ciclo.dataInstalacao)} · '
                                  '${predicaoMandibula!.totalInversoes} inversão(ões) · '
                                  '${widget.ciclo.eventosMandibula.length} registro(s) em campo'
                            : 'Instalação: ${dateFormat.format(widget.ciclo.dataInstalacao)} · '
                                  '${widget.ciclo.medicoes.length} medições registradas · '
                                  'Margem: ${widget.ciclo.margemDescarte.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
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
                              _buildMetaTag(
                                'Fab: ${widget.ciclo.fabricante}',
                                colors,
                              ),
                            if (widget.ciclo.perfil?.isNotEmpty ?? false)
                              _buildMetaTag(
                                'Perfil: ${widget.ciclo.perfil}',
                                colors,
                              ),
                            if (widget.ciclo.numeroDoc?.isNotEmpty ?? false)
                              _buildMetaTag(
                                'Doc SAP: ${widget.ciclo.numeroDoc}',
                                colors,
                              ),
                            if (widget.ciclo.horimetroInicialTractian != null)
                              _buildMetaTag(
                                'Tractian Ini: ${widget.ciclo.horimetroInicialTractian!.toStringAsFixed(0)}h',
                                colors,
                              ),
                          ],
                        ),
                      ],
                      if (widget.ciclo.observacoes?.trim().isNotEmpty ??
                          false) ...[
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

                // Menu de ações (apenas modo editor)
                if (widget.podeEditar)
                  PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: colors.textSecondary,
                    size: 20,
                  ),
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
                            Icon(
                              Icons.archive,
                              size: 16,
                              color: Color(0xFFFBBF24),
                            ),
                            SizedBox(width: 8),
                            Text('Registrar Descarte / Troca'),
                          ],
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'excluir',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete,
                            size: 16,
                            color: Color(0xFFF87171),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Excluir Revestimento',
                            style: TextStyle(color: Color(0xFFF87171)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  ),
              ],
            ),
            const SizedBox(height: 14),

            if (isMandibula && predicaoMandibula != null) ...[
              _buildConteudoMandibula(
                predicaoMandibula,
                dateFormat,
                isAtivo,
                colors,
              ),
            ] else ...[
              // Card Destaque: Ponto Crítico e Horas Restantes
              if (resultado.horasRestantes != null &&
                  resultado.pontoCritico != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _corAlerta(
                      resultado.statusAlerta,
                    ).withValues(alpha: colors.isDark ? 0.12 : 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _corAlerta(
                        resultado.statusAlerta,
                      ).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        resultado.statusAlerta == AlertaVidaUtil.critico ||
                                resultado.statusAlerta == AlertaVidaUtil.vencido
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
                ),
                const SizedBox(height: 14),
              ],

              // Resumo dos Pontos A, B, C, D
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 10,
                ),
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
                            ? Border(
                                bottom: BorderSide(
                                  color: colors.border,
                                  width: 0.8,
                                ),
                              )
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
                                color: isCritico
                                    ? colors.textPrimary
                                    : colors.textSecondary,
                                fontWeight: isCritico
                                    ? FontWeight.bold
                                    : FontWeight.normal,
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
                              color: isCritico
                                  ? _corAlerta(resultado.statusAlerta)
                                  : colors.textPrimary,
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
                onTap: () =>
                    setState(() => _mostrarTimeline = !_mostrarTimeline),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _mostrarTimeline
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Histórico de Medições (${widget.ciclo.medicoes.length})',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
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
              if (isAtivo && widget.podeEditar)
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
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildConteudoMandibula(
    PredicaoMandibulaResultado pred,
    DateFormat dateFormat,
    bool isAtivo,
    AppColors colors,
  ) {
    final cor = _corAlerta(pred.statusAlerta);
    final hrsRest = pred.horasRestantes;
    final diasRest = hrsRest != null ? hrsRest / regimeReferenciaPadrao : null;
    final dtPrev = diasRest != null
        ? pred.dataReferenciaAtual.add(
            Duration(minutes: (diasRest * 24 * 60).round()),
          )
        : null;

    final double pctUso =
        (pred.mediaHistoricaHoras != null && pred.mediaHistoricaHoras! > 0)
        ? (pred.horasRodadas / pred.mediaHistoricaHoras!).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Card destaque de predição pela média histórica
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: cor.withValues(alpha: colors.isDark ? 0.12 : 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: cor.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(
                pred.statusAlerta == AlertaVidaUtil.critico ||
                        pred.statusAlerta == AlertaVidaUtil.vencido
                    ? Icons.warning_amber_rounded
                    : Icons.autorenew,
                color: cor,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hrsRest != null
                          ? (hrsRest > 0
                                ? 'Previsão de troca: ~${hrsRest.toStringAsFixed(0)}h restantes (${diasRest!.toStringAsFixed(0)} dias a 18h/d)'
                                : 'Média histórica atingida — programar troca')
                          : 'Aguardando histórico de trocas do BR-01 para predição',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: cor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${pred.fonteMedia}${dtPrev != null ? ' · Troca prevista: ${dateFormat.format(dtPrev)}' : ''}',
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
        ),
        const SizedBox(height: 12),

        // Painel de Posição / Inversões & Último Fechamento (3.1/2")
        Container(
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _buildMetaTag(
                        pred.totalInversoes == 0
                            ? '1ª Posição (0 inversões)'
                            : 'Já invertida (${pred.totalInversoes}x)',
                        colors,
                      ),
                      if (pred.alertaInversaoProxima)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.warning.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: colors.warning.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Text(
                            'Inversão próxima',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: colors.warning,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text(
                    'Total: ${pred.horasRodadas.toStringAsFixed(0)}h · Posição atual: ${pred.horasNaPosicaoAtual.toStringAsFixed(0)}h',
                    style: TextStyle(
                      fontSize: 11,
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (pred.mediaHistoricaHoras != null) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Consumo vs. Média Histórica',
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textSecondary,
                      ),
                    ),
                    Text(
                      '${pred.horasRodadas.toStringAsFixed(0)}h / ${pred.mediaHistoricaHoras!.toStringAsFixed(0)}h (${(pctUso * 100).toStringAsFixed(0)}%)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pctUso,
                    minHeight: 7,
                    backgroundColor: colors.border,
                    valueColor: AlwaysStoppedAnimation<Color>(cor),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Icon(Icons.straighten, size: 15, color: colors.primaryLight),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      pred.ultimoFechamento != null
                          ? 'Último fechamento: ${pred.ultimoFechamento!.aberturaPolegadas ?? '3.1/2"'} · '
                                '${pred.ultimoFechamento!.statusFechamento?.label ?? ''} '
                                '(Verificado há ${pred.diasDesdeUltimaInspecao} dia(s))'
                          : 'Nenhuma verificação de fechamento (3.1/2") registrada ainda.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Timeline de eventos (Inversões e Fechamentos)
        InkWell(
          onTap: () => setState(() => _mostrarTimeline = !_mostrarTimeline),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              children: [
                Icon(
                  _mostrarTimeline
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 18,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Histórico de Inversões e Fechamento (${widget.ciclo.eventosMandibula.length})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),

        if (_mostrarTimeline) ...[
          const SizedBox(height: 6),
          _buildTimelineEventosMandibula(dateFormat, colors),
        ],

        if (isAtivo && widget.podeEditar && widget.onNovoEventoMandibula != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => widget.onNovoEventoMandibula!(
                    TipoEventoMandibula.verificacaoFechamento,
                  ),
                  icon: const Icon(Icons.straighten, size: 17),
                  label: const Text('Verificar Fechamento (3.1/2")'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.primary,
                    side: BorderSide(color: colors.primary),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => widget.onNovoEventoMandibula!(
                    TipoEventoMandibula.inversao,
                  ),
                  icon: const Icon(Icons.autorenew, size: 17),
                  label: const Text('Registrar Inversão'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.warning,
                    side: BorderSide(color: colors.warning),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildTimelineEventosMandibula(
    DateFormat dateFormat,
    AppColors colors,
  ) {
    final eventos = List<EventoMandibula>.from(widget.ciclo.eventosMandibula)
      ..sort((a, b) => b.data.compareTo(a.data));

    if (eventos.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.innerBoxBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.border),
        ),
        child: Text(
          'Nenhum evento registrado. Use os botões abaixo para lançar verificações de fechamento ou inversões.',
          style: TextStyle(fontSize: 11, color: colors.textMuted),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.innerBoxBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: eventos.map((ev) {
          final isInv = ev.tipo == TipoEventoMandibula.inversao;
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: (isInv ? colors.warning : colors.primary).withValues(
                      alpha: 0.16,
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    isInv ? 'INV' : 'APF',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: isInv ? colors.warning : colors.primaryLight,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${dateFormat.format(ev.data)} · Horímetro: ${ev.horimetro.toStringAsFixed(0)}h',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isInv
                            ? 'Inversão de mandíbula registrada'
                            : 'Abertura: ${ev.aberturaPolegadas ?? '3.1/2"'} · ${ev.statusFechamento?.label ?? ''}',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                      if (ev.observacao.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Obs: ${ev.observacao}',
                          style: TextStyle(
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.podeEditar && widget.onRemoverEventoMandibula != null)
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      size: 16,
                      color: colors.textSecondary,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => widget.onRemoverEventoMandibula!(ev.id),
                    tooltip: 'Remover registro',
                  ),
              ],
            ),
          );
        }).toList(),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: m.tipo == TipoMedicao.inicial
                        ? (colors.isDark
                              ? const Color(0xFF2563EB).withValues(alpha: 0.3)
                              : const Color(0xFFDBEAFE))
                        : (colors.isDark
                              ? const Color(0xFF10B981).withValues(alpha: 0.3)
                              : const Color(0xFFD1FAE5)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'M$idx',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: m.tipo == TipoMedicao.inicial
                          ? (colors.isDark
                                ? Colors.white
                                : const Color(0xFF1D4ED8))
                          : (colors.isDark
                                ? Colors.white
                                : const Color(0xFF047857)),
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
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            m.tipo.shortLabel,
                            style: TextStyle(
                              fontSize: 10,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'A: ${m.espessuras['A']?.toStringAsFixed(1) ?? '—'}mm  |  '
                        'B: ${m.espessuras['B']?.toStringAsFixed(1) ?? '—'}mm  |  '
                        'C: ${m.espessuras['C']?.toStringAsFixed(1) ?? '—'}mm  |  '
                        'D: ${m.espessuras['D']?.toStringAsFixed(1) ?? '—'}mm',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                      if (m.observacoes.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Obs: ${m.observacoes}',
                          style: TextStyle(
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.podeEditar &&
                    widget.ciclo.medicoes.length > 1 &&
                    m.tipo != TipoMedicao.inicial)
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      size: 16,
                      color: colors.textSecondary,
                    ),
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

import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/calculo_resultado.dart';
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../models/medicao.dart';
import 'calculo_service.dart';

class PdfService {
  /// Gera o relatório em PDF (bytes Uint8List) para o britador e seus revestimentos ativos,
  /// contendo a Página 1 (Relatório Executivo dividido em duas partes: Manto e Bojo)
  /// e a Página 2 (Memória de Cálculo e Fórmulas).
  static Future<Uint8List> gerarRelatorioPdf({
    required Equipamento equipamento,
    required List<CicloRevestimento> ciclosAtivos,
    required String inspetor,
    double regimeHorasDia = regimeReferenciaPadrao,
  }) async {
    final pdf = pw.Document();

    // Calcular os resultados de cada ciclo ativo
    final List<CalculoCicloResultado> resultados = ciclosAtivos
        .map((ciclo) => CalculoService.calcularCiclo(ciclo))
        .toList();

    // Identificar o componente gargalo do conjunto
    CalculoCicloResultado? resultadoGargalo;
    double? menorHorasGargalo;

    for (final res in resultados) {
      if (res.horasRestantes != null) {
        if (menorHorasGargalo == null ||
            res.horasRestantes! < menorHorasGargalo) {
          menorHorasGargalo = res.horasRestantes;
          resultadoGargalo = res;
        }
      }
    }

    final double horimetroAtual = equipamento.horimetroAtual;
    final String componentesNomes = equipamento.componentes
        .map((c) => c.nome)
        .join(' e ');

    // Formatação de números
    final NumberFormat nfInt = NumberFormat('#,##0', 'pt_BR');

    // ─────────────────────────────────────────────────────────────────────────
    // PÁGINA 1: RELATÓRIO EXECUTIVO DE DESGASTE (DIVIDIDO EM DUAS PARTES)
    // ─────────────────────────────────────────────────────────────────────────
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(22), // 22pt = 7.76mm
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // 1. CABEÇALHO
              _buildHeader(
                equipamento: equipamento,
                componentesNomes: componentesNomes,
                regimeHorasDia: regimeHorasDia,
                inspetor: inspetor,
              ),
              pw.SizedBox(height: 6),

              // 2. CARDS DE KPIS (Sem o Horímetro Geral)
              _buildMetricCards(
                margemDescarte: equipamento.margemDescartePadrao,
                resultados: resultados,
                resultadoGargalo: resultadoGargalo,
                regimeHorasDia: regimeHorasDia,
              ),
              pw.SizedBox(height: 5),

              // 3. AVISO / NOTICE BANNER
              _buildNoticeBanner(equipamento.margemDescartePadrao),
              pw.SizedBox(height: 6),

              // 4. CORPO PRINCIPAL: SEPARAÇÃO EM DUAS PARTES (PARTE SUPERIOR / PARTE INFERIOR)
              pw.Expanded(
                child: pw.Column(
                  children: resultados.map((res) {
                    final compNome = res.ciclo.componenteNome;
                    final pontoCritico = res.pontoCritico;
                    final horimetroComp =
                        res.ciclo.ultimaMedicao?.horimetro ??
                        res.ciclo.medicaoInicial?.horimetro;
                    final horimetroStr = horimetroComp != null
                        ? 'HORIMETRO ${horimetroComp.toStringAsFixed(0)} H'
                        : '';

                    return pw.Container(
                      margin: const pw.EdgeInsets.only(bottom: 6),
                      padding: const pw.EdgeInsets.all(5),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.white,
                        borderRadius: pw.BorderRadius.circular(5),
                        border: pw.Border.all(
                          color: PdfColors.grey300,
                          width: 0.8,
                        ),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          // Título da Seção do Componente
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            margin: const pw.EdgeInsets.only(bottom: 4),
                            decoration: pw.BoxDecoration(
                              border: pw.Border(
                                bottom: pw.BorderSide(
                                  color: PdfColor.fromHex('#2563EB'),
                                  width: 1.2,
                                ),
                              ),
                            ),
                            child: pw.Row(
                              mainAxisAlignment:
                                  pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text(
                                  '${compNome.toUpperCase()} ${horimetroStr.isNotEmpty ? "- $horimetroStr" : ""}',
                                  style: pw.TextStyle(
                                    fontSize: 8,
                                    fontWeight: pw.FontWeight.bold,
                                    color: PdfColor.fromHex('#1E3A8A'),
                                  ),
                                ),
                                if (pontoCritico != null)
                                  pw.Text(
                                    'Ponto Limitante: $pontoCritico',
                                    style: pw.TextStyle(
                                      fontSize: 6.8,
                                      fontWeight: pw.FontWeight.bold,
                                      color: PdfColor.fromHex('#DC2626'),
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          // Divisão em 2 colunas do Componente:
                          // Esquerda: Tabela Resumo + Gráfico em Linha
                          // Direita: Análise Técnica + Projeções + Recomendações
                          pw.Row(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              // Coluna da Esquerda
                              pw.Expanded(
                                flex: 5,
                                child: pw.Column(
                                  crossAxisAlignment:
                                      pw.CrossAxisAlignment.start,
                                  children: [
                                    _buildTabelaResumoComponente(
                                      res,
                                      regimeHorasDia,
                                      nfInt,
                                    ),
                                    pw.SizedBox(height: 3),
                                    _buildGraficoLinhaPdf(
                                      res,
                                      equipamento.margemDescartePadrao,
                                    ),
                                  ],
                                ),
                              ),
                              pw.SizedBox(width: 8),

                              // Coluna da Direita
                              pw.Expanded(
                                flex: 5,
                                child: pw.Column(
                                  crossAxisAlignment:
                                      pw.CrossAxisAlignment.start,
                                  children: [
                                    _buildAnaliseTecnicaComponenteBox(
                                      res,
                                      resultadoGargalo,
                                      regimeHorasDia,
                                    ),
                                    pw.SizedBox(height: 3),
                                    _buildProjecoesRegimeComponenteBox(
                                      res,
                                      regimeHorasDia,
                                    ),
                                    pw.SizedBox(height: 3),
                                    _buildRecomendacoesComponenteBox(res),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),

              // 5. RODAPÉ PÁGINA 1
              _buildFooter(
                equipamento,
                componentesNomes,
                inspetor,
                paginaStr: 'Página 1 de 2',
              ),
            ],
          );
        },
      ),
    );

    // ─────────────────────────────────────────────────────────────────────────
    // PÁGINA 2: MEMÓRIA DE CÁLCULO E FÓRMULAS
    // ─────────────────────────────────────────────────────────────────────────
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(22),
        build: (pw.Context context) {
          return _buildPagina2Formulas(
            equipamento: equipamento,
            componentesNomes: componentesNomes,
            resultados: resultados,
            regimeHorasDia: regimeHorasDia,
            inspetor: inspetor,
            nfInt: nfInt,
          );
        },
      ),
    );

    return pdf.save();
  }

  // ───────────────────────────────────────────────────────────────────────────
  // COMPONENTES DA PÁGINA 1
  // ───────────────────────────────────────────────────────────────────────────

  static pw.Widget _buildHeader({
    required Equipamento equipamento,
    required String componentesNomes,
    required double regimeHorasDia,
    required String inspetor,
  }) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final String dataHoje = dateFormat.format(DateTime.now());

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#1E293B'),
        borderRadius: pw.BorderRadius.circular(5),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                '${equipamento.nome.toUpperCase()} - ANÁLISE DE DESGASTE',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.white,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                '${equipamento.tipo == TipoEquipamento.conico ? 'Britador Cônico' : 'Britador de Mandíbula'} · Componentes: $componentesNomes',
                style: const pw.TextStyle(
                  fontSize: 7.8,
                  color: PdfColors.grey300,
                ),
              ),
            ],
          ),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#0F172A'),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'Regime: ${regimeHorasDia.toStringAsFixed(0)} h/dia',
                  style: const pw.TextStyle(
                    fontSize: 7.5,
                    color: PdfColors.white,
                  ),
                ),
                pw.Text(
                  'Inspetor: $inspetor · $dataHoje',
                  style: const pw.TextStyle(
                    fontSize: 7.5,
                    color: PdfColors.grey300,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildMetricCards({
    required double margemDescarte,
    required List<CalculoCicloResultado> resultados,
    required CalculoCicloResultado? resultadoGargalo,
    required double regimeHorasDia,
  }) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final agora = DateTime.now();

    final List<pw.Widget> cards = [
      _buildSingleMetricCard(
        titulo: 'CRITÉRIO DE DESCARTE',
        valor: '${margemDescarte.toStringAsFixed(0)}%',
        subtitulo: 'Da espessura original\n(margem de segurança)',
      ),
    ];

    for (final res in resultados) {
      final double? horas = res.horasRestantes;
      final double dias = horas != null ? horas / regimeHorasDia : 0;
      final String pt = res.pontoCritico != null
          ? ' (Ponto ${res.pontoCritico})'
          : '';
      final dataBase = res.ciclo.ultimaMedicao?.data ?? agora;
      DateTime? dtPrev;
      if (horas != null && regimeHorasDia > 0) {
        dtPrev = dataBase.add(Duration(minutes: ((dias) * 24 * 60).round()));
      }

      cards.add(
        _buildSingleMetricCard(
          titulo: 'VIDA ÚTIL - ${res.ciclo.componenteNome.toUpperCase()}$pt',
          valor: horas != null ? '~${horas.toStringAsFixed(0)} h' : 'N/D',
          subtitulo: horas != null
              ? '${dias.toStringAsFixed(0)} dias (${regimeHorasDia.toStringAsFixed(0)}h/d)\nPrevisto: ${dateFormat.format(dtPrev!)}'
              : 'Sem medições',
          destaqueCor: res.pontoCritico != null
              ? PdfColor.fromHex('#B91C1C')
              : null,
        ),
      );
    }

    final String compLimitante = resultadoGargalo != null
        ? resultadoGargalo.ciclo.componenteNome.toUpperCase()
        : 'NENHUM';

    String subGargalo = 'Determina a vida útil do\nconjunto';
    if (resultadoGargalo?.horasRestantes != null) {
      final dataBase = resultadoGargalo!.ciclo.ultimaMedicao?.data ?? agora;
      final dias = resultadoGargalo.horasRestantes! / regimeHorasDia;
      final dt = dataBase.add(Duration(minutes: (dias * 24 * 60).round()));
      subGargalo = 'Parada estimada:\n${dateFormat.format(dt)}';
    }

    cards.add(
      _buildSingleMetricCard(
        titulo: 'COMPONENTE LIMITANTE',
        valor: compLimitante,
        subtitulo: subGargalo,
        valorCor: PdfColor.fromHex('#DC2626'),
      ),
    );

    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: cards
          .map(
            (c) => pw.Expanded(
              child: pw.Container(
                margin: const pw.EdgeInsets.symmetric(horizontal: 2),
                child: c,
              ),
            ),
          )
          .toList(),
    );
  }

  static pw.Widget _buildSingleMetricCard({
    required String titulo,
    required String valor,
    required String subtitulo,
    PdfColor? destaqueCor,
    PdfColor? valorCor,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColors.grey300, width: 0.7),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Text(
            titulo,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 6.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            valor,
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: valorCor ?? destaqueCor ?? PdfColor.fromHex('#1E3A8A'),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            subtitulo,
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 5.8, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildNoticeBanner(double margemDescarte) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#FEF3C7'),
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColor.fromHex('#F59E0B'), width: 0.7),
      ),
      child: pw.Text(
        'Informe: irregularidades normais de fabricação e da incidência do material na britagem levaram à adoção de uma margem de segurança de ${margemDescarte.toStringAsFixed(0)}% sobre a espessura original como critério de descarte.',
        style: pw.TextStyle(fontSize: 6.5, color: PdfColor.fromHex('#92400E')),
      ),
    );
  }

  static pw.Widget _buildTabelaResumoComponente(
    CalculoCicloResultado res,
    double regime,
    NumberFormat nfInt,
  ) {
    final pontoCritico = res.pontoCritico;
    final dateFormat = DateFormat('dd/MM/yyyy');
    final agora = DateTime.now();

    final horimetroComp =
        res.ciclo.ultimaMedicao?.horimetro ??
        res.ciclo.medicaoInicial?.horimetro;
    final horimetroStr = horimetroComp != null
        ? 'HORIMETRO ${horimetroComp.toStringAsFixed(0)} H'
        : '';

    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColors.grey200, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'RESUMO - ${res.ciclo.componenteNome.toUpperCase()} $horimetroStr',
                style: pw.TextStyle(
                  fontSize: 7.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#1E293B'),
                ),
              ),
              if (pontoCritico != null)
                pw.Text(
                  'limitante: Ponto $pontoCritico',
                  style: pw.TextStyle(
                    fontSize: 6.2,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColor.fromHex('#DC2626'),
                  ),
                ),
            ],
          ),
          pw.SizedBox(height: 3),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey200, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.9),
              1: const pw.FlexColumnWidth(1.4),
              2: const pw.FlexColumnWidth(1.4),
              3: const pw.FlexColumnWidth(1.7),
              4: const pw.FlexColumnWidth(1.4),
              5: const pw.FlexColumnWidth(2.0),
            },
            children: [
              // Cabeçalho da Tabela
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#0F172A'),
                ),
                children: [
                  _cellHeader('Ponto'),
                  _cellHeader('Nova (mm)'),
                  _cellHeader('Atual (mm)'),
                  _cellHeader('Horas rest.'),
                  _cellHeader('Dias rest.'),
                  _cellHeader('Data Prevista'),
                ],
              ),
              // Linhas de pontos A, B, C, D
              ...pontosPadrao.map((p) {
                final pRes = res.porPonto[p];
                final isCritico = p == pontoCritico;
                final dataBase = res.ciclo.ultimaMedicao?.data ?? agora;

                final String novaStr = pRes != null
                    ? pRes.espessuraNova.toStringAsFixed(0)
                    : '-';
                final String atualStr = pRes != null
                    ? pRes.espessuraAtual.toStringAsFixed(0)
                    : '-';
                final String horasStr = pRes?.horasRestantes != null
                    ? '${nfInt.format(pRes!.horasRestantes!.round())} h'
                    : '-';
                final String diasStr = pRes?.horasRestantes != null
                    ? '${(pRes!.horasRestantes! / regime).round()} d'
                    : '-';

                String dataPrevStr = '-';
                if (pRes?.horasRestantes != null) {
                  final dt = dataBase.add(
                    Duration(
                      minutes: ((pRes!.horasRestantes! / regime) * 24 * 60)
                          .round(),
                    ),
                  );
                  dataPrevStr = dateFormat.format(dt);
                }

                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: isCritico
                        ? PdfColor.fromHex('#FEE2E2')
                        : PdfColors.white,
                  ),
                  children: [
                    _cellData(
                      p,
                      bold: isCritico,
                      color: isCritico ? PdfColor.fromHex('#B91C1C') : null,
                    ),
                    _cellData(novaStr),
                    _cellData(
                      atualStr,
                      bold: isCritico,
                      color: isCritico ? PdfColor.fromHex('#B91C1C') : null,
                    ),
                    _cellData(
                      horasStr,
                      bold: isCritico,
                      color: isCritico ? PdfColor.fromHex('#B91C1C') : null,
                    ),
                    _cellData(
                      diasStr,
                      bold: isCritico,
                      color: isCritico ? PdfColor.fromHex('#B91C1C') : null,
                    ),
                    _cellData(
                      dataPrevStr,
                      bold: isCritico,
                      color: isCritico ? PdfColor.fromHex('#B91C1C') : null,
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

  /// Gráfico em Linha (Perfil de Espessura) idêntico à página dos britadores
  static pw.Widget _buildGraficoLinhaPdf(
    CalculoCicloResultado res,
    double margemDescarte,
  ) {
    final Map<String, CalculoPontoResultado> porPonto = res.porPonto;
    if (porPonto.isEmpty) return pw.SizedBox();

    double maxEspessura = 10.0;
    for (final p in pontosPadrao) {
      final pr = porPonto[p];
      if (pr == null) continue;
      if (pr.espessuraNova > maxEspessura) maxEspessura = pr.espessuraNova;
      if (pr.espessuraAtual > maxEspessura) maxEspessura = pr.espessuraAtual;
    }
    maxEspessura *= 1.25;

    const double chartHeight = 36.0;
    final corNovo = PdfColor.fromHex('#60A5FA');
    final corAtual = PdfColor.fromHex('#34D399');
    final corLimite = PdfColor.fromHex('#EF4444');

    return pw.Container(
      padding: const pw.EdgeInsets.all(4),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F8FAFC'),
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColors.grey200, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Cabeçalho e Legenda
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Perfil de Espessura (mm)',
                style: pw.TextStyle(
                  fontSize: 6.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#1E293B'),
                ),
              ),
              pw.Row(
                children: [
                  _buildLegendaLinha('Novo (M0)', corNovo, false),
                  pw.SizedBox(width: 4),
                  _buildLegendaLinha('Atual', corAtual, false),
                  pw.SizedBox(width: 4),
                  _buildLegendaLinha('Limite Descarte', corLimite, true),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 2),

          // Área do gráfico em linha desenhado vetorialmente
          pw.Container(
            height: chartHeight,
            width: double.infinity,
            child: pw.CustomPaint(
              size: const PdfPoint(220, chartHeight),
              painter: (PdfGraphics canvas, PdfPoint size) {
                final double padX = 16.0;
                final double padY = 4.0;
                final double w = size.x - (padX * 2);
                final double h = size.y - (padY * 2);

                double getX(int i) => padX + (i / 3.0) * w;
                double getY(double v) =>
                    padY + (v / maxEspessura).clamp(0.0, 1.0) * h;

                canvas.saveContext();

                // Linhas de grade
                canvas.setStrokeColor(PdfColor.fromHex('#E2E8F0'));
                canvas.setLineWidth(0.4);
                for (int i = 1; i <= 3; i++) {
                  final y = padY + (i / 4.0) * h;
                  canvas.drawLine(padX, y, size.x - padX, y);
                }
                canvas.strokePath();

                // Linha Limite de Descarte (Vermelha Tracejada)
                canvas.setStrokeColor(corLimite);
                canvas.setLineWidth(1.0);
                canvas.setLineDashPattern([3, 2]);
                for (int i = 0; i < pontosPadrao.length; i++) {
                  final p = pontosPadrao[i];
                  final eNova = porPonto[p]?.espessuraNova ?? 0.0;
                  final lim = eNova * (margemDescarte / 100.0);
                  final x = getX(i);
                  final y = getY(lim);
                  if (i == 0) {
                    canvas.moveTo(x, y);
                  } else {
                    canvas.lineTo(x, y);
                  }
                }
                canvas.strokePath();
                canvas.setLineDashPattern([]); // Reseta tracejado

                // Linha Novo (Azul)
                canvas.setStrokeColor(corNovo);
                canvas.setLineWidth(1.6);
                for (int i = 0; i < pontosPadrao.length; i++) {
                  final p = pontosPadrao[i];
                  final eNova = porPonto[p]?.espessuraNova ?? 0.0;
                  final x = getX(i);
                  final y = getY(eNova);
                  if (i == 0) {
                    canvas.moveTo(x, y);
                  } else {
                    canvas.lineTo(x, y);
                  }
                }
                canvas.strokePath();

                // Pontos Novo (Azul)
                canvas.setFillColor(corNovo);
                for (int i = 0; i < pontosPadrao.length; i++) {
                  final p = pontosPadrao[i];
                  final eNova = porPonto[p]?.espessuraNova ?? 0.0;
                  canvas.drawEllipse(getX(i), getY(eNova), 1.8, 1.8);
                  canvas.fillPath();
                }

                // Linha Atual (Verde)
                canvas.setStrokeColor(corAtual);
                canvas.setLineWidth(1.6);
                for (int i = 0; i < pontosPadrao.length; i++) {
                  final p = pontosPadrao[i];
                  final eAtual = porPonto[p]?.espessuraAtual ?? 0.0;
                  final x = getX(i);
                  final y = getY(eAtual);
                  if (i == 0) {
                    canvas.moveTo(x, y);
                  } else {
                    canvas.lineTo(x, y);
                  }
                }
                canvas.strokePath();

                // Pontos Atual (Verde)
                canvas.setFillColor(corAtual);
                for (int i = 0; i < pontosPadrao.length; i++) {
                  final p = pontosPadrao[i];
                  final eAtual = porPonto[p]?.espessuraAtual ?? 0.0;
                  canvas.drawEllipse(getX(i), getY(eAtual), 2.0, 2.0);
                  canvas.fillPath();
                }

                canvas.restoreContext();
              },
            ),
          ),

          // Eixo X com identificação dos pontos e espessuras
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: pontosPadrao.map((p) {
                final pr = porPonto[p];
                final eNova = pr?.espessuraNova.toStringAsFixed(0) ?? '-';
                final eAtual = pr?.espessuraAtual.toStringAsFixed(0) ?? '-';
                return pw.Column(
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    pw.Text(
                      'Pt $p',
                      style: pw.TextStyle(
                        fontSize: 5.8,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColor.fromHex('#475569'),
                      ),
                    ),
                    pw.Text(
                      '$eNova | $eAtual mm',
                      style: const pw.TextStyle(
                        fontSize: 5.2,
                        color: PdfColors.grey600,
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

  static pw.Widget _buildLegendaLinha(
    String label,
    PdfColor cor,
    bool isDashed,
  ) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: 8,
          height: 1.5,
          decoration: pw.BoxDecoration(
            color: cor,
            borderRadius: pw.BorderRadius.circular(1),
          ),
        ),
        pw.SizedBox(width: 2),
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 5.5, color: PdfColors.grey700),
        ),
      ],
    );
  }

  static pw.Widget _cellHeader(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5, horizontal: 2),
      child: pw.Text(
        title,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: 6.2,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
      ),
    );
  }

  static pw.Widget _cellData(
    String text, {
    bool bold = false,
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 2),
      child: pw.Text(
        text,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: 6.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColor.fromHex('#1F2937'),
        ),
      ),
    );
  }

  static pw.Widget _buildAnaliseTecnicaComponenteBox(
    CalculoCicloResultado res,
    CalculoCicloResultado? resultadoGargalo,
    double regime,
  ) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final agora = DateTime.now();
    final pCritico = res.pontoCritico;
    final compNome = res.ciclo.componenteNome;
    final isGargalo = res == resultadoGargalo;
    final dataBase = res.ciclo.ultimaMedicao?.data ?? agora;

    String texto;
    if (res.horasRestantes != null && pCritico != null) {
      final pRes = res.porPonto[pCritico];
      final desgaste = pRes?.desgasteAcumulado ?? 0;
      final taxa = pRes?.taxaGlobal ?? 0;
      final horas = res.horasRestantes!;
      final dias = horas / regime;
      final dt = dataBase.add(Duration(minutes: (dias * 24 * 60).round()));

      texto =
          'Ponto limitante: Ponto $pCritico (desgaste de ${desgaste.toStringAsFixed(0)} mm, taxa de ${taxa.toStringAsFixed(4).replaceAll('.', ',')} mm/h). '
          'Vida útil restante estimada em ~${horas.toStringAsFixed(0)} h (~${dias.toStringAsFixed(0)} dias a ${regime.toStringAsFixed(0)} h/d), com troca prevista para ${dateFormat.format(dt)}. '
          '${isGargalo ? "Determina a parada programada do conjunto." : "Vida remanescente superior ao componente gargalo."}';
    } else {
      texto =
          'Aguardando novas medições de campo para consolidação da taxa horária.';
    }

    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColors.grey200, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'ANÁLISE TÉCNICA - ${compNome.toUpperCase()}',
            style: pw.TextStyle(
              fontSize: 7.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1E293B'),
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            texto,
            style: const pw.TextStyle(
              fontSize: 6.2,
              color: PdfColors.grey800,
              lineSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildProjecoesRegimeComponenteBox(
    CalculoCicloResultado res,
    double regimeSelecionado,
  ) {
    const List<double> regimes = regimesOperacionaisPadrao;
    final dateFormat = DateFormat('dd/MM');
    final agora = DateTime.now();
    final compNome = res.ciclo.componenteNome;
    final dataBase = res.ciclo.ultimaMedicao?.data ?? agora;
    final horas = res.horasRestantes;

    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColors.grey200, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'PROJEÇÃO DE PARADA POR REGIME - ${compNome.toUpperCase()}',
            style: pw.TextStyle(
              fontSize: 7.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#1E293B'),
            ),
          ),
          pw.SizedBox(height: 2.5),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey200, width: 0.5),
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#0F172A'),
                ),
                children: [
                  _cellHeader('Regime'),
                  _cellHeader('Dias Restantes'),
                  _cellHeader('Data Prevista'),
                ],
              ),
              ...regimes.map((regime) {
                final isSelected = regime == regimeSelecionado;
                if (horas == null) {
                  return pw.TableRow(
                    children: [
                      _cellData(
                        labelRegimeOperacional(regime),
                        bold: isSelected,
                      ),
                      _cellData('-'),
                      _cellData('-'),
                    ],
                  );
                }
                final dias = (horas / regime).round();
                final dt = dataBase.add(
                  Duration(minutes: ((horas / regime) * 24 * 60).round()),
                );
                return pw.TableRow(
                  decoration: isSelected
                      ? pw.BoxDecoration(color: PdfColor.fromHex('#EFF6FF'))
                      : null,
                  children: [
                    _cellData(labelRegimeOperacional(regime), bold: isSelected),
                    _cellData('$dias d', bold: isSelected),
                    _cellData(dateFormat.format(dt), bold: isSelected),
                  ],
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildRecomendacoesComponenteBox(CalculoCicloResultado res) {
    final String pCritico = res.pontoCritico ?? 'A';
    final String comp = res.ciclo.componenteNome;

    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColor.fromHex('#10B981'), width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'RECOMENDAÇÕES - ${comp.toUpperCase()}',
            style: pw.TextStyle(
              fontSize: 7.2,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromHex('#065F46'),
            ),
          ),
          pw.SizedBox(height: 2),
          _itemRecomendacao(
            '1. Monitorar o Ponto $pCritico nas próximas medições de ultrassom.',
          ),
          _itemRecomendacao(
            '2. Programar a troca do $comp respeitando a margem de segurança de 25%.',
          ),
          _itemRecomendacao(
            '3. Verificar o assentamento do revestimento na carcaça durante paradas.',
          ),
        ],
      ),
    );
  }

  static pw.Widget _itemRecomendacao(String texto) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.5),
      child: pw.Text(
        texto,
        style: const pw.TextStyle(fontSize: 6.2, color: PdfColors.grey800),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // COMPONENTES DA PÁGINA 2: MEMÓRIA DE CÁLCULO E FÓRMULAS
  // ───────────────────────────────────────────────────────────────────────────

  static pw.Widget _buildPagina2Formulas({
    required Equipamento equipamento,
    required String componentesNomes,
    required List<CalculoCicloResultado> resultados,
    required double regimeHorasDia,
    required String inspetor,
    required NumberFormat nfInt,
  }) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final agora = DateTime.now();

    String fmtNum(double val, {int decimals = 1, bool dropZeroDecimal = true}) {
      String s = val.toStringAsFixed(decimals);
      if (dropZeroDecimal && s.endsWith('.0')) {
        s = s.substring(0, s.length - 2);
      }
      return s.replaceAll('.', ',');
    }

    String fmtTaxa(double val) => val.toStringAsFixed(4).replaceAll('.', ',');

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        // 1. Cabeçalho Página 2
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#0F172A'),
            borderRadius: pw.BorderRadius.circular(5),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'MEMÓRIA DE CÁLCULO DETALHADA E FÓRMULAS DE DESGASTE',
                    style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.white,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Passo a passo dos cálculos dos pontos A, B, C e D dos revestimentos',
                    style: const pw.TextStyle(
                      fontSize: 7.5,
                      color: PdfColors.grey400,
                    ),
                  ),
                ],
              ),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 3,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#1E293B'),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  'Página 2 de 2',
                  style: pw.TextStyle(
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 6),

        // 2. Blocos de cálculo por componente
        pw.Expanded(
          child: pw.ListView(
            children: resultados.map((res) {
              final compNome = res.ciclo.componenteNome;
              final horimetroComp =
                  res.ciclo.ultimaMedicao?.horimetro ??
                  res.ciclo.horasAcumuladas;
              final horasAcumuladas = res.ciclo.horasAcumuladas;
              final margem = res.ciclo.margemDescarte;
              final pontoCritico = res.pontoCritico;
              final dataBase = res.ciclo.ultimaMedicao?.data ?? agora;

              return pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 6),
                padding: const pw.EdgeInsets.all(6),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  borderRadius: pw.BorderRadius.circular(5),
                  border: pw.Border.all(color: PdfColors.grey300, width: 0.8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Título do componente
                    pw.Container(
                      padding: const pw.EdgeInsets.only(bottom: 3),
                      margin: const pw.EdgeInsets.only(bottom: 5),
                      decoration: pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(
                            color: PdfColor.fromHex('#2563EB'),
                            width: 1.2,
                          ),
                        ),
                      ),
                      child: pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            'MEMÓRIA DE CÁLCULO - ${compNome.toUpperCase()}',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColor.fromHex('#1E293B'),
                            ),
                          ),
                          pw.Text(
                            'Horímetro: ${horimetroComp.toStringAsFixed(0)} h | Horas Acum.: ${horasAcumuladas.toStringAsFixed(0)} h | Margem: ${margem.toStringAsFixed(0)}%',
                            style: const pw.TextStyle(
                              fontSize: 6.8,
                              color: PdfColors.grey600,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Grid com os 4 pontos
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            children: [
                              _cardPontoFormula(
                                ponto: 'A',
                                resultadoPonto: res.porPonto['A'],
                                deltaHorimetro: horasAcumuladas,
                                margem: margem,
                                regime: regimeHorasDia,
                                dataBase: dataBase,
                                dateFormat: dateFormat,
                                nfInt: nfInt,
                                fmtNum: fmtNum,
                                fmtTaxa: fmtTaxa,
                                isCritico: pontoCritico == 'A',
                              ),
                              pw.SizedBox(height: 4),
                              _cardPontoFormula(
                                ponto: 'B',
                                resultadoPonto: res.porPonto['B'],
                                deltaHorimetro: horasAcumuladas,
                                margem: margem,
                                regime: regimeHorasDia,
                                dataBase: dataBase,
                                dateFormat: dateFormat,
                                nfInt: nfInt,
                                fmtNum: fmtNum,
                                fmtTaxa: fmtTaxa,
                                isCritico: pontoCritico == 'B',
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 6),
                        pw.Expanded(
                          child: pw.Column(
                            children: [
                              _cardPontoFormula(
                                ponto: 'C',
                                resultadoPonto: res.porPonto['C'],
                                deltaHorimetro: horasAcumuladas,
                                margem: margem,
                                regime: regimeHorasDia,
                                dataBase: dataBase,
                                dateFormat: dateFormat,
                                nfInt: nfInt,
                                fmtNum: fmtNum,
                                fmtTaxa: fmtTaxa,
                                isCritico: pontoCritico == 'C',
                              ),
                              pw.SizedBox(height: 4),
                              _cardPontoFormula(
                                ponto: 'D',
                                resultadoPonto: res.porPonto['D'],
                                deltaHorimetro: horasAcumuladas,
                                margem: margem,
                                regime: regimeHorasDia,
                                dataBase: dataBase,
                                dateFormat: dateFormat,
                                nfInt: nfInt,
                                fmtNum: fmtNum,
                                fmtTaxa: fmtTaxa,
                                isCritico: pontoCritico == 'D',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),

        // 3. Legenda das Fórmulas de Engenharia
        pw.Container(
          padding: const pw.EdgeInsets.all(5),
          margin: const pw.EdgeInsets.only(top: 4, bottom: 4),
          decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#F1F5F9'),
            borderRadius: pw.BorderRadius.circular(4),
            border: pw.Border.all(color: PdfColors.grey300, width: 0.6),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'FÓRMULAS APLICADAS',
                style: pw.TextStyle(
                  fontSize: 7.2,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#334155'),
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _itemLegendaFormula(
                          '1. Desgaste (mm): DeltaE = Enova - Eatual',
                        ),
                        _itemLegendaFormula(
                          '2. Taxa (mm/h): Td = DeltaE / Horas Acumuladas',
                        ),
                        _itemLegendaFormula(
                          '3. Limite (mm): Ld = Enova x (Margem% / 100)',
                        ),
                      ],
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _itemLegendaFormula(
                          '4. Horas rest.: Hrest = (Eatual - Ld) / Td',
                        ),
                        _itemLegendaFormula(
                          '5. Dias rest.: Drest = Hrest / Regime (h/dia)',
                        ),
                        _itemLegendaFormula(
                          '6. Data Prevista: Data Medição + Drest (dias)',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // 4. Rodapé Página 2
        _buildFooter(
          equipamento,
          componentesNomes,
          inspetor,
          paginaStr: 'Página 2 de 2',
        ),
      ],
    );
  }

  static pw.Widget _cardPontoFormula({
    required String ponto,
    required CalculoPontoResultado? resultadoPonto,
    required double deltaHorimetro,
    required double margem,
    required double regime,
    required DateTime dataBase,
    required DateFormat dateFormat,
    required NumberFormat nfInt,
    required String Function(double, {int decimals, bool dropZeroDecimal})
    fmtNum,
    required String Function(double) fmtTaxa,
    required bool isCritico,
  }) {
    final double eNovo = resultadoPonto?.espessuraNova ?? 0.0;
    final double eAtual = resultadoPonto?.espessuraAtual ?? 0.0;
    final double desgaste =
        resultadoPonto?.desgasteAcumulado ??
        (eNovo - eAtual).clamp(0.0, double.infinity);
    final double taxa =
        resultadoPonto?.taxaGlobal ??
        (deltaHorimetro > 0 ? (desgaste / deltaHorimetro) : 0.0);
    final double limite =
        resultadoPonto?.limiteDescarte ?? (eNovo * (margem / 100.0));
    final double? horasRest = resultadoPonto?.horasRestantes;
    final double? diasRest = horasRest != null ? horasRest / regime : null;

    DateTime? dataPrev;
    if (horasRest != null && regime > 0) {
      dataPrev = dataBase.add(
        Duration(minutes: ((diasRest!) * 24 * 60).round()),
      );
    }

    return pw.Container(
      padding: const pw.EdgeInsets.all(5),
      decoration: pw.BoxDecoration(
        color: isCritico
            ? PdfColor.fromHex('#FFF5F5')
            : PdfColor.fromHex('#F8FAFC'),
        border: pw.Border(
          left: pw.BorderSide(
            color: isCritico
                ? PdfColor.fromHex('#DC2626')
                : PdfColor.fromHex('#2563EB'),
            width: 3.0,
          ),
          top: const pw.BorderSide(color: PdfColors.grey200, width: 0.6),
          right: const pw.BorderSide(color: PdfColors.grey200, width: 0.6),
          bottom: const pw.BorderSide(color: PdfColors.grey200, width: 0.6),
        ),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'PONTO $ponto',
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: isCritico
                      ? PdfColor.fromHex('#B91C1C')
                      : PdfColor.fromHex('#0F172A'),
                ),
              ),
              if (isCritico)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 1,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#DC2626'),
                    borderRadius: pw.BorderRadius.circular(2),
                  ),
                  child: pw.Text(
                    'PONTO CRÍTICO',
                    style: pw.TextStyle(
                      fontSize: 5.5,
                      color: PdfColors.white,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          pw.SizedBox(height: 2),

          _linhaFormulaPasso(
            'Desgaste = ${fmtNum(eNovo)} - ${fmtNum(eAtual)} = ${fmtNum(desgaste)} mm',
          ),
          _linhaFormulaPasso(
            'Taxa = ${fmtNum(desgaste)} / ${deltaHorimetro.toStringAsFixed(0)} = ${fmtTaxa(taxa)} mm/h',
          ),
          _linhaFormulaPasso(
            'Limite = ${fmtNum(eNovo)} x ${margem.toStringAsFixed(0)}% = ${fmtNum(limite)} mm',
          ),

          if (horasRest != null && taxa > 0) ...[
            _linhaFormulaPasso(
              'Horas restantes: (${fmtNum(eAtual)} - ${fmtNum(limite)}) / ${fmtTaxa(taxa)} = ${nfInt.format(horasRest.round())} horas',
            ),
            _linhaFormulaPasso(
              'Dias restantes: ${nfInt.format(horasRest.round())} / ${regime.toStringAsFixed(0)} = ${fmtNum(diasRest!, decimals: 1)} dias; ~${diasRest.round()} dias',
            ),
            pw.SizedBox(height: 1.5),
            pw.Text(
              'Data prevista para troca: ${dateFormat.format(dataPrev!)}',
              style: pw.TextStyle(
                fontSize: 6.5,
                fontWeight: pw.FontWeight.bold,
                color: isCritico
                    ? PdfColor.fromHex('#B91C1C')
                    : PdfColor.fromHex('#1E40AF'),
              ),
            ),
          ] else ...[
            pw.Text(
              'Horas e dias restantes: Indeterminado (sem desgaste)',
              style: const pw.TextStyle(
                fontSize: 5.8,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _linhaFormulaPasso(String texto) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.2),
      child: pw.Text(
        texto,
        style: const pw.TextStyle(fontSize: 6.2, color: PdfColors.grey900),
      ),
    );
  }

  static pw.Widget _itemLegendaFormula(String texto) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.5),
      child: pw.Text(
        texto,
        style: const pw.TextStyle(fontSize: 5.8, color: PdfColors.grey700),
      ),
    );
  }

  static pw.Widget _buildFooter(
    Equipamento equipamento,
    String componentesNomes,
    String inspetor, {
    String paginaStr = 'Página 1 de 1',
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 3),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          top: pw.BorderSide(color: PdfColors.grey300, width: 0.8),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            '${equipamento.id} - ${equipamento.nome} - $componentesNomes',
            style: const pw.TextStyle(fontSize: 6.2, color: PdfColors.grey600),
          ),
          pw.Text(
            'Inspetor: $inspetor - $paginaStr',
            style: const pw.TextStyle(fontSize: 6.2, color: PdfColors.grey600),
          ),
        ],
      ),
    );
  }
}

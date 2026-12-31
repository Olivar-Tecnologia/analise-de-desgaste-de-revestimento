import 'package:intl/intl.dart';
import '../models/calculo_resultado.dart';
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../models/medicao.dart';
import 'calculo_service.dart';

class HtmlRelatorioService {
  /// Gera o documento HTML completo de 2 páginas, altamente estilizado para A4,
  /// com as exatas margens de 22pt (~7.76mm) padronizadas iguais ao PDF gerado.
  /// A Página 1 é dividida em duas partes (Superior: Manto / Inferior: Bojo),
  /// cada uma com sua tabela resumo com o horímetro da última medição de ultrassom,
  /// gráfico em linha de perfil de espessura (M0, Atual e Limite Descarte),
  /// análise técnica individual, projeções por regime e recomendações.
  /// A Página 2 contém a memória de cálculo detalhada com todas as fórmulas.
  static String gerarHtmlRelatorio({
    required Equipamento equipamento,
    required List<CicloRevestimento> ciclosAtivos,
    required String inspetor,
    double regimeHorasDia = 24.0,
  }) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final agora = DateTime.now();
    final dataHojeStr = dateFormat.format(agora);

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

    final String componentesNomes = equipamento.componentes
        .map((c) => c.nome)
        .join(' e ');

    // Helpers de formatação pt-BR
    String fNum(double? val, {int decimals = 1, bool dropZeroDecimal = true}) {
      if (val == null) return '-';
      String s = val.toStringAsFixed(decimals);
      if (dropZeroDecimal && s.endsWith('.0')) {
        s = s.substring(0, s.length - 2);
      }
      final parts = s.split('.');
      final intPart = parts[0].replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (match) => '.',
      );
      if (parts.length > 1) {
        return '$intPart,${parts[1]}';
      }
      return intPart;
    }

    String fTaxa(double? val) {
      if (val == null) return '-';
      return val.toStringAsFixed(4).replaceAll('.', ',');
    }

    // Calcula a data estimada a partir da data base da última medição
    DateTime calcularDataEstimada(
      DateTime dataBase,
      double horasRestantes,
      double regime,
    ) {
      if (regime <= 0) return dataBase;
      final dias = horasRestantes / regime;
      final minutosTotais = (dias * 24 * 60).round();
      return dataBase.add(Duration(minutes: minutosTotais));
    }

    // Montar os KPIs Iniciais (Sem o Horímetro Geral, pois cada componente possui o seu horímetro próprio)
    final List<Map<String, String>> initialKpis = [];

    initialKpis.add({
      'titulo': 'CRITÉRIO DE DESCARTE',
      'valor': '${fNum(equipamento.margemDescartePadrao, decimals: 0)}%',
      'subtitulo': 'Da espessura original<br>(margem de segurança)',
    });

    for (final res in resultados) {
      final double? horas = res.horasRestantes;
      final dataBase = res.ciclo.ultimaMedicao?.data ?? agora;
      String subtitulo;
      String valor;

      if (horas != null) {
        final double dias = horas / regimeHorasDia;
        final dataPrev = calcularDataEstimada(dataBase, horas, regimeHorasDia);
        valor = '~${fNum(horas, decimals: 0)} h';
        subtitulo =
            '${fNum(dias, decimals: 0)} dias (${fNum(regimeHorasDia, decimals: 0)}h/dia)<br><b>Troca: ${dateFormat.format(dataPrev)}</b>';
      } else {
        valor = 'N/D';
        subtitulo = 'Sem medições';
      }

      final String pt = res.pontoCritico != null
          ? ' (${res.pontoCritico})'
          : '';
      initialKpis.add({
        'titulo': 'VIDA ÚTIL — ${res.ciclo.componenteNome.toUpperCase()}$pt',
        'valor': valor,
        'subtitulo': subtitulo,
      });
    }

    final String compLimitante = resultadoGargalo != null
        ? resultadoGargalo.ciclo.componenteNome.toUpperCase()
        : 'NENHUM';

    String subGargalo = 'Determina a vida útil do conjunto';
    if (resultadoGargalo != null && menorHorasGargalo != null) {
      final dataBase = resultadoGargalo.ciclo.ultimaMedicao?.data ?? agora;
      final dataPrev = calcularDataEstimada(
        dataBase,
        menorHorasGargalo,
        regimeHorasDia,
      );
      subGargalo =
          'Ponto limitante: ${resultadoGargalo.pontoCritico ?? "C"}<br><b>Parada estimada: ${dateFormat.format(dataPrev)}</b>';
    }

    initialKpis.add({
      'titulo': 'COMPONENTE LIMITANTE',
      'valor': compLimitante,
      'subtitulo': subGargalo,
    });

    // Helper para gerar o gráfico em linha vetorial (SVG)
    String gerarSvgGraficoLinha(
      CalculoCicloResultado res,
      double margemDescarte,
    ) {
      final porPonto = res.porPonto;
      double maxEsp = 10.0;
      for (final p in pontosPadrao) {
        final pr = porPonto[p];
        if (pr == null) continue;
        if (pr.espessuraNova > maxEsp) maxEsp = pr.espessuraNova;
        if (pr.espessuraAtual > maxEsp) maxEsp = pr.espessuraAtual;
      }
      maxEsp *= 1.25;

      const double svgW = 280.0;
      const double svgH = 68.0;
      const double padX = 26.0;
      const double padYTop = 12.0;
      const double padYBottom = 16.0;
      final double plotW = svgW - (padX * 2);
      final double plotH = svgH - padYTop - padYBottom;

      double getX(int i) => padX + (i / 3.0) * plotW;
      double getY(double v) =>
          padYTop + (1.0 - (v / maxEsp).clamp(0.0, 1.0)) * plotH;

      final List<String> ptsLimite = [];
      final List<String> ptsNovo = [];
      final List<String> ptsAtual = [];
      final List<String> circlesNovo = [];
      final List<String> circlesAtual = [];
      final List<String> labelsX = [];

      for (int i = 0; i < pontosPadrao.length; i++) {
        final p = pontosPadrao[i];
        final pr = porPonto[p];
        final eNova = pr?.espessuraNova ?? 0.0;
        final eAtual = pr?.espessuraAtual ?? 0.0;
        final lim = eNova * (margemDescarte / 100.0);

        final x = getX(i);
        final yLim = getY(lim);
        final yNova = getY(eNova);
        final yAtual = getY(eAtual);

        ptsLimite.add('${x.toStringAsFixed(1)},${yLim.toStringAsFixed(1)}');
        ptsNovo.add('${x.toStringAsFixed(1)},${yNova.toStringAsFixed(1)}');
        ptsAtual.add('${x.toStringAsFixed(1)},${yAtual.toStringAsFixed(1)}');

        circlesNovo.add(
          '<circle cx="${x.toStringAsFixed(1)}" cy="${yNova.toStringAsFixed(1)}" r="2.8" fill="#60a5fa" />'
          '<text x="${x.toStringAsFixed(1)}" y="${(yNova - 3.5).toStringAsFixed(1)}" font-size="6" font-weight="bold" fill="#2563eb" text-anchor="middle">${eNova.toStringAsFixed(0)}mm</text>',
        );

        circlesAtual.add(
          '<circle cx="${x.toStringAsFixed(1)}" cy="${yAtual.toStringAsFixed(1)}" r="3.2" fill="#34d399" />'
          '<text x="${x.toStringAsFixed(1)}" y="${(yAtual + 8.5).toStringAsFixed(1)}" font-size="6" font-weight="bold" fill="#059669" text-anchor="middle">${eAtual.toStringAsFixed(0)}mm</text>',
        );

        labelsX.add(
          '<text x="${x.toStringAsFixed(1)}" y="${(svgH - 2).toStringAsFixed(1)}" font-size="6.8" font-weight="bold" fill="#64748b" text-anchor="middle">Ponto $p</text>',
        );
      }

      final gridLines = StringBuffer();
      for (int i = 1; i <= 3; i++) {
        final y = padYTop + (i / 4.0) * plotH;
        gridLines.write(
          '<line x1="$padX" y1="${y.toStringAsFixed(1)}" x2="${(svgW - padX).toStringAsFixed(1)}" y2="${y.toStringAsFixed(1)}" stroke="#e2e8f0" stroke-width="0.6" stroke-dasharray="2,2"/>',
        );
      }

      return '''
      <div class="line-chart-card">
        <div class="line-chart-header">
          <span class="line-chart-title">Perfil de Espessura (mm)</span>
          <div class="line-chart-legend">
            <span><span class="legend-line legend-novo"></span>Novo (M0)</span>
            <span><span class="legend-line legend-atual"></span>Atual</span>
            <span><span class="legend-line legend-limite"></span>Limite Descarte</span>
          </div>
        </div>
        <svg viewBox="0 0 $svgW $svgH" class="line-chart-svg">
          $gridLines
          <polyline points="${ptsLimite.join(' ')}" fill="none" stroke="#ef4444" stroke-width="1.2" stroke-dasharray="3,2" />
          <polyline points="${ptsNovo.join(' ')}" fill="none" stroke="#60a5fa" stroke-width="2" />
          <polyline points="${ptsAtual.join(' ')}" fill="none" stroke="#34d399" stroke-width="2" />
          ${circlesNovo.join('')}
          ${circlesAtual.join('')}
          ${labelsX.join('')}
        </svg>
      </div>
      ''';
    }

    // Montar buffer HTML
    final buffer = StringBuffer();

    buffer.write('''<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Relatório Técnico de Desgaste - ${equipamento.id}</title>
  <style>
    /* Definição de Página A4 idêntica ao PDF (22pt = 7.76mm) */
    @page {
      size: A4 portrait;
      margin: 7.76mm;
    }

    * {
      box-sizing: border-box;
      margin: 0;
      padding: 0;
    }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
      background-color: #0b0d11;
      color: #1f2937;
      padding: 0 0 24px 0;
      -webkit-font-smoothing: antialiased;
    }

    /* Navbar Compacta no Topo (Oculta na Impressão) */
    .top-actions-bar {
      position: sticky;
      top: 0;
      z-index: 1000;
      height: 44px;
      background: rgba(26, 29, 35, 0.96);
      backdrop-filter: blur(8px);
      border-bottom: 1.5px solid #2563eb;
      padding: 0 16px;
      margin-bottom: 14px;
      display: flex;
      flex-wrap: nowrap;
      justify-content: space-between;
      align-items: center;
      gap: 12px;
      box-shadow: 0 2px 10px rgba(0,0,0,0.45);
      overflow-x: auto;
    }
    .top-actions-info {
      color: #e5e7eb;
      font-size: 12px;
      display: flex;
      align-items: center;
      gap: 8px;
      white-space: nowrap;
    }
    .top-badge {
      background: #2563eb;
      color: #fff;
      padding: 2px 7px;
      border-radius: 4px;
      font-weight: 700;
      font-size: 10.5px;
      letter-spacing: 0.3px;
    }
    .top-tip {
      color: #9ca3af;
      font-size: 11px;
    }
    .top-buttons {
      display: flex;
      align-items: center;
      gap: 6px;
      flex-shrink: 0;
    }
    .zoom-group {
      display: inline-flex;
      align-items: center;
      background: #111318;
      border: 1px solid #2d333f;
      border-radius: 5px;
      padding: 1px;
      margin-right: 4px;
    }
    .zoom-btn {
      background: transparent;
      color: #e5e7eb;
      border: none;
      cursor: pointer;
      font-size: 12px;
      font-weight: 700;
      padding: 3px 7px;
      border-radius: 4px;
    }
    .zoom-btn:hover {
      background: #2563eb;
      color: #fff;
    }
    .zoom-label {
      color: #93c5fd;
      font-size: 11px;
      font-weight: 700;
      min-width: 38px;
      text-align: center;
      cursor: pointer;
    }
    .navbar-restore-btn {
      display: none;
      position: fixed;
      top: 10px;
      right: 12px;
      z-index: 1001;
      background: #1a1d23;
      color: #e5e7eb;
      border: 1px solid #2563eb;
      border-radius: 6px;
      padding: 5px 10px;
      font-size: 11px;
      font-weight: 600;
      cursor: pointer;
      box-shadow: 0 2px 8px rgba(0,0,0,0.4);
    }
    .pages-wrapper {
      transform-origin: top center;
    }
    @media (max-width: 820px) {
      .top-tip { display: none; }
    }
    .btn {
      cursor: pointer;
      border: none;
      border-radius: 5px;
      padding: 5px 10px;
      font-size: 11.5px;
      font-weight: 600;
      display: inline-flex;
      align-items: center;
      gap: 5px;
      white-space: nowrap;
      transition: all 0.15s ease;
    }
    .btn-primary {
      background: #2563eb;
      color: #ffffff;
    }
    .btn-primary:hover {
      background: #1d4ed8;
    }
    .btn-success {
      background: #10b981;
      color: #ffffff;
    }
    .btn-success:hover {
      background: #059669;
    }
    .btn-secondary {
      background: #374151;
      color: #f3f4f6;
    }
    .btn-secondary:hover {
      background: #4b5563;
    }

    /* Folha A4 na Tela (Exatamente 210mm x 297mm com 7.76mm de margem = 22pt) */
    .page-container {
      width: 210mm;
      min-height: 297mm;
      margin: 0 auto 20px auto;
      background: #ffffff;
      padding: 7.76mm; /* Exatamente 22pt de margem, igual ao PDF */
      box-shadow: 0 4px 20px rgba(0,0,0,0.4);
      position: relative;
    }

    /* Quebra de Página para Impressão */
    .page-break {
      page-break-before: always;
      break-before: page;
    }

    /* Cabeçalho do Relatório - Ocupa 100% da largura útil */
    .report-header {
      background: #1e293b;
      color: #ffffff;
      border-radius: 5px;
      padding: 8px 12px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 6px;
      width: 100%;
    }
    .report-title-main {
      font-size: 12px;
      font-weight: 800;
      letter-spacing: 0.3px;
      color: #ffffff;
    }
    .report-title-sub {
      font-size: 8px;
      color: #cbd5e1;
      margin-top: 1px;
    }
    .header-meta-card {
      background: #0f172a;
      padding: 4px 8px;
      border-radius: 4px;
      font-size: 7.8px;
      line-height: 1.35;
      color: #cbd5e1;
      text-align: right;
    }
    .header-meta-card b {
      color: #ffffff;
    }

    /* Grid de KPIs - Flex horizontal ocupando 100% da largura */
    .kpi-section-title {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 3px;
    }
    .kpi-section-title span {
      font-size: 8px;
      font-weight: bold;
      color: #64748b;
      text-transform: uppercase;
    }
    .kpi-grid {
      display: flex;
      gap: 5px;
      margin-bottom: 6px;
      width: 100%;
    }
    .kpi-card {
      flex: 1;
      min-width: 0;
      background: #ffffff;
      border: 1px solid #cbd5e1;
      border-radius: 5px;
      padding: 5px 4px;
      text-align: center;
      position: relative;
      transition: border-color 0.2s;
    }
    .kpi-card:hover {
      border-color: #64748b;
    }
    .kpi-title {
      font-size: 6.8px;
      font-weight: 700;
      color: #475569;
      text-transform: uppercase;
      margin-bottom: 2px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .kpi-value {
      font-size: 12px;
      font-weight: 800;
      color: #1e3a8a;
      line-height: 1.15;
      margin-bottom: 2px;
    }
    .kpi-sub {
      font-size: 6.5px;
      color: #64748b;
      line-height: 1.25;
    }
    .kpi-delete-btn {
      position: absolute;
      top: 3px;
      right: 3px;
      background: #ef4444;
      color: white;
      border: none;
      border-radius: 50%;
      width: 14px;
      height: 14px;
      font-size: 9px;
      line-height: 1;
      cursor: pointer;
      display: none;
      align-items: center;
      justify-content: center;
    }
    .kpi-card:hover .kpi-delete-btn {
      display: flex;
    }

    /* Banner Informativo - 100% de largura */
    .notice-banner {
      background: #fef3c7;
      border: 1px solid #f59e0b;
      border-radius: 4px;
      padding: 4px 8px;
      font-size: 7px;
      color: #92400e;
      margin-bottom: 6px;
      line-height: 1.35;
      width: 100%;
    }

    /* ═══════════════════════════════════════════════════════════════ */
    /* SEÇÕES DIVIDIDAS POR COMPONENTE (PARTE SUPERIOR / INFERIOR)    */
    /* ═══════════════════════════════════════════════════════════════ */
    .component-section {
      background: #ffffff;
      border: 1px solid #cbd5e1;
      border-radius: 5px;
      padding: 6px 8px;
      margin-bottom: 6px;
      width: 100%;
    }
    .component-section-header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      border-bottom: 1.5px solid #2563eb;
      padding-bottom: 3px;
      margin-bottom: 5px;
    }
    .component-section-title {
      font-size: 8.5px;
      font-weight: 800;
      color: #1e3a8a;
      text-transform: uppercase;
      letter-spacing: 0.2px;
    }
    .component-section-tag {
      font-size: 7.2px;
      font-weight: bold;
      color: #dc2626;
    }

    .component-columns {
      display: flex;
      gap: 8px;
      width: 100%;
    }
    .comp-col-left, .comp-col-right {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      gap: 4px;
    }

    /* Tabelas e Caixas de Conteúdo */
    .box-container {
      background: #ffffff;
      border: 1px solid #e2e8f0;
      border-radius: 4px;
      padding: 4px 6px;
      width: 100%;
    }
    .box-title {
      font-size: 7.8px;
      font-weight: 700;
      color: #1e293b;
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 3px;
      border-bottom: 1px solid #f1f5f9;
      padding-bottom: 2px;
    }

    table.data-table {
      width: 100%;
      border-collapse: collapse;
      font-size: 7px;
      text-align: center;
    }
    table.data-table th {
      background: #0f172a;
      color: #ffffff;
      padding: 3px 2px;
      font-weight: 600;
      border: 1px solid #cbd5e1;
    }
    table.data-table td {
      padding: 2.8px 2px;
      border: 1px solid #e2e8f0;
      color: #1e293b;
    }
    table.data-table tr.row-critico td {
      background: #fee2e2;
      font-weight: bold;
      color: #b91c1c;
    }

    /* Card do Gráfico em Linha (Perfil de Espessura) */
    .line-chart-card {
      background: #f8fafc;
      border: 1px solid #e2e8f0;
      border-radius: 4px;
      padding: 4px 6px;
      margin-top: 2px;
    }
    .line-chart-header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 2px;
    }
    .line-chart-title {
      font-size: 7.2px;
      font-weight: 700;
      color: #1e293b;
    }
    .line-chart-legend {
      display: flex;
      gap: 6px;
      font-size: 6.2px;
      color: #64748b;
      align-items: center;
    }
    .legend-line {
      display: inline-block;
      width: 10px;
      height: 2px;
      vertical-align: middle;
      margin-right: 2px;
    }
    .legend-novo {
      background: #60a5fa;
    }
    .legend-atual {
      background: #34d399;
    }
    .legend-limite {
      background: #ef4444;
      height: 0;
      border-top: 1.5px dashed #ef4444;
    }
    .line-chart-svg {
      width: 100%;
      height: 60px;
      display: block;
    }

    /* Análise Técnica e Recomendações */
    .prose-text {
      font-size: 7px;
      line-height: 1.35;
      color: #334155;
    }
    .recommendations-box {
      border-color: #10b981;
      background: #f0fdf4;
    }
    .recommendations-box .box-title {
      color: #065f46;
    }
    .recommendations-box ol {
      padding-left: 12px;
      font-size: 6.8px;
      line-height: 1.35;
      color: #1e293b;
    }

    /* Rodapé */
    .report-footer {
      border-top: 1px solid #cbd5e1;
      padding-top: 4px;
      display: flex;
      justify-content: space-between;
      font-size: 6.8px;
      color: #64748b;
      margin-top: 4px;
      width: 100%;
    }

    /* ───────────────────────────────────────────────────────────── */
    /* PÁGINA 2: MEMÓRIA DE CÁLCULO E FÓRMULAS                      */
    /* ───────────────────────────────────────────────────────────── */
    .page-2-header {
      background: #0f172a;
      color: #ffffff;
      border-radius: 5px;
      padding: 8px 12px;
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 8px;
      width: 100%;
    }
    .page-2-title {
      font-size: 11px;
      font-weight: 800;
      color: #ffffff;
    }
    .page-2-sub {
      font-size: 7.8px;
      color: #94a3b8;
    }

    .formulas-comp-card {
      background: #ffffff;
      border: 1px solid #cbd5e1;
      border-radius: 6px;
      padding: 7px 9px;
      margin-bottom: 8px;
      width: 100%;
    }
    .formulas-comp-title {
      font-size: 9px;
      font-weight: 800;
      color: #1e293b;
      margin-bottom: 6px;
      padding-bottom: 2px;
      border-bottom: 1.5px solid #2563eb;
      display: flex;
      justify-content: space-between;
    }
    .formulas-comp-meta {
      font-size: 7.5px;
      font-weight: normal;
      color: #64748b;
    }

    .points-formulas-grid {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 6px;
    }
    .point-formula-box {
      background: #f8fafc;
      border: 1px solid #e2e8f0;
      border-left: 3.5px solid #2563eb;
      border-radius: 4px;
      padding: 6px 8px;
      font-family: inherit;
    }
    .point-formula-box.critico {
      border-left-color: #dc2626;
      background: #fff5f5;
    }
    .point-formula-title {
      font-size: 9px;
      font-weight: 800;
      color: #0f172a;
      margin-bottom: 3px;
      display: flex;
      justify-content: space-between;
    }
    .point-formula-title .badge-critico {
      background: #dc2626;
      color: white;
      font-size: 6.8px;
      padding: 1px 4px;
      border-radius: 3px;
    }

    .formula-step {
      font-size: 7.5px;
      color: #1e293b;
      margin-bottom: 2px;
      line-height: 1.35;
    }
    .formula-step b {
      color: #0f172a;
    }
    .formula-step.data-destaque {
      margin-top: 4px;
      padding-top: 3px;
      border-top: 1px dashed #cbd5e1;
      color: #1e40af;
      font-weight: 700;
    }
    .formula-step.data-destaque.critico-text {
      color: #b91c1c;
    }

    /* Caixa Resumo das Fórmulas de Engenharia */
    .engineering-legend-box {
      background: #f1f5f9;
      border: 1px solid #cbd5e1;
      border-radius: 5px;
      padding: 6px 10px;
      margin-top: 6px;
      width: 100%;
    }
    .engineering-legend-title {
      font-size: 8px;
      font-weight: 700;
      color: #334155;
      margin-bottom: 3px;
    }
    .engineering-legend-list {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 3px 12px;
      font-size: 7px;
      color: #475569;
      line-height: 1.35;
    }

    /* Regras de Impressão A4 - Margem idêntica ao PDF (7.76mm) */
    @media print {
      @page {
        size: A4 portrait;
        margin: 7.76mm !important;
      }
      html, body {
        background: #ffffff !important;
        margin: 0 !important;
        padding: 0 !important;
        width: 100% !important;
      }
      .no-print {
        display: none !important;
      }
      .pages-wrapper {
        zoom: 1 !important;
      }
      .page-container {
        width: 100% !important;
        max-width: 100% !important;
        min-height: auto !important;
        margin: 0 !important;
        padding: 0 !important;
        box-shadow: none !important;
        border: none !important;
      }
      .page-break {
        page-break-before: always !important;
        break-before: page !important;
      }
      * {
        -webkit-print-color-adjust: exact !important;
        print-color-adjust: exact !important;
      }
    }
  </style>
</head>
<body>

  <!-- NAVBAR COMPACTA NO TOPO (OCULTA AO IMPRIMIR) -->
  <nav class="top-actions-bar no-print" id="editor-navbar">
    <div class="top-actions-info">
      <span class="top-badge">✏️ MODO EDIÇÃO</span>
      <span class="top-tip">Clique em qualquer texto ou tabela para editar</span>
    </div>
    <div class="top-buttons">
      <div class="zoom-group" title="Zoom somente nas páginas do relatório">
        <button class="zoom-btn" onclick="alterarZoom(-0.1)" title="Diminuir zoom">−</button>
        <span class="zoom-label" id="zoom-label" onclick="resetarZoom()" title="Voltar para 100%">100%</span>
        <button class="zoom-btn" onclick="alterarZoom(0.1)" title="Aumentar zoom">+</button>
      </div>
      <button class="btn btn-secondary" onclick="adicionarKpi()">
        ➕ KPI
      </button>
      <button class="btn btn-success" onclick="salvarComoArquivoHtml()">
        💾 Baixar HTML
      </button>
      <button class="btn btn-primary" onclick="window.print()">
        🖨️ Imprimir / PDF
      </button>
      <button class="btn btn-secondary" onclick="alternarNavbar(false)" title="Ocultar barra">
        ✕
      </button>
    </div>
  </nav>
  <button class="navbar-restore-btn no-print" id="navbar-restore-btn" onclick="alternarNavbar(true)">
    ✏️ Mostrar Barra
  </button>

  <div id="report-pages" class="pages-wrapper">

  <!-- ═══════════════════════════════════════════════════════════════ -->
  <!-- PÁGINA 1: RELATÓRIO EXECUTIVO DE DESGASTE                       -->
  <!-- ═══════════════════════════════════════════════════════════════ -->
  <div class="page-container" id="pagina-1">
    
    <!-- 1. CABEÇALHO -->
    <div class="report-header">
      <div>
        <div class="report-title-main" contenteditable="true">
          ${equipamento.nome} — ANÁLISE DE DESGASTE
        </div>
        <div class="report-title-sub" contenteditable="true">
          ${equipamento.tipo == TipoEquipamento.conico ? 'Britador Cônico' : 'Britador de Mandíbula'} · Componentes de Desgaste: $componentesNomes
        </div>
      </div>
      <div class="header-meta-card" contenteditable="true">
        <div>Regime Operacional: <b>${fNum(regimeHorasDia, decimals: 0)} h/dia</b></div>
        <div>Inspetor Técnico: <b>$inspetor</b></div>
        <div>Data do Relatório: <b>$dataHojeStr</b></div>
      </div>
    </div>

    <!-- 2. SEÇÃO DE KPIS (EDITÁVEL, ADICIONAR E EXCLUIR) -->
    <div class="kpi-section-title no-print">
      <span>Indicadores de Desempenho (KPIs) — Passe o mouse para excluir ou clique no texto para alterar</span>
      <button class="btn btn-secondary" style="padding: 2px 8px; font-size: 10px;" onclick="adicionarKpi()">+ Adicionar KPI</button>
    </div>
    
    <div class="kpi-grid" id="kpi-container">
''');

    for (int i = 0; i < initialKpis.length; i++) {
      final kpi = initialKpis[i];
      buffer.write('''
      <div class="kpi-card" id="kpi-card-$i">
        <button class="kpi-delete-btn no-print" onclick="removerKpi(this)" title="Excluir este KPI">×</button>
        <div class="kpi-title" contenteditable="true">${kpi['titulo']}</div>
        <div class="kpi-value" contenteditable="true">${kpi['valor']}</div>
        <div class="kpi-sub" contenteditable="true">${kpi['subtitulo']}</div>
      </div>
''');
    }

    buffer.write('''
    </div>

    <!-- 4. CORPO DIVIDIDO EM DUAS PARTES (PARTE DE CIMA: COMPONENTE 1, PARTE DE BAIXO: COMPONENTE 2) -->
''');

    const List<double> regimesTabela = regimesOperacionaisPadrao;

    for (int i = 0; i < resultados.length; i++) {
      final res = resultados[i];
      final compNome = res.ciclo.componenteNome;
      final pontoCritico = res.pontoCritico;
      final dataBase = res.ciclo.ultimaMedicao?.data ?? agora;
      final horimetroUltimaMedicao =
          res.ciclo.ultimaMedicao?.horimetro ??
          res.ciclo.medicaoInicial?.horimetro;
      final String horimetroStr = horimetroUltimaMedicao != null
          ? 'HORIMETRO ${fNum(horimetroUltimaMedicao, decimals: 0)} H'
          : '';

      final double? horasComp = res.horasRestantes;
      final double diasComp = horasComp != null
          ? horasComp / regimeHorasDia
          : 0;
      final DateTime dtPrevComp = horasComp != null
          ? calcularDataEstimada(dataBase, horasComp, regimeHorasDia)
          : agora;

      // Análise Técnica específica do componente
      final pResCritico = pontoCritico != null
          ? res.porPonto[pontoCritico]
          : null;
      final double desgasteCritico = pResCritico?.desgasteAcumulado ?? 0;
      final double taxaCritica = pResCritico?.taxaGlobal ?? 0;
      final bool isGargalo = res == resultadoGargalo;

      String analiseTextoComp;
      if (horasComp != null && pontoCritico != null) {
        analiseTextoComp =
            'O desgaste no <b>$compNome</b> tem como ponto limitante o <b>Ponto $pontoCritico</b> '
            '(desgaste de ${fNum(desgasteCritico)} mm e taxa de ${fTaxa(taxaCritica)} mm/h). '
            'A vida remanescente estimada é de <b>~${fNum(horasComp, decimals: 0)} h</b> (≈ <b>${fNum(diasComp, decimals: 0)} dias</b> a ${fNum(regimeHorasDia, decimals: 0)} h/dia), '
            'com previsão de substituição para <b>${dateFormat.format(dtPrevComp)}</b>. '
            '${isGargalo ? "<b>Atenção:</b> Este componente é o limitante do conjunto e determina a próxima parada técnica do britador." : "Apresenta vida útil superior ao componente gargalo."}';
      } else {
        analiseTextoComp =
            'Aguardando medições subsequentes para consolidação da taxa de desgaste horário do $compNome.';
      }

      buffer.write('''
    <!-- SEÇÃO DO COMPONENTE: ${compNome.toUpperCase()} -->
    <div class="component-section">
      <div class="component-section-header">
        <span class="component-section-title" contenteditable="true">${compNome.toUpperCase()} ${horimetroStr.isNotEmpty ? "— $horimetroStr" : ""}</span>
        ${pontoCritico != null ? '<span class="component-section-tag" contenteditable="true">limitante: Ponto $pontoCritico</span>' : ''}
      </div>

      <div class="component-columns">
        
        <!-- COLUNA DA ESQUERDA: TABELA RESUMO + GRÁFICO EM LINHA -->
        <div class="comp-col-left">
          <div class="box-container">
            <div class="box-title" contenteditable="true">
              <span>RESUMO — ${compNome.toUpperCase()} $horimetroStr</span>
            </div>
            <table class="data-table">
              <thead>
                <tr>
                  <th>Ponto</th>
                  <th>Nova</th>
                  <th>Atual</th>
                  <th>Horas rest.</th>
                  <th>Dias rest.</th>
                  <th>Data Prevista</th>
                </tr>
              </thead>
              <tbody>
''');

      for (final p in pontosPadrao) {
        final pRes = res.porPonto[p];
        final isCritico = p == pontoCritico;
        final rowClass = isCritico ? 'class="row-critico"' : '';

        final novaStr = pRes != null ? '${fNum(pRes.espessuraNova)} mm' : '-';
        final atualStr = pRes != null ? '${fNum(pRes.espessuraAtual)} mm' : '-';
        final horasStr = pRes?.horasRestantes != null
            ? '${fNum(pRes!.horasRestantes, decimals: 0)} h'
            : '-';
        final diasStr = pRes?.horasRestantes != null
            ? '${fNum(pRes!.horasRestantes! / regimeHorasDia, decimals: 0)} d'
            : '-';

        String dataPrevStr = '-';
        if (pRes?.horasRestantes != null) {
          final dt = calcularDataEstimada(
            dataBase,
            pRes!.horasRestantes!,
            regimeHorasDia,
          );
          dataPrevStr = dateFormat.format(dt);
        }

        buffer.write('''
                <tr $rowClass>
                  <td contenteditable="true"><b>$p</b></td>
                  <td contenteditable="true">$novaStr</td>
                  <td contenteditable="true">$atualStr</td>
                  <td contenteditable="true">$horasStr</td>
                  <td contenteditable="true">$diasStr</td>
                  <td contenteditable="true"><b>$dataPrevStr</b></td>
                </tr>
''');
      }

      buffer.write('''
              </tbody>
            </table>

            <!-- Gráfico em Linha Perfil de Espessura -->
            ${gerarSvgGraficoLinha(res, equipamento.margemDescartePadrao)}
          </div>
        </div>

        <!-- COLUNA DA DIREITA: ANÁLISE, PROJEÇÕES E RECOMENDAÇÕES DO COMPONENTE -->
        <div class="comp-col-right">
          
          <!-- Análise Técnica do Componente -->
          <div class="box-container">
            <div class="box-title" contenteditable="true">ANÁLISE TÉCNICA DE DESGASTE</div>
            <div class="prose-text" contenteditable="true">
              $analiseTextoComp
            </div>
          </div>

          <!-- Projeções de Parada por Regime do Componente -->
          <div class="box-container">
            <div class="box-title" contenteditable="true">PROJEÇÕES DE PARADA POR REGIME</div>
            <table class="data-table">
              <thead>
                <tr>
                  <th>Regime</th>
                  <th>Dias Restantes</th>
                  <th>Data Prevista de Troca</th>
                </tr>
              </thead>
              <tbody>
''');

      if (horasComp != null) {
        for (final reg in regimesTabela) {
          final dias = horasComp / reg;
          final dt = calcularDataEstimada(dataBase, horasComp, reg);
          final isSelectedRegime = reg == regimeHorasDia;
          final rowStyle = isSelectedRegime
              ? 'style="background: #eff6ff; font-weight: bold;"'
              : '';

          buffer.write('''
                <tr $rowStyle>
                  <td contenteditable="true">${labelRegimeOperacional(reg, comBarraDia: true)}</td>
                  <td contenteditable="true">${fNum(dias, decimals: 1)} dias (≈ ${fNum(dias, decimals: 0)} d)</td>
                  <td contenteditable="true"><b>${dateFormat.format(dt)}</b></td>
                </tr>
''');
        }
      } else {
        buffer.write(
          '<tr><td colspan="3">Aguardando medições de campo</td></tr>',
        );
      }

      buffer.write('''
              </tbody>
            </table>
          </div>

          <!-- Recomendações Operacionais do Componente -->
          <div class="box-container recommendations-box">
            <div class="box-title" contenteditable="true">RECOMENDAÇÕES OPERACIONAIS</div>
            <ol contenteditable="true">
              <li>Acompanhar a evolução das espessuras com foco prioritário no Ponto ${pontoCritico ?? 'crítico'} do $compNome.</li>
              <li>Alinhar a requisição e a parada com a manutenção preventiva para a data prevista indicada (${horasComp != null ? dateFormat.format(dtPrevComp) : 'a definir'}).</li>
              <li>Inspecionar a estabilidade da carcaça e a câmara de britagem durante as intervenções mecânicas.</li>
              <li>Verificar possíveis trincas, deformações, desprendimentos e outras anomalias durante as inspeções.
              <b>Observação:</b> Devemos manter atenção quanto a altura do guarda pó, pois é um fator determinante para a troca do revestimento que por sua vez, a tolerância da altura é de ${equipamento.guardaPo} para o ${equipamento.id}.</li>
            </ol>
          </div>

        </div>
      </div>
    </div>
''');
    }

    buffer.write('''
    <!-- 5. RODAPÉ PÁGINA 1 -->
    <div class="report-footer">
      <div>Relatório Técnico emitido em <b>$dataHojeStr</b> · Inspetor: <b>$inspetor</b></div>
      <div>Sistema de Monitoramento e Rastreabilidade de Revestimentos (CPF) · <b>Página 1 de 2</b></div>
    </div>

  </div>

  <!-- ═══════════════════════════════════════════════════════════════ -->
  <!-- PÁGINA 2: MEMÓRIA DE CÁLCULO E FÓRMULAS                         -->
  <!-- ═══════════════════════════════════════════════════════════════ -->
  <div class="page-container page-break" id="pagina-2">
    
    <!-- 1. CABEÇALHO PÁGINA 2 -->
    <div class="page-2-header">
      <div>
        <div class="page-2-title" contenteditable="true">MEMÓRIA DE CÁLCULO DETALHADA E FÓRMULAS DE DESGASTE</div>
        <div class="page-2-sub" contenteditable="true">${equipamento.nome.toUpperCase()} · Detalhamento Ponto a Ponto (A, B, C, D)</div>
      </div>
      <div class="header-meta-card" contenteditable="true">
        <div>Inspetor: <b>$inspetor</b></div>
        <div>Data: <b>$dataHojeStr</b></div>
      </div>
    </div>

    <!-- 2. BLOCOS DE CÁLCULO POR COMPONENTE -->
''');

    for (final res in resultados) {
      final compNome = res.ciclo.componenteNome;
      final horimetroComp =
          res.ciclo.ultimaMedicao?.horimetro ?? res.ciclo.horasAcumuladas;
      final horasAcumuladas = res.ciclo.horasAcumuladas;
      final pontoCritico = res.pontoCritico;
      final dataBase = res.ciclo.ultimaMedicao?.data ?? agora;

      buffer.write('''
    <div class="formulas-comp-card">
      <div class="formulas-comp-title" contenteditable="true">
        <span>MEMÓRIA DE CÁLCULO — ${compNome.toUpperCase()}</span>
        <span class="formulas-comp-meta">Horímetro: <b>${fNum(horimetroComp, decimals: 0)} h</b> | Operação Acumulada: <b>${fNum(horasAcumuladas, decimals: 0)} h</b> | Margem: <b>${fNum(res.ciclo.margemDescarte, decimals: 0)}%</b></span>
      </div>

      <div class="points-formulas-grid">
''');

      for (final p in pontosPadrao) {
        final pRes = res.porPonto[p];
        final isCritico = p == pontoCritico;
        final criticoBoxClass = isCritico ? 'critico' : '';

        final double eNova = pRes?.espessuraNova ?? 0.0;
        final double eAtual = pRes?.espessuraAtual ?? 0.0;
        final double desgaste =
            pRes?.desgasteAcumulado ??
            (eNova - eAtual).clamp(0.0, double.infinity);
        final double taxa =
            pRes?.taxaGlobal ??
            (horasAcumuladas > 0 ? desgaste / horasAcumuladas : 0.0);
        final double limite =
            pRes?.limiteDescarte ??
            (eNova * (res.ciclo.margemDescarte / 100.0));
        final double? horasRest = pRes?.horasRestantes;
        final double? diasRest = horasRest != null
            ? horasRest / regimeHorasDia
            : null;

        String dataPrevStr = 'N/D';
        if (horasRest != null) {
          final dt = calcularDataEstimada(dataBase, horasRest, regimeHorasDia);
          dataPrevStr = dateFormat.format(dt);
        }

        buffer.write('''
        <div class="point-formula-box $criticoBoxClass">
          <div class="point-formula-title" contenteditable="true">
            <span>PONTO $p</span>
            ${isCritico ? '<span class="badge-critico">PONTO CRÍTICO</span>' : ''}
          </div>
          <div class="formula-step" contenteditable="true"><b>Desgaste:</b> ${fNum(eNova)} − ${fNum(eAtual)} = <b>${fNum(desgaste)} mm</b></div>
          <div class="formula-step" contenteditable="true"><b>Taxa:</b> ${fNum(desgaste)} ÷ ${fNum(horasAcumuladas, decimals: 0)} = <b>${fTaxa(taxa)} mm/h</b></div>
          <div class="formula-step" contenteditable="true"><b>Limite:</b> ${fNum(eNova)} × ${fNum(res.ciclo.margemDescarte, decimals: 0)}% = <b>${fNum(limite)} mm</b></div>
          <div class="formula-step" contenteditable="true"><b>Horas restantes:</b> (${fNum(eAtual)} − ${fNum(limite)}) ÷ ${fTaxa(taxa)} = <b>${horasRest != null ? fNum(horasRest, decimals: 0) : 'N/D'} horas</b></div>
          <div class="formula-step" contenteditable="true"><b>Dias restantes:</b> ${horasRest != null ? fNum(horasRest, decimals: 0) : '0'} ÷ ${fNum(regimeHorasDia, decimals: 0)} = <b>${diasRest != null ? fNum(diasRest, decimals: 1) : 'N/D'} dias (≈ ${diasRest != null ? fNum(diasRest, decimals: 0) : 'N/D'} dias)</b></div>
          <div class="formula-step data-destaque ${isCritico ? 'critico-text' : ''}" contenteditable="true">
            📅 <b>Data prevista para a troca:</b> $dataPrevStr
          </div>
        </div>
''');
      }

      buffer.write('''
      </div>
    </div>
''');
    }

    buffer.write('''
    <!-- 3. LEGENDA DAS FÓRMULAS DE ENGENHARIA -->
    <div class="engineering-legend-box">
      <div class="engineering-legend-title" contenteditable="true">FÓRMULAS APLICADAS NO CÁLCULO</div>
      <div class="engineering-legend-list">
        <div contenteditable="true"><b>1. Desgaste =</b> Novo - Atual</div>
        <div contenteditable="true"><b>2. Taxa =</b> Desgaste ÷ Horas</div>
        <div contenteditable="true"><b>3. Limite =</b> novo × 25%</div>
        <div contenteditable="true"><b>4. Horas Restantes =</b> (Atual - Limite) ÷ Taxa</div>
        <div contenteditable="true"><b>5. Dias Restantes =</b> Horas Restantes ÷ 18</div>

      </div>
    </div>

    <!-- 4. RODAPÉ PÁGINA 2 -->
    <div class="report-footer">
      <div>Relatório Técnico emitido em <b>$dataHojeStr</b> · Inspetor: <b>$inspetor</b></div>
      <div>Sistema de Monitoramento e Rastreabilidade de Revestimentos (CPF) · <b>Página 2 de 2</b></div>
    </div>

  </div>
  </div>

  <!-- ═══════════════════════════════════════════════════════════════ -->
  <!-- SCRIPTS JAVASCRIPT: ZOOM, KPIS E SALVAR/IMPRIMIR    -->
  <!-- ═══════════════════════════════════════════════════════════════ -->
  <script>
    let currentZoom = 1.0;
    function aplicarZoom() {
      const pages = document.getElementById('report-pages');
      const lbl = document.getElementById('zoom-label');
      if (pages) pages.style.zoom = currentZoom;
      if (lbl) lbl.textContent = Math.round(currentZoom * 100) + '%';
    }
    function alterarZoom(delta) {
      currentZoom = Math.min(1.6, Math.max(0.5, +(currentZoom + delta).toFixed(2)));
      aplicarZoom();
    }
    function resetarZoom() {
      currentZoom = 1.0;
      aplicarZoom();
    }
    function alternarNavbar(mostrar) {
      const nav = document.getElementById('editor-navbar');
      const btn = document.getElementById('navbar-restore-btn');
      if (nav) nav.style.display = mostrar ? 'flex' : 'none';
      if (btn) btn.style.display = mostrar ? 'none' : 'inline-block';
    }

    let kpiCount = ${initialKpis.length};

    function adicionarKpi() {
      const container = document.getElementById('kpi-container');
      if (!container) return;

      const titulo = prompt('Título do novo KPI:', 'NOVO INDICADOR');
      if (!titulo) return;
      const valor = prompt('Valor do KPI:', '100%');
      if (!valor) return;
      const subtitulo = prompt('Descrição / Subtítulo:', 'Parâmetro operacional');

      kpiCount++;
      const card = document.createElement('div');
      card.className = 'kpi-card';
      card.id = 'kpi-card-' + kpiCount;
      card.innerHTML = `
        <button class="kpi-delete-btn no-print" onclick="removerKpi(this)" title="Excluir este KPI">×</button>
        <div class="kpi-title" contenteditable="true">\${titulo}</div>
        <div class="kpi-value" contenteditable="true">\${valor}</div>
        <div class="kpi-sub" contenteditable="true">\${subtitulo || ''}</div>
      `;
      container.appendChild(card);
    }

    function removerKpi(btn) {
      if (confirm('Deseja excluir este KPI do relatório?')) {
        const card = btn.closest('.kpi-card');
        if (card) {
          card.remove();
        }
      }
    }

    function salvarComoArquivoHtml() {
      const clone = document.documentElement.cloneNode(true);
      const topBar = clone.querySelector('.top-actions-bar');
      if (topBar) topBar.remove();
      const restoreBtn = clone.querySelector('.navbar-restore-btn');
      if (restoreBtn) restoreBtn.remove();
      const pagesWrapper = clone.querySelector('#report-pages');
      if (pagesWrapper) pagesWrapper.style.zoom = '1';
      const deleteButtons = clone.querySelectorAll('.kpi-delete-btn');
      deleteButtons.forEach(btn => btn.remove());
      const editButtons = clone.querySelectorAll('.kpi-section-title button');
      editButtons.forEach(b => b.remove());

      const htmlContent = '<!DOCTYPE html>\\n' + clone.outerHTML;
      const blob = new Blob([htmlContent], { type: 'text/html;charset=utf-8' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = 'Relatorio_Desgaste_${equipamento.id}_Editado.html';
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      URL.revokeObjectURL(url);
    }
  </script>
</body>
</html>''');

    return buffer.toString();
  }
}

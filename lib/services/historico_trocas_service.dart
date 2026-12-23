import '../models/ciclo_revestimento.dart';
import '../models/registro_troca.dart';

const List<String> fabricantesPadrao = [
  'FORNAC',
  'ONIX',
  'METSO',
  'IMIC',
  'RUMO',
];

const List<String> perfisPadrao = [
  'D-WT',
  'Grosso',
  'Grosso Especial',
  'Médio',
];

const List<String> motivosTrocaPadrao = [
  'Desgaste',
  'Quebra',
  'Acidente',
  'Preventiva',
  'Outro',
];

enum DesempenhoTroca {
  acima,        // > média * 1.05
  naMedia,      // entre média * 0.95 e média * 1.05 (±5%)
  abaixo,       // < média * 0.95
  foraDaMedia,  // > 1000h (exibido na tabela, excluído dos cálculos)
  emUso,        // Em uso atualmente (exibido na tabela, excluído dos cálculos)
  semReferencia,
}

class ResumoAnual {
  final int ano;
  final int quantidade;
  final double mediaHoras;
  final double? variacaoPercentualAnterior;

  const ResumoAnual({
    required this.ano,
    required this.quantidade,
    required this.mediaHoras,
    this.variacaoPercentualAnterior,
  });
}

class AnaliseHistoricoTrocas {
  /// Registros válidos (<= 1000h e Substituído) em ordem cronológica crescente (para gráfico)
  final List<RegistroTroca> registrosCronologicos;

  /// Registros exibidos na tabela (inclui 'Em uso' no topo, > 1000h e Substituídos)
  final List<RegistroTroca> registrosTabela;

  /// Média de referência do conjunto (equipamento + peça, todos os fabricantes, <= 1000h)
  final double mediaReferencia;

  /// Média dos registros filtrados (considerando também fabricante/ano, <= 1000h)
  final double mediaFiltrada;

  /// Maior tempo (horas Tractian, <= 1000h) dentro do filtro atual
  final RegistroTroca? registroRecorde;

  /// Troca válida mais recente dentro do filtro atual (<= 1000h)
  final RegistroTroca? ultimaTroca;

  /// Desempenho da última troca frente à média de referência (±5%)
  final DesempenhoTroca desempenhoUltimaTroca;

  /// Média de Ton ROM processada no filtro atual (<= 1000h)
  final double mediaTonRom;

  /// Evolução anual da vida útil média (2024, 2025, 2026...)
  final List<ResumoAnual> evolucaoAnual;

  /// Quantidade de registros excluídos dos cálculos por ultrapassarem 1000h
  final int qtdForaDaMedia;

  const AnaliseHistoricoTrocas({
    required this.registrosCronologicos,
    required this.registrosTabela,
    required this.mediaReferencia,
    required this.mediaFiltrada,
    required this.registroRecorde,
    required this.ultimaTroca,
    required this.desempenhoUltimaTroca,
    required this.mediaTonRom,
    required this.evolucaoAnual,
    required this.qtdForaDaMedia,
  });
}

class HistoricoTrocasService {
  /// Normaliza variações de fabricante (ex: ONIX ESPECIAL / ONIX USADA -> ONIX)
  static String normalizarFabricante(String? raw) {
    final limpo = (raw ?? '').trim().toUpperCase();
    if (limpo.isEmpty) return 'NÃO INFORMADO';
    if (limpo.startsWith('ONIX')) return 'ONIX';
    return limpo;
  }

  /// Calcula a média aritmética de uma lista de valores positivos
  static double calcularMedia(List<double> valores) {
    final validos = valores.where((v) => v > 0).toList();
    if (validos.isEmpty) return 0.0;
    return validos.reduce((a, b) => a + b) / validos.length;
  }

  /// Classifica um tempo trabalhado frente à média com tolerância de ±5%
  static DesempenhoTroca avaliarDesempenho(double horas, double mediaReferencia) {
    if (mediaReferencia <= 0 || horas <= 0) {
      return DesempenhoTroca.semReferencia;
    }
    if (horas > mediaReferencia * 1.05) {
      return DesempenhoTroca.acima;
    }
    if (horas < mediaReferencia * 0.95) {
      return DesempenhoTroca.abaixo;
    }
    return DesempenhoTroca.naMedia;
  }

  /// Avalia um registro completo (marcando Em uso e > 1000h)
  static DesempenhoTroca avaliarRegistro(RegistroTroca r, double mediaReferencia) {
    if (r.isEmUso) {
      return DesempenhoTroca.emUso;
    }
    if (r.isOutlierAcima1000) {
      return DesempenhoTroca.foraDaMedia;
    }
    return avaliarDesempenho(r.horasBase, mediaReferencia);
  }

  /// Retorna a variação percentual em relação à média
  static double variacaoPercentual(double horas, double mediaReferencia) {
    if (mediaReferencia <= 0) return 0.0;
    return ((horas - mediaReferencia) / mediaReferencia) * 100.0;
  }

  /// Converte um CicloRevestimento ativo em um RegistroTroca com status "Em uso"
  static RegistroTroca registroEmUsoFromCiclo(CicloRevestimento c) {
    return RegistroTroca(
      id: 'troca_${c.cpf}',
      equipamentoId: c.equipamentoId,
      componenteNome: c.componenteNome,
      numeroDoc: c.numeroDoc ?? '',
      dataEntrada: c.dataInstalacao,
      dataSaida: null,
      horimetroInicialProd: c.horimetroInicialProd,
      horimetroInicialTractian: c.horimetroInicialTractian,
      diasEmOperacao: DateTime.now().difference(c.dataInstalacao).inDays.clamp(0, 99999),
      perfil: c.perfil ?? '',
      fabricante: c.fabricante ?? '',
      motivoTroca: '',
      status: 'Em uso',
      observacoes: c.observacoes ?? '',
      cpfCiclo: c.cpf,
    );
  }

  /// Combina os registros persistidos com ciclos ativos ainda não espelhados em historico_trocas
  static List<RegistroTroca> combinarComCiclosAtivos(
    List<RegistroTroca> registros,
    List<CicloRevestimento> ciclos,
  ) {
    final combinados = List<RegistroTroca>.from(registros);
    final cpfsJaPresentes = registros
        .where((r) => r.cpfCiclo != null && r.cpfCiclo!.isNotEmpty)
        .map((r) => r.cpfCiclo!)
        .toSet();

    for (final c in ciclos) {
      if (c.status == StatusCiclo.ativo && !cpfsJaPresentes.contains(c.cpf)) {
        combinados.add(registroEmUsoFromCiclo(c));
      }
    }
    return combinados;
  }

  /// Gera análise completa:
  /// - Cálculos e gráficos consideram APENAS Substituídos com <= 1000h (Média ±5%)
  /// - A tabela exibe Substituídos (incluindo > 1000h) e revestimentos "Em uso" no topo
  static AnaliseHistoricoTrocas analisar({
    required List<RegistroTroca> todosRegistros,
    List<CicloRevestimento> ciclosAtivos = const [],
    String? equipamentoId,
    String? componenteNome,
    String? fabricante,
    int? anoFiltro,
  }) {
    final fonteCompleta = combinarComCiclosAtivos(todosRegistros, ciclosAtivos);

    // 1. Apenas Substituídos com horas válidas (para cálculos) e Em uso (apenas tabela)
    final substituidos = fonteCompleta
        .where((r) => r.isSubstituido && r.horasBase > 0)
        .toList();
    final emUso = fonteCompleta.where((r) => r.isEmUso).toList();

    bool passaEquipEPeca(RegistroTroca r) {
      if (equipamentoId != null && equipamentoId != 'TODOS' && r.equipamentoId != equipamentoId) {
        return false;
      }
      if (componenteNome != null && componenteNome != 'TODAS' && r.componenteNome != componenteNome) {
        return false;
      }
      return true;
    }

    // 2. Filtro por Equipamento e Peça (base de referência do conjunto)
    final baseConjunto = substituidos.where(passaEquipEPeca).toList();
    final emUsoConjunto = emUso.where(passaEquipEPeca).toList();

    // Excluir > 1000h da conta da média de referência
    final baseCalculavel = baseConjunto.where((r) => !r.isOutlierAcima1000).toList();
    final mediaReferencia = calcularMedia(
      baseCalculavel.map((r) => r.horasBase).toList(),
    );

    bool passaFabricante(RegistroTroca r) {
      if (fabricante == null || fabricante == 'TODOS') return true;
      return normalizarFabricante(r.fabricante) == normalizarFabricante(fabricante);
    }

    // 3. Filtro por Fabricante (antes do filtro de ano, para o gráfico anual mostrar todos os anos)
    final filtradosSemAno = baseConjunto.where(passaFabricante).toList();
    final emUsoFiltrados = emUsoConjunto.where(passaFabricante).toList();

    final calculaveisSemAno =
        filtradosSemAno.where((r) => !r.isOutlierAcima1000).toList();

    // Agrupamento anual (2024, 2025, 2026...) apenas com Substituído <= 1000h
    final Map<int, List<double>> porAno = {};
    for (final r in calculaveisSemAno) {
      porAno.putIfAbsent(r.dataReferencia.year, () => []).add(r.horasBase);
    }
    final anosOrdenados = porAno.keys.toList()..sort();
    final List<ResumoAnual> evolucaoAnual = [];
    double? mediaAnterior;
    for (final ano in anosOrdenados) {
      final vals = porAno[ano]!;
      final mediaAno = calcularMedia(vals);
      final double? varPct = (mediaAnterior != null && mediaAnterior > 0)
          ? ((mediaAno - mediaAnterior) / mediaAnterior) * 100.0
          : null;
      evolucaoAnual.add(ResumoAnual(
        ano: ano,
        quantidade: vals.length,
        mediaHoras: mediaAno,
        variacaoPercentualAnterior: varPct,
      ));
      mediaAnterior = mediaAno;
    }

    // 4. Filtro final com Ano (se selecionado no gráfico anual)
    final filtradosFinais = anoFiltro != null
        ? filtradosSemAno.where((r) => r.dataReferencia.year == anoFiltro).toList()
        : filtradosSemAno;

    final emUsoFinais = anoFiltro != null
        ? emUsoFiltrados.where((r) => r.dataEntrada.year == anoFiltro).toList()
        : emUsoFiltrados;

    // Tabela: Em uso no topo (ordenado por entrada decrescente) + Substituídos (por saída decrescente)
    emUsoFinais.sort((a, b) => b.dataEntrada.compareTo(a.dataEntrada));
    final substituidosTabela = List<RegistroTroca>.from(filtradosFinais)
      ..sort((a, b) => b.dataReferencia.compareTo(a.dataReferencia));
    final tabela = [...emUsoFinais, ...substituidosTabela];

    final calculaveisFinais =
        filtradosFinais.where((r) => !r.isOutlierAcima1000).toList();

    final cronologicos = List<RegistroTroca>.from(calculaveisFinais)
      ..sort((a, b) => a.dataReferencia.compareTo(b.dataReferencia));

    final horasValidas = cronologicos.map((r) => r.horasBase).toList();
    final mediaFiltrada = calcularMedia(horasValidas);

    final tonValidas = cronologicos
        .map((r) => r.tonRomProcessada ?? 0.0)
        .where((t) => t > 0)
        .toList();
    final mediaTonRom = calcularMedia(tonValidas);

    RegistroTroca? recorde;
    for (final r in cronologicos) {
      if (recorde == null || r.horasBase > recorde.horasBase) {
        recorde = r;
      }
    }

    final validosDecrescente = List<RegistroTroca>.from(calculaveisFinais)
      ..sort((a, b) => b.dataReferencia.compareTo(a.dataReferencia));
    final ultimaTroca = validosDecrescente.isNotEmpty ? validosDecrescente.first : null;
    final desempenhoUltima = ultimaTroca != null
        ? avaliarDesempenho(ultimaTroca.horasBase, mediaReferencia)
        : DesempenhoTroca.semReferencia;

    final qtdFora = filtradosFinais.where((r) => r.isOutlierAcima1000).length;

    return AnaliseHistoricoTrocas(
      registrosCronologicos: cronologicos,
      registrosTabela: tabela,
      mediaReferencia: mediaReferencia,
      mediaFiltrada: mediaFiltrada,
      registroRecorde: recorde,
      ultimaTroca: ultimaTroca,
      desempenhoUltimaTroca: desempenhoUltima,
      mediaTonRom: mediaTonRom,
      evolucaoAnual: evolucaoAnual,
      qtdForaDaMedia: qtdFora,
    );
  }

  /// Sugere os horímetros iniciais (Tractian e Prod) com base na última troca
  /// substituída registrada para o mesmo equipamento e componente.
  static ({double? tractian, double? prod}) sugerirHorimetrosIniciais(
    List<RegistroTroca> historico,
    String equipamentoId,
    String componenteNome,
  ) {
    final candidatos = historico
        .where((r) =>
            r.isSubstituido &&
            r.equipamentoId == equipamentoId &&
            r.componenteNome == componenteNome)
        .toList()
      ..sort((a, b) => b.dataReferencia.compareTo(a.dataReferencia));

    if (candidatos.isEmpty) {
      return (tractian: null, prod: null);
    }

    double? ultimoTractian;
    double? ultimoProd;
    for (final r in candidatos) {
      ultimoTractian ??= r.horimetroFinalTractian;
      ultimoProd ??= r.horimetroFinalProd;
      if (ultimoTractian != null && ultimoProd != null) break;
    }

    return (tractian: ultimoTractian, prod: ultimoProd);
  }
}

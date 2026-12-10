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
  acima,       // > mediana * 1.05
  naMediana,   // entre mediana * 0.95 e mediana * 1.05 (±5%)
  abaixo,      // < mediana * 0.95
  semReferencia,
}

class ResumoFornecedor {
  final String fabricante;
  final int quantidade;
  final double medianaHoras;
  final double mediaHoras;
  final double maxHoras;
  final double minHoras;
  final double medianaTonRom;

  const ResumoFornecedor({
    required this.fabricante,
    required this.quantidade,
    required this.medianaHoras,
    required this.mediaHoras,
    required this.maxHoras,
    required this.minHoras,
    required this.medianaTonRom,
  });
}

class AnaliseHistoricoTrocas {
  /// Registros filtrados (equipamento + peça + fabricante) em ordem cronológica crescente (para gráfico)
  final List<RegistroTroca> registrosCronologicos;

  /// Registros filtrados em ordem decrescente (mais recente primeiro, para tabela)
  final List<RegistroTroca> registrosTabela;

  /// Mediana de referência do conjunto (equipamento + peça, considerando todos os fabricantes)
  final double medianaReferencia;

  /// Mediana dos registros filtrados (considerando também o filtro de fabricante)
  final double medianaFiltrada;

  /// Média aritmética dos registros filtrados (informativa)
  final double mediaFiltrada;

  /// Maior tempo (horas Tractian) dentro do filtro atual
  final RegistroTroca? registroRecorde;

  /// Troca mais recente dentro do filtro atual
  final RegistroTroca? ultimaTroca;

  /// Desempenho da última troca frente à mediana de referência (±5%)
  final DesempenhoTroca desempenhoUltimaTroca;

  /// Mediana de Ton ROM processada no filtro atual
  final double medianaTonRom;

  /// Ranking por fornecedor (baseado no equipamento + peça selecionados, para comparação)
  final List<ResumoFornecedor> resumosPorFornecedor;

  const AnaliseHistoricoTrocas({
    required this.registrosCronologicos,
    required this.registrosTabela,
    required this.medianaReferencia,
    required this.medianaFiltrada,
    required this.mediaFiltrada,
    required this.registroRecorde,
    required this.ultimaTroca,
    required this.desempenhoUltimaTroca,
    required this.medianaTonRom,
    required this.resumosPorFornecedor,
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

  /// Calcula a mediana de uma lista de valores positivos
  static double calcularMediana(List<double> valores) {
    final ordenados = valores.where((v) => v > 0).toList()..sort();
    if (ordenados.isEmpty) return 0.0;
    final n = ordenados.length;
    if (n.isOdd) {
      return ordenados[n ~/ 2];
    }
    return (ordenados[n ~/ 2 - 1] + ordenados[n ~/ 2]) / 2.0;
  }

  static double calcularMedia(List<double> valores) {
    final validos = valores.where((v) => v > 0).toList();
    if (validos.isEmpty) return 0.0;
    return validos.reduce((a, b) => a + b) / validos.length;
  }

  /// Classifica um tempo trabalhado frente à mediana com tolerância de ±5%
  static DesempenhoTroca avaliarDesempenho(double horas, double medianaReferencia) {
    if (medianaReferencia <= 0 || horas <= 0) {
      return DesempenhoTroca.semReferencia;
    }
    if (horas > medianaReferencia * 1.05) {
      return DesempenhoTroca.acima;
    }
    if (horas < medianaReferencia * 0.95) {
      return DesempenhoTroca.abaixo;
    }
    return DesempenhoTroca.naMediana;
  }

  /// Retorna a variação percentual em relação à mediana
  static double variacaoPercentual(double horas, double medianaReferencia) {
    if (medianaReferencia <= 0) return 0.0;
    return ((horas - medianaReferencia) / medianaReferencia) * 100.0;
  }

  /// Gera análise completa considerando APENAS registros com status "Substituído"
  static AnaliseHistoricoTrocas analisar({
    required List<RegistroTroca> todosRegistros,
    String? equipamentoId,
    String? componenteNome,
    String? fabricante,
  }) {
    // 1. Apenas Substituídos com horas válidas (exclui Invertido do BR-01)
    final substituidos = todosRegistros
        .where((r) => r.isSubstituido && r.horasBase > 0)
        .toList();

    // 2. Filtro por Equipamento e Peça (base de referência do conjunto)
    final baseConjunto = substituidos.where((r) {
      if (equipamentoId != null && equipamentoId != 'TODOS' && r.equipamentoId != equipamentoId) {
        return false;
      }
      if (componenteNome != null && componenteNome != 'TODAS' && r.componenteNome != componenteNome) {
        return false;
      }
      return true;
    }).toList();

    final medianaReferencia = calcularMediana(
      baseConjunto.map((r) => r.horasBase).toList(),
    );

    // 3. Agrupamento por fornecedor (sem separar variantes como ONIX ESPECIAL/USADA)
    final Map<String, List<RegistroTroca>> porFab = {};
    for (final r in baseConjunto) {
      final fabNorm = normalizarFabricante(r.fabricante);
      porFab.putIfAbsent(fabNorm, () => []).add(r);
    }

    final List<ResumoFornecedor> resumos = porFab.entries.map((entry) {
      final horasList = entry.value.map((r) => r.horasBase).toList();
      final tonList = entry.value
          .map((r) => r.tonRomProcessada ?? 0.0)
          .where((t) => t > 0)
          .toList();

      horasList.sort();
      return ResumoFornecedor(
        fabricante: entry.key,
        quantidade: entry.value.length,
        medianaHoras: calcularMediana(horasList),
        mediaHoras: calcularMedia(horasList),
        maxHoras: horasList.isNotEmpty ? horasList.last : 0.0,
        minHoras: horasList.isNotEmpty ? horasList.first : 0.0,
        medianaTonRom: calcularMediana(tonList),
      );
    }).toList()
      ..sort((a, b) => b.medianaHoras.compareTo(a.medianaHoras));

    // 4. Filtro final com Fabricante selecionado
    final filtrados = (fabricante != null && fabricante != 'TODOS')
        ? baseConjunto
            .where((r) => normalizarFabricante(r.fabricante) == normalizarFabricante(fabricante))
            .toList()
        : List<RegistroTroca>.from(baseConjunto);

    final cronologicos = List<RegistroTroca>.from(filtrados)
      ..sort((a, b) => a.dataSaida.compareTo(b.dataSaida));

    final tabela = List<RegistroTroca>.from(filtrados)
      ..sort((a, b) => b.dataSaida.compareTo(a.dataSaida));

    final horasFiltradas = cronologicos.map((r) => r.horasBase).toList();
    final medianaFiltrada = calcularMediana(horasFiltradas);
    final mediaFiltrada = calcularMedia(horasFiltradas);

    final tonFiltradas = cronologicos
        .map((r) => r.tonRomProcessada ?? 0.0)
        .where((t) => t > 0)
        .toList();
    final medianaTonRom = calcularMediana(tonFiltradas);

    RegistroTroca? recorde;
    for (final r in cronologicos) {
      if (recorde == null || r.horasBase > recorde.horasBase) {
        recorde = r;
      }
    }

    final ultimaTroca = tabela.isNotEmpty ? tabela.first : null;
    final desempenhoUltima = ultimaTroca != null
        ? avaliarDesempenho(ultimaTroca.horasBase, medianaReferencia)
        : DesempenhoTroca.semReferencia;

    return AnaliseHistoricoTrocas(
      registrosCronologicos: cronologicos,
      registrosTabela: tabela,
      medianaReferencia: medianaReferencia,
      medianaFiltrada: medianaFiltrada,
      mediaFiltrada: mediaFiltrada,
      registroRecorde: recorde,
      ultimaTroca: ultimaTroca,
      desempenhoUltimaTroca: desempenhoUltima,
      medianaTonRom: medianaTonRom,
      resumosPorFornecedor: resumos,
    );
  }

  /// Sugere os horímetros iniciais (Tractian e Prod) com base na última troca
  /// registrada para o mesmo equipamento e componente.
  static ({double? tractian, double? prod}) sugerirHorimetrosIniciais(
    List<RegistroTroca> historico,
    String equipamentoId,
    String componenteNome,
  ) {
    final candidatos = historico
        .where((r) =>
            r.equipamentoId == equipamentoId &&
            r.componenteNome == componenteNome)
        .toList()
      ..sort((a, b) => b.dataSaida.compareTo(a.dataSaida));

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

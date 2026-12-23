class RegistroTroca {
  final String id;
  final String equipamentoId; // 'BR-01', 'BR-02', 'BR-03', 'BR-04'
  final String componenteNome; // 'Mandíbula Fixa', 'Mandíbula Móvel', 'Manto', 'Bojo'
  final String numeroDoc; // Nº Doc / Requisição SAP
  final DateTime dataEntrada;
  final DateTime? dataSaida;

  // Horímetro Produção (soma das horas trabalhadas segundo planilha da mina)
  final double? horimetroInicialProd;
  final double? horimetroFinalProd;
  final double? horasTrabalhadasProd;

  // Horímetro Tractian LOA (progressão contínua - base padrão dos gráficos)
  final double? horimetroInicialTractian;
  final double? horimetroFinalTractian;
  final double? horasTrabalhadasTractian;

  final int diasEmOperacao;
  final double? tonRomProcessada;
  final double? tonPorHora;
  final String perfil; // 'D-WT', 'Grosso', etc.
  final String fabricante; // 'FORNAC', 'ONIX', 'METSO', 'IMIC', 'RUMO', etc.
  final String motivoTroca; // 'Desgaste', 'Quebra', 'Acidente', 'Preventiva', 'Outro'
  final String status; // 'Substituído', 'Invertido'
  final String observacoes;
  final String? cpfCiclo; // Vinculação opcional com ciclo rastreado por ultrassom

  const RegistroTroca({
    required this.id,
    required this.equipamentoId,
    required this.componenteNome,
    this.numeroDoc = '',
    required this.dataEntrada,
    this.dataSaida,
    this.horimetroInicialProd,
    this.horimetroFinalProd,
    this.horasTrabalhadasProd,
    this.horimetroInicialTractian,
    this.horimetroFinalTractian,
    this.horasTrabalhadasTractian,
    this.diasEmOperacao = 0,
    this.tonRomProcessada,
    this.tonPorHora,
    this.perfil = '',
    this.fabricante = '',
    this.motivoTroca = 'Desgaste',
    this.status = 'Substituído',
    this.observacoes = '',
    this.cpfCiclo,
  });

  /// Horas principais para comparação e gráficos: padrão Horímetro Tractian LOA
  double get horasBase => horasTrabalhadasTractian ?? horasTrabalhadasProd ?? 0.0;

  bool get isSubstituido {
    final s = status.trim().toLowerCase();
    return s == 'substituído' || s == 'substituido';
  }

  bool get isEmUso => status.trim().toLowerCase() == 'em uso';

  DateTime get dataReferencia => dataSaida ?? dataEntrada;

  /// Registros com mais de 1000h (Prod ou Tractian) aparecem na tabela,
  /// mas são desconsiderados nos cálculos de média e gráficos.
  bool get isOutlierAcima1000 =>
      (horasTrabalhadasTractian ?? 0.0) > 1000.0 ||
      (horasTrabalhadasProd ?? 0.0) > 1000.0;

  RegistroTroca copyWith({
    String? id,
    String? equipamentoId,
    String? componenteNome,
    String? numeroDoc,
    DateTime? dataEntrada,
    DateTime? dataSaida,
    double? horimetroInicialProd,
    double? horimetroFinalProd,
    double? horasTrabalhadasProd,
    double? horimetroInicialTractian,
    double? horimetroFinalTractian,
    double? horasTrabalhadasTractian,
    int? diasEmOperacao,
    double? tonRomProcessada,
    double? tonPorHora,
    String? perfil,
    String? fabricante,
    String? motivoTroca,
    String? status,
    String? observacoes,
    String? cpfCiclo,
  }) {
    return RegistroTroca(
      id: id ?? this.id,
      equipamentoId: equipamentoId ?? this.equipamentoId,
      componenteNome: componenteNome ?? this.componenteNome,
      numeroDoc: numeroDoc ?? this.numeroDoc,
      dataEntrada: dataEntrada ?? this.dataEntrada,
      dataSaida: dataSaida ?? this.dataSaida,
      horimetroInicialProd: horimetroInicialProd ?? this.horimetroInicialProd,
      horimetroFinalProd: horimetroFinalProd ?? this.horimetroFinalProd,
      horasTrabalhadasProd: horasTrabalhadasProd ?? this.horasTrabalhadasProd,
      horimetroInicialTractian: horimetroInicialTractian ?? this.horimetroInicialTractian,
      horimetroFinalTractian: horimetroFinalTractian ?? this.horimetroFinalTractian,
      horasTrabalhadasTractian: horasTrabalhadasTractian ?? this.horasTrabalhadasTractian,
      diasEmOperacao: diasEmOperacao ?? this.diasEmOperacao,
      tonRomProcessada: tonRomProcessada ?? this.tonRomProcessada,
      tonPorHora: tonPorHora ?? this.tonPorHora,
      perfil: perfil ?? this.perfil,
      fabricante: fabricante ?? this.fabricante,
      motivoTroca: motivoTroca ?? this.motivoTroca,
      status: status ?? this.status,
      observacoes: observacoes ?? this.observacoes,
      cpfCiclo: cpfCiclo ?? this.cpfCiclo,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'equipamentoId': equipamentoId,
    'componenteNome': componenteNome,
    'numeroDoc': numeroDoc,
    'dataEntrada': dataEntrada.toIso8601String(),
    'dataSaida': dataSaida?.toIso8601String(),
    'horimetroInicialProd': horimetroInicialProd,
    'horimetroFinalProd': horimetroFinalProd,
    'horasTrabalhadasProd': horasTrabalhadasProd,
    'horimetroInicialTractian': horimetroInicialTractian,
    'horimetroFinalTractian': horimetroFinalTractian,
    'horasTrabalhadasTractian': horasTrabalhadasTractian,
    'diasEmOperacao': diasEmOperacao,
    'tonRomProcessada': tonRomProcessada,
    'tonPorHora': tonPorHora,
    'perfil': perfil,
    'fabricante': fabricante,
    'motivoTroca': motivoTroca,
    'status': status,
    'observacoes': observacoes,
    'cpfCiclo': cpfCiclo,
  };

  factory RegistroTroca.fromJson(Map<String, dynamic> json) => RegistroTroca(
    id: (json['id'] as String?) ?? '',
    equipamentoId: (json['equipamentoId'] as String?) ?? '',
    componenteNome: (json['componenteNome'] as String?) ?? '',
    numeroDoc: (json['numeroDoc'] as String?) ?? '',
    dataEntrada: DateTime.parse(json['dataEntrada'] as String),
    dataSaida: json['dataSaida'] != null
        ? DateTime.parse(json['dataSaida'] as String)
        : null,
    horimetroInicialProd: (json['horimetroInicialProd'] as num?)?.toDouble(),
    horimetroFinalProd: (json['horimetroFinalProd'] as num?)?.toDouble(),
    horasTrabalhadasProd: (json['horasTrabalhadasProd'] as num?)?.toDouble(),
    horimetroInicialTractian: (json['horimetroInicialTractian'] as num?)?.toDouble(),
    horimetroFinalTractian: (json['horimetroFinalTractian'] as num?)?.toDouble(),
    horasTrabalhadasTractian: (json['horasTrabalhadasTractian'] as num?)?.toDouble(),
    diasEmOperacao: (json['diasEmOperacao'] as num?)?.toInt() ?? 0,
    tonRomProcessada: (json['tonRomProcessada'] as num?)?.toDouble(),
    tonPorHora: (json['tonPorHora'] as num?)?.toDouble(),
    perfil: (json['perfil'] as String?) ?? '',
    fabricante: (json['fabricante'] as String?) ?? '',
    motivoTroca: (json['motivoTroca'] as String?) ?? 'Desgaste',
    status: (json['status'] as String?) ?? 'Substituído',
    observacoes: (json['observacoes'] as String?) ?? '',
    cpfCiclo: json['cpfCiclo'] as String?,
  );
}

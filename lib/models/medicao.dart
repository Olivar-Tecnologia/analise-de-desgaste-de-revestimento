const List<String> pontosPadrao = ['A', 'B', 'C', 'D'];

enum TipoMedicao {
  inicial,
  intermediaria,
  finalTroca,
}

extension TipoMedicaoExtension on TipoMedicao {
  String get label {
    switch (this) {
      case TipoMedicao.inicial:
        return 'Inicial (M0 - Pré-montagem)';
      case TipoMedicao.intermediaria:
        return 'Intermediária (Campo)';
      case TipoMedicao.finalTroca:
        return 'Programação de Troca';
    }
  }

  String get shortLabel {
    switch (this) {
      case TipoMedicao.inicial:
        return 'M0 (Novo)';
      case TipoMedicao.intermediaria:
        return 'Intermediária';
      case TipoMedicao.finalTroca:
        return 'Troca/Descarte';
    }
  }
}

class Medicao {
  final String id;
  final DateTime data;
  final double horimetro;
  final TipoMedicao tipo;
  final Map<String, double> espessuras; // {'A': 53.0, 'B': 37.0, ...}
  final String observacoes;

  const Medicao({
    required this.id,
    required this.data,
    required this.horimetro,
    required this.tipo,
    required this.espessuras,
    this.observacoes = '',
  });

  Medicao copyWith({
    String? id,
    DateTime? data,
    double? horimetro,
    TipoMedicao? tipo,
    Map<String, double>? espessuras,
    String? observacoes,
  }) {
    return Medicao(
      id: id ?? this.id,
      data: data ?? this.data,
      horimetro: horimetro ?? this.horimetro,
      tipo: tipo ?? this.tipo,
      espessuras: espessuras ?? Map.from(this.espessuras),
      observacoes: observacoes ?? this.observacoes,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'data': data.toIso8601String(),
    'horimetro': horimetro,
    'tipo': tipo.name,
    'espessuras': espessuras,
    'observacoes': observacoes,
  };

  factory Medicao.fromJson(Map<String, dynamic> json) => Medicao(
    id: json['id'] as String,
    data: DateTime.parse(json['data'] as String),
    horimetro: (json['horimetro'] as num).toDouble(),
    tipo: TipoMedicao.values.byName(json['tipo'] as String),
    espessuras: Map<String, dynamic>.from(json['espessuras'] as Map).map(
      (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
    ),
    observacoes: (json['observacoes'] as String?) ?? '',
  );
}

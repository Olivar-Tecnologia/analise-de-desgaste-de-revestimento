enum TipoEquipamento {
  conico,
  mandibula,
}

class ComponenteInfo {
  final String codigo; // '01', '02', etc.
  final String nome; // 'Manto', 'Bojo', 'Mandíbula Fixa', 'Mandíbula Móvel'

  const ComponenteInfo({
    required this.codigo,
    required this.nome,
  });

  Map<String, dynamic> toJson() => {
    'codigo': codigo,
    'nome': nome,
  };

  factory ComponenteInfo.fromJson(Map<String, dynamic> json) => ComponenteInfo(
    codigo: json['codigo'] as String,
    nome: json['nome'] as String,
  );
}

class Equipamento {
  final String id; // 'BR-01', 'BR-02', 'BR-03', 'BR-04'
  final String codigo; // '01', '02', '03', '04'
  final String nome; // 'BR-02 — Cônico HP300'
  final TipoEquipamento tipo;
  final String guardaPo;
  final List<ComponenteInfo> componentes;
  final double margemDescartePadrao; // ex: 25.0 (%)
  final double horimetroAtual;
  final Map<String, double> medidasNovasPadrao; // {'A': 31.0, 'B': 53.0, 'C': 86.0, 'D': 43.0}

  const Equipamento({
    required this.id,
    required this.codigo,
    required this.nome,
    required this.tipo,
    required this.guardaPo,
    required this.componentes,
    this.margemDescartePadrao = 25.0,
    this.horimetroAtual = 0.0,
    this.medidasNovasPadrao = const {'A': 31.0, 'B': 53.0, 'C': 86.0, 'D': 43.0},
  });

  Equipamento copyWith({
    String? id,
    String? codigo,
    String? nome,
    TipoEquipamento? tipo,
    String? guardaPo,
    List<ComponenteInfo>? componentes,
    double? margemDescartePadrao,
    double? horimetroAtual,
    Map<String, double>? medidasNovasPadrao,
  }) {
    return Equipamento(
      id: id ?? this.id,
      codigo: codigo ?? this.codigo,
      nome: nome ?? this.nome,
      tipo: tipo ?? this.tipo,
      guardaPo: guardaPo ?? this.guardaPo,
      componentes: componentes ?? this.componentes,
      margemDescartePadrao: margemDescartePadrao ?? this.margemDescartePadrao,
      horimetroAtual: horimetroAtual ?? this.horimetroAtual,
      medidasNovasPadrao: medidasNovasPadrao ?? this.medidasNovasPadrao,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'codigo': codigo,
    'nome': nome,
    'tipo': tipo.name,
    'componentes': componentes.map((c) => c.toJson()).toList(),
    'margemDescartePadrao': margemDescartePadrao,
    'horimetroAtual': horimetroAtual,
    'medidasNovasPadrao': medidasNovasPadrao,
    'guardaPo': guardaPo,
  };

  factory Equipamento.fromJson(Map<String, dynamic> json) => Equipamento(
    id: json['id'] as String,
    codigo: json['codigo'] as String,
    nome: json['nome'] as String,
    tipo: TipoEquipamento.values.byName(json['tipo'] as String),
    guardaPo: json['guardaPo'] as String,
    componentes: (json['componentes'] as List<dynamic>?)
            ?.map((c) => ComponenteInfo.fromJson(Map<String, dynamic>.from(c as Map)))
            .toList() ??
        [],
    margemDescartePadrao: (json['margemDescartePadrao'] as num?)?.toDouble() ?? 25.0,
    horimetroAtual: (json['horimetroAtual'] as num?)?.toDouble() ?? 0.0,
    medidasNovasPadrao: json['medidasNovasPadrao'] != null
        ? Map<String, dynamic>.from(json['medidasNovasPadrao'] as Map).map(
            (k, v) => MapEntry(k.toString(), (v as num).toDouble()),
          )
        : const {'A': 31.0, 'B': 53.0, 'C': 86.0, 'D': 43.0},
  );

  static List<Equipamento> defaultEquipamentos() => [
    const Equipamento(
      id: 'BR-01',
      codigo: '01',
      nome: 'BR-01 - Britador de Mandíbula',
      tipo: TipoEquipamento.mandibula,
      guardaPo: 'Xmm',
      margemDescartePadrao: 25.0,
      horimetroAtual: 1420.0,
      medidasNovasPadrao: {'A': 90.0, 'B': 95.0, 'C': 100.0, 'D': 95.0},
      componentes: [
        ComponenteInfo(codigo: '01', nome: 'Mandíbula Fixa'),
        ComponenteInfo(codigo: '02', nome: 'Mandíbula Móvel'),
      ],
    ),
    const Equipamento(
      id: 'BR-02',
      codigo: '02',
      nome: 'BR-02 - HP300',
      tipo: TipoEquipamento.conico,
      guardaPo: '60 mm',  
      margemDescartePadrao: 25.0,
      horimetroAtual: 511.0,
      medidasNovasPadrao: {'A': 31.0, 'B': 53.0, 'C': 86.0, 'D': 43.0},
      componentes: [
        ComponenteInfo(codigo: '01', nome: 'Manto'),
        ComponenteInfo(codigo: '02', nome: 'Bojo'),
      ],
    ),
    const Equipamento(
      id: 'BR-03',
      codigo: '03',
      nome: 'BR-03 - HP200',
      tipo: TipoEquipamento.conico,
      guardaPo: '50 mm',
      margemDescartePadrao: 25.0,
      horimetroAtual: 340.0,
      medidasNovasPadrao: {'A': 33.0, 'B': 55.0, 'C': 60.0, 'D': 78.0},
      componentes: [
        ComponenteInfo(codigo: '01', nome: 'Manto'),
        ComponenteInfo(codigo: '02', nome: 'Bojo'),
      ],
    ),
    const Equipamento(
      id: 'BR-04',
      codigo: '04',
      nome: 'BR-04 - HP200',
      tipo: TipoEquipamento.conico,
      guardaPo: '50 mm',
      margemDescartePadrao: 25.0,
      horimetroAtual: 180.0,
      medidasNovasPadrao: {'A': 33.0, 'B': 55.0, 'C': 60.0, 'D': 78.0},
      componentes: [
        ComponenteInfo(codigo: '01', nome: 'Manto'),
        ComponenteInfo(codigo: '02', nome: 'Bojo'),
      ],
    ),
  ];
}

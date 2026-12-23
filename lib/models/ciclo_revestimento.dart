import 'evento_mandibula.dart';
import 'medicao.dart';

enum StatusCiclo {
  ativo,
  descartado,
}

class CicloRevestimento {
  final String cpf; // ex: '02021026'
  final String equipamentoId; // 'BR-02'
  final String componenteCodigo; // '01', '02'
  final String componenteNome; // 'Manto', 'Bojo'
  final DateTime dataInstalacao;
  final DateTime? dataDescarte;
  final StatusCiclo status;
  final double margemDescarte; // % (ex: 25.0)
  final List<Medicao> medicoes;
  final String? observacoes;
  final String? perfil;
  final String? fabricante;
  final String? numeroDoc;
  final double? horimetroInicialProd;
  final double? horimetroInicialTractian;
  final List<EventoMandibula> eventosMandibula;

  CicloRevestimento({
    required this.cpf,
    required this.equipamentoId,
    required this.componenteCodigo,
    required this.componenteNome,
    required this.dataInstalacao,
    this.dataDescarte,
    this.status = StatusCiclo.ativo,
    this.margemDescarte = 25.0,
    required this.medicoes,
    this.observacoes,
    this.perfil,
    this.fabricante,
    this.numeroDoc,
    this.horimetroInicialProd,
    this.horimetroInicialTractian,
    this.eventosMandibula = const [],
  });

  Medicao? get medicaoInicial {
    if (medicoes.isEmpty) return null;
    return medicoes.firstWhere(
      (m) => m.tipo == TipoMedicao.inicial,
      orElse: () => medicoes.first,
    );
  }

  Medicao? get ultimaMedicao {
    if (medicoes.isEmpty) return null;
    return medicoes.last;
  }

  double get horasAcumuladas {
    if (medicoes.length < 2) return 0.0;
    final horimetroInicial = medicaoInicial?.horimetro ?? medicoes.first.horimetro;
    final horimetroAtual = ultimaMedicao?.horimetro ?? horimetroInicial;
    return (horimetroAtual - horimetroInicial).clamp(0.0, double.infinity);
  }

  CicloRevestimento copyWith({
    String? cpf,
    String? equipamentoId,
    String? componenteCodigo,
    String? componenteNome,
    DateTime? dataInstalacao,
    DateTime? dataDescarte,
    StatusCiclo? status,
    double? margemDescarte,
    List<Medicao>? medicoes,
    String? observacoes,
    String? perfil,
    String? fabricante,
    String? numeroDoc,
    double? horimetroInicialProd,
    double? horimetroInicialTractian,
    List<EventoMandibula>? eventosMandibula,
  }) {
    return CicloRevestimento(
      cpf: cpf ?? this.cpf,
      equipamentoId: equipamentoId ?? this.equipamentoId,
      componenteCodigo: componenteCodigo ?? this.componenteCodigo,
      componenteNome: componenteNome ?? this.componenteNome,
      dataInstalacao: dataInstalacao ?? this.dataInstalacao,
      dataDescarte: dataDescarte ?? this.dataDescarte,
      status: status ?? this.status,
      margemDescarte: margemDescarte ?? this.margemDescarte,
      medicoes: medicoes ?? List.from(this.medicoes),
      observacoes: observacoes ?? this.observacoes,
      perfil: perfil ?? this.perfil,
      fabricante: fabricante ?? this.fabricante,
      numeroDoc: numeroDoc ?? this.numeroDoc,
      horimetroInicialProd: horimetroInicialProd ?? this.horimetroInicialProd,
      horimetroInicialTractian: horimetroInicialTractian ?? this.horimetroInicialTractian,
      eventosMandibula: eventosMandibula ?? List.from(this.eventosMandibula),
    );
  }

  Map<String, dynamic> toJson() => {
    'cpf': cpf,
    'equipamentoId': equipamentoId,
    'componenteCodigo': componenteCodigo,
    'componenteNome': componenteNome,
    'dataInstalacao': dataInstalacao.toIso8601String(),
    'dataDescarte': dataDescarte?.toIso8601String(),
    'status': status.name,
    'margemDescarte': margemDescarte,
    'medicoes': medicoes.map((m) => m.toJson()).toList(),
    'observacoes': observacoes,
    if (perfil != null) 'perfil': perfil,
    if (fabricante != null) 'fabricante': fabricante,
    if (numeroDoc != null) 'numeroDoc': numeroDoc,
    if (horimetroInicialProd != null) 'horimetroInicialProd': horimetroInicialProd,
    if (horimetroInicialTractian != null) 'horimetroInicialTractian': horimetroInicialTractian,
    if (eventosMandibula.isNotEmpty)
      'eventosMandibula': eventosMandibula.map((e) => e.toJson()).toList(),
  };

  factory CicloRevestimento.fromJson(Map<String, dynamic> json) => CicloRevestimento(
    cpf: json['cpf'] as String,
    equipamentoId: json['equipamentoId'] as String,
    componenteCodigo: json['componenteCodigo'] as String,
    componenteNome: json['componenteNome'] as String,
    dataInstalacao: DateTime.parse(json['dataInstalacao'] as String),
    dataDescarte: json['dataDescarte'] != null
        ? DateTime.parse(json['dataDescarte'] as String)
        : null,
    status: StatusCiclo.values.byName(json['status'] as String),
    margemDescarte: (json['margemDescarte'] as num?)?.toDouble() ?? 25.0,
    medicoes: (json['medicoes'] as List<dynamic>?)
            ?.map((m) => Medicao.fromJson(Map<String, dynamic>.from(m as Map)))
            .toList() ??
        [],
    observacoes: json['observacoes'] as String?,
    perfil: json['perfil'] as String?,
    fabricante: json['fabricante'] as String?,
    numeroDoc: json['numeroDoc'] as String?,
    horimetroInicialProd: (json['horimetroInicialProd'] as num?)?.toDouble(),
    horimetroInicialTractian: (json['horimetroInicialTractian'] as num?)?.toDouble(),
    eventosMandibula: (json['eventosMandibula'] as List<dynamic>?)
            ?.map((e) => EventoMandibula.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList() ??
        [],
  );
}

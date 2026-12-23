enum TipoEventoMandibula {
  verificacaoFechamento,
  inversao,
}

enum StatusFechamento {
  noPadrao,       // Consegue fechar em 3.1/2"
  proximoLimite,  // Ajuste apertado, inversão/troca próxima
  semCurso,       // Não consegue mais fechar para 3.1/2"
}

extension StatusFechamentoExt on StatusFechamento {
  String get label {
    switch (this) {
      case StatusFechamento.noPadrao:
        return 'No padrão (3.1/2")';
      case StatusFechamento.proximoLimite:
        return 'Próximo do limite';
      case StatusFechamento.semCurso:
        return 'Sem curso para fechamento';
    }
  }
}

class EventoMandibula {
  final String id;
  final TipoEventoMandibula tipo;
  final DateTime data;
  final double horimetro; // Horímetro Tractian LOA no momento do evento
  final String? aberturaPolegadas; // Ex: '3.1/2"', '3.3/4"', '4"'
  final StatusFechamento? statusFechamento;
  final String observacao;

  const EventoMandibula({
    required this.id,
    required this.tipo,
    required this.data,
    required this.horimetro,
    this.aberturaPolegadas,
    this.statusFechamento,
    this.observacao = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'tipo': tipo.name,
        'data': data.toIso8601String(),
        'horimetro': horimetro,
        if (aberturaPolegadas != null) 'aberturaPolegadas': aberturaPolegadas,
        if (statusFechamento != null) 'statusFechamento': statusFechamento!.name,
        'observacao': observacao,
      };

  factory EventoMandibula.fromJson(Map<String, dynamic> json) => EventoMandibula(
        id: (json['id'] as String?) ?? '',
        tipo: TipoEventoMandibula.values.byName(
          (json['tipo'] as String?) ?? 'verificacaoFechamento',
        ),
        data: DateTime.parse(json['data'] as String),
        horimetro: (json['horimetro'] as num?)?.toDouble() ?? 0.0,
        aberturaPolegadas: json['aberturaPolegadas'] as String?,
        statusFechamento: json['statusFechamento'] != null
            ? StatusFechamento.values.byName(json['statusFechamento'] as String)
            : null,
        observacao: (json['observacao'] as String?) ?? '',
      );
}

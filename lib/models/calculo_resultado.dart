import 'ciclo_revestimento.dart';

const List<double> regimesOperacionaisPadrao = [8.0, 16.0, 18.0, 24.0];
const double regimeReferenciaPadrao = 18.0;

String labelRegimeOperacional(double regime, {bool comBarraDia = false}) {
  final h = regime.toStringAsFixed(0);
  final unidade = comBarraDia ? '$h h/dia' : '${h}h';
  if (regime == 8.0) return '$unidade (1 turno)';
  if (regime == 16.0) return '$unidade (2 turnos)';
  if (regime == 18.0) return '$unidade (2 turnos)';
  if (regime == 24.0) return '$unidade (3 turnos)';
  return unidade;
}

enum AlertaVidaUtil {
  normal, // > 15 dias
  atencao, // 7 a 15 dias
  critico, // <= 7 dias
  vencido, // 0 ou negativo
}

class ProjecaoRegime {
  final double horasPorDia;
  final double diasRestantes;
  final DateTime dataEstimadaTroca;

  const ProjecaoRegime({
    required this.horasPorDia,
    required this.diasRestantes,
    required this.dataEstimadaTroca,
  });
}

class CalculoPontoResultado {
  final String ponto;
  final double espessuraNova;
  final double espessuraAtual;
  final double desgasteAcumulado;
  final double taxaGlobal; // mm/h
  final double? desgasteIntervalo;
  final double? taxaIntervalo; // mm/h
  final double limiteDescarte;
  final double espessuraResidual;
  final double? horasRestantes; // com base na taxa global/ponderada

  const CalculoPontoResultado({
    required this.ponto,
    required this.espessuraNova,
    required this.espessuraAtual,
    required this.desgasteAcumulado,
    required this.taxaGlobal,
    this.desgasteIntervalo,
    this.taxaIntervalo,
    required this.limiteDescarte,
    required this.espessuraResidual,
    required this.horasRestantes,
  });
}

class CalculoCicloResultado {
  final CicloRevestimento ciclo;
  final Map<String, CalculoPontoResultado> porPonto;
  final String? pontoCritico;
  final double? horasRestantes;
  final Map<double, ProjecaoRegime> projecoesRegime;
  final AlertaVidaUtil statusAlerta;

  const CalculoCicloResultado({
    required this.ciclo,
    required this.porPonto,
    required this.pontoCritico,
    required this.horasRestantes,
    required this.projecoesRegime,
    required this.statusAlerta,
  });

  CalculoPontoResultado? get resultadoPontoCritico =>
      pontoCritico != null ? porPonto[pontoCritico] : null;
}

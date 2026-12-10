import '../models/calculo_resultado.dart';
import '../models/ciclo_revestimento.dart';
import '../models/medicao.dart';

class CalculoService {
  /// Executa o cálculo completo de desgaste, taxas, ponto crítico e projeções
  static CalculoCicloResultado calcularCiclo(CicloRevestimento ciclo) {
    final Map<String, CalculoPontoResultado> porPonto = {};
    String? pontoCritico;
    double? menorHorasRestantes;

    if (ciclo.medicoes.isEmpty) {
      return CalculoCicloResultado(
        ciclo: ciclo,
        porPonto: {},
        pontoCritico: null,
        horasRestantes: null,
        projecoesRegime: {},
        statusAlerta: AlertaVidaUtil.normal,
      );
    }

    final medicao0 = ciclo.medicaoInicial ?? ciclo.medicoes.first;
    final medicaoAtual = ciclo.ultimaMedicao ?? medicao0;
    Medicao? medicaoAnterior;

    if (ciclo.medicoes.length >= 2) {
      medicaoAnterior = ciclo.medicoes[ciclo.medicoes.length - 2];
    }

    final deltaHorimetroGlobal =
    (medicaoAtual.horimetro - medicao0.horimetro).clamp(0.0, double.infinity);

    final deltaHorimetroIntervalo = medicaoAnterior != null
        ? (medicaoAtual.horimetro - medicaoAnterior.horimetro)
        .clamp(0.0, double.infinity)
        : deltaHorimetroGlobal;

    for (final p in pontosPadrao) {
      final e0 = medicao0.espessuras[p] ?? 0.0;
      final eAtual = medicaoAtual.espessuras[p] ?? e0;
      final eAnt = medicaoAnterior?.espessuras[p] ?? e0;

      final desgasteAcumulado = (e0 - eAtual).clamp(0.0, double.infinity);
      final taxaGlobal = deltaHorimetroGlobal > 0
          ? desgasteAcumulado / deltaHorimetroGlobal
          : 0.0;

      final desgasteIntervalo = (eAnt - eAtual).clamp(0.0, double.infinity);
      final taxaIntervalo = deltaHorimetroIntervalo > 0
          ? desgasteIntervalo / deltaHorimetroIntervalo
          : 0.0;

      final limite = e0 * (ciclo.margemDescarte / 100.0);
      final espessuraResidual = eAtual - limite;

      double? horasRestantes;
      // Se tiver taxa positiva e espessura residual
      if (taxaGlobal > 0) {
        horasRestantes = espessuraResidual / taxaGlobal;
      }

      porPonto[p] = CalculoPontoResultado(
        ponto: p,
        espessuraNova: e0,
        espessuraAtual: eAtual,
        desgasteAcumulado: desgasteAcumulado,
        taxaGlobal: taxaGlobal,
        desgasteIntervalo: medicaoAnterior != null ? desgasteIntervalo : null,
        taxaIntervalo: medicaoAnterior != null ? taxaIntervalo : null,
        limiteDescarte: limite,
        espessuraResidual: espessuraResidual,
        horasRestantes: horasRestantes,
      );

      if (horasRestantes != null) {
        if (menorHorasRestantes == null || horasRestantes < menorHorasRestantes) {
          menorHorasRestantes = horasRestantes;
          pontoCritico = p;
        }
      }
    }

    // Calcular projeções de regimes
    final Map<double, ProjecaoRegime> projecoes = {};
    if (menorHorasRestantes != null) {
      final dataBase = medicaoAtual.data;
      for (final regime in regimesOperacionaisPadrao) {
        final dias = menorHorasRestantes / regime;
        final minutosTotais = (dias * 24 * 60).round();
        final dataEstimada = dataBase.add(Duration(minutes: minutosTotais));

        projecoes[regime] = ProjecaoRegime(
          horasPorDia: regime,
          diasRestantes: dias,
          dataEstimadaTroca: dataEstimada,
        );
      }
    }

    // Determinar status de alerta baseado no regime padrão (18h/dia)
    AlertaVidaUtil statusAlerta = AlertaVidaUtil.normal;
    if (menorHorasRestantes != null) {
      final diasRef = menorHorasRestantes / regimeReferenciaPadrao;
      if (diasRef <= 0) {
        statusAlerta = AlertaVidaUtil.vencido;
      } else if (diasRef <= 7) {
        statusAlerta = AlertaVidaUtil.critico;
      } else if (diasRef <= 15) {
        statusAlerta = AlertaVidaUtil.atencao;
      } else {
        statusAlerta = AlertaVidaUtil.normal;
      }
    }

    return CalculoCicloResultado(
      ciclo: ciclo,
      porPonto: porPonto,
      pontoCritico: pontoCritico,
      horasRestantes: menorHorasRestantes,
      projecoesRegime: projecoes,
      statusAlerta: statusAlerta,
    );
  }
}

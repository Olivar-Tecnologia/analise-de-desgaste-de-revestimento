import '../models/calculo_resultado.dart';
import '../models/ciclo_revestimento.dart';
import '../models/evento_mandibula.dart';
import '../models/registro_troca.dart';
import 'historico_trocas_service.dart';

class PredicaoMandibulaResultado {
  final CicloRevestimento ciclo;
  final double horimetroInicial;
  final double horimetroAtual;
  final double horasRodadas;
  final double horasNaPosicaoAtual;
  final double? mediaHistoricaHoras;
  final String fonteMedia;
  final double? horasRestantes;
  final int totalInversoes;
  final double? intervaloMedioInversoes;
  final bool alertaInversaoProxima;
  final EventoMandibula? ultimoFechamento;
  final int? diasDesdeUltimaInspecao;
  final DateTime dataReferenciaAtual;
  final AlertaVidaUtil statusAlerta;

  const PredicaoMandibulaResultado({
    required this.ciclo,
    required this.horimetroInicial,
    required this.horimetroAtual,
    required this.horasRodadas,
    required this.horasNaPosicaoAtual,
    required this.mediaHistoricaHoras,
    required this.fonteMedia,
    required this.horasRestantes,
    required this.totalInversoes,
    required this.intervaloMedioInversoes,
    required this.alertaInversaoProxima,
    required this.ultimoFechamento,
    required this.diasDesdeUltimaInspecao,
    required this.dataReferenciaAtual,
    required this.statusAlerta,
  });
}

class PredicaoMandibulaService {
  static PredicaoMandibulaResultado calcular({
    required CicloRevestimento ciclo,
    required List<RegistroTroca> historicoTrocas,
    double regimeHorasDia = regimeReferenciaPadrao,
    DateTime? agora,
  }) {
    final now = agora ?? DateTime.now();

    // 1. Média histórica de referência (Substituídos <= 1.000h)
    // Insight 1: usa média do fabricante se houver >= 3 trocas; senão, média geral da peça.
    final validosPeca = historicoTrocas
        .where((r) =>
            r.isSubstituido &&
            !r.isOutlierAcima1000 &&
            r.horasBase > 0 &&
            r.equipamentoId == ciclo.equipamentoId &&
            r.componenteNome == ciclo.componenteNome)
        .toList();

    double? mediaRef;
    String fonteMedia = 'Sem histórico';

    final fabCiclo = ciclo.fabricante?.trim();
    if (fabCiclo != null && fabCiclo.isNotEmpty) {
      final fabNorm = HistoricoTrocasService.normalizarFabricante(fabCiclo);
      final doFab = validosPeca
          .where((r) => HistoricoTrocasService.normalizarFabricante(r.fabricante) == fabNorm)
          .toList();
      if (doFab.length >= 3) {
        mediaRef = HistoricoTrocasService.calcularMedia(
          doFab.map((r) => r.horasBase).toList(),
        );
        fonteMedia = 'Média $fabNorm (${doFab.length} trocas)';
      }
    }

    if (mediaRef == null && validosPeca.isNotEmpty) {
      mediaRef = HistoricoTrocasService.calcularMedia(
        validosPeca.map((r) => r.horasBase).toList(),
      );
      fonteMedia = 'Média ${ciclo.componenteNome} (${validosPeca.length} trocas)';
    }

    // 2. Eventos ordenados cronologicamente
    final eventos = List<EventoMandibula>.from(ciclo.eventosMandibula)
      ..sort((a, b) => a.data.compareTo(b.data));

    final inversoes = eventos
        .where((e) => e.tipo == TipoEventoMandibula.inversao)
        .toList();
    final fechamentos = eventos
        .where((e) => e.tipo == TipoEventoMandibula.verificacaoFechamento)
        .toList();

    final horimetroIni = ciclo.horimetroInicialTractian ??
        ciclo.medicaoInicial?.horimetro ??
        0.0;

    double horimetroAtual = horimetroIni;
    DateTime dataRefAtual = ciclo.dataInstalacao;
    for (final ev in eventos) {
      if (ev.horimetro >= horimetroAtual) {
        horimetroAtual = ev.horimetro;
        dataRefAtual = ev.data;
      }
    }

    final horasRodadas = (horimetroAtual - horimetroIni).clamp(0.0, double.infinity);

    final double horimetroUltimaPosicao =
        inversoes.isNotEmpty ? inversoes.last.horimetro : horimetroIni;
    final horasNaPosicaoAtual =
        (horimetroAtual - horimetroUltimaPosicao).clamp(0.0, double.infinity);

    // 3. Intervalo médio entre inversões (Insight 2)
    double? intervaloMedioInversoes;
    if (inversoes.isNotEmpty) {
      final List<double> intervalos = [];
      double anterior = horimetroIni;
      for (final inv in inversoes) {
        final delta = inv.horimetro - anterior;
        if (delta > 0) intervalos.add(delta);
        anterior = inv.horimetro;
      }
      if (intervalos.isNotEmpty) {
        intervaloMedioInversoes = HistoricoTrocasService.calcularMedia(intervalos);
      }
    }

    final ultimoFechamento = fechamentos.isNotEmpty ? fechamentos.last : null;
    final int? diasDesdeUltimaInspecao = ultimoFechamento != null
        ? now.difference(ultimoFechamento.data).inDays.clamp(0, 99999)
        : null;

    // 4. Horas restantes pela média histórica
    final double? horasRestantes =
        mediaRef != null ? (mediaRef - horasRodadas) : null;

    // 5. Alerta de inversão próxima
    bool alertaInversao = false;
    if (ultimoFechamento?.statusFechamento == StatusFechamento.proximoLimite) {
      alertaInversao = true;
    } else if (intervaloMedioInversoes != null &&
        horasNaPosicaoAtual >= intervaloMedioInversoes * 0.85) {
      alertaInversao = true;
    } else if (inversoes.isEmpty &&
        mediaRef != null &&
        horasRodadas >= mediaRef * 0.45) {
      alertaInversao = true;
    }

    // 6. Status de alerta
    AlertaVidaUtil statusAlerta = AlertaVidaUtil.normal;
    if (ultimoFechamento?.statusFechamento == StatusFechamento.semCurso) {
      statusAlerta = AlertaVidaUtil.critico;
    } else if (horasRestantes != null) {
      final dias = horasRestantes / regimeHorasDia;
      if (dias <= 0) {
        statusAlerta = AlertaVidaUtil.vencido;
      } else if (dias <= 7) {
        statusAlerta = AlertaVidaUtil.critico;
      } else if (dias <= 15) {
        statusAlerta = AlertaVidaUtil.atencao;
      }
    }

    return PredicaoMandibulaResultado(
      ciclo: ciclo,
      horimetroInicial: horimetroIni,
      horimetroAtual: horimetroAtual,
      horasRodadas: horasRodadas,
      horasNaPosicaoAtual: horasNaPosicaoAtual,
      mediaHistoricaHoras: mediaRef,
      fonteMedia: fonteMedia,
      horasRestantes: horasRestantes,
      totalInversoes: inversoes.length,
      intervaloMedioInversoes: intervaloMedioInversoes,
      alertaInversaoProxima: alertaInversao,
      ultimoFechamento: ultimoFechamento,
      diasDesdeUltimaInspecao: diasDesdeUltimaInspecao,
      dataReferenciaAtual: dataRefAtual,
      statusAlerta: statusAlerta,
    );
  }
}

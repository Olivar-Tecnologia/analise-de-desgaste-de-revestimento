import 'package:flutter_test/flutter_test.dart';
import 'package:revestimento_app/models/calculo_resultado.dart';
import 'package:revestimento_app/models/ciclo_revestimento.dart';
import 'package:revestimento_app/models/evento_mandibula.dart';
import 'package:revestimento_app/models/registro_troca.dart';
import 'package:revestimento_app/services/predicao_mandibula_service.dart';

void main() {
  group('PredicaoMandibulaService Tests', () {
    final historico = [
      // 3 trocas FORNAC para Mandíbula Fixa (média = 400h)
      RegistroTroca(
        id: 'f1',
        equipamentoId: 'BR-01',
        componenteNome: 'Mandíbula Fixa',
        dataEntrada: DateTime(2025, 1, 1),
        dataSaida: DateTime(2025, 2, 1),
        horasTrabalhadasTractian: 350,
        fabricante: 'FORNAC',
        status: 'Substituído',
      ),
      RegistroTroca(
        id: 'f2',
        equipamentoId: 'BR-01',
        componenteNome: 'Mandíbula Fixa',
        dataEntrada: DateTime(2025, 2, 1),
        dataSaida: DateTime(2025, 3, 1),
        horasTrabalhadasTractian: 400,
        fabricante: 'FORNAC',
        status: 'Substituído',
      ),
      RegistroTroca(
        id: 'f3',
        equipamentoId: 'BR-01',
        componenteNome: 'Mandíbula Fixa',
        dataEntrada: DateTime(2025, 3, 1),
        dataSaida: DateTime(2025, 4, 1),
        horasTrabalhadasTractian: 450,
        fabricante: 'FORNAC',
        status: 'Substituído',
      ),
      // 1 troca IMIC (800h) -> média geral = (350+400+450+800)/4 = 500h
      RegistroTroca(
        id: 'i1',
        equipamentoId: 'BR-01',
        componenteNome: 'Mandíbula Fixa',
        dataEntrada: DateTime(2025, 4, 1),
        dataSaida: DateTime(2025, 5, 1),
        horasTrabalhadasTractian: 800,
        fabricante: 'IMIC',
        status: 'Substituído',
      ),
      // Outlier > 1000h deve ser ignorado
      RegistroTroca(
        id: 'out1',
        equipamentoId: 'BR-01',
        componenteNome: 'Mandíbula Fixa',
        dataEntrada: DateTime(2025, 5, 1),
        dataSaida: DateTime(2025, 7, 1),
        horasTrabalhadasTractian: 1432,
        fabricante: 'FORNAC',
        status: 'Substituído',
      ),
    ];

    test('deve usar média do fabricante quando >= 3 trocas e controlar inversões livres', () {
      final ciclo = CicloRevestimento(
        cpf: '01010126',
        equipamentoId: 'BR-01',
        componenteCodigo: '01',
        componenteNome: 'Mandíbula Fixa',
        dataInstalacao: DateTime(2026, 12, 1),
        fabricante: 'FORNAC',
        horimetroInicialTractian: 10000,
        medicoes: const [],
        eventosMandibula: [
          EventoMandibula(
            id: 'e1',
            tipo: TipoEventoMandibula.inversao,
            data: DateTime(2026, 12, 10),
            horimetro: 10150,
          ),
          EventoMandibula(
            id: 'e2',
            tipo: TipoEventoMandibula.inversao,
            data: DateTime(2026, 12, 18),
            horimetro: 10300,
          ),
          EventoMandibula(
            id: 'e3',
            tipo: TipoEventoMandibula.verificacaoFechamento,
            data: DateTime(2026, 12, 20),
            horimetro: 10320,
            aberturaPolegadas: '3.1/2"',
            statusFechamento: StatusFechamento.noPadrao,
          ),
        ],
      );

      final res = PredicaoMandibulaService.calcular(
        ciclo: ciclo,
        historicoTrocas: historico,
        agora: DateTime(2026, 12, 23),
      );

      // Média FORNAC (n=3) = 400h; rodadas = 320h -> restantes = 80h
      expect(res.mediaHistoricaHoras, 400.0);
      expect(res.fonteMedia, 'Média FORNAC (3 trocas)');
      expect(res.horasRodadas, 320.0);
      expect(res.horasNaPosicaoAtual, 20.0);
      expect(res.horasRestantes, 80.0);
      expect(res.totalInversoes, 2);
      expect(res.intervaloMedioInversoes, 150.0);
      expect(res.diasDesdeUltimaInspecao, 3);
      expect(res.statusAlerta, AlertaVidaUtil.critico); // 80/18 = 4.4 dias <= 7
    });

    test('deve fazer fallback para média geral da peça quando fabricante < 3 trocas e marcar sem curso como crítico', () {
      final ciclo = CicloRevestimento(
        cpf: '01010226',
        equipamentoId: 'BR-01',
        componenteCodigo: '01',
        componenteNome: 'Mandíbula Fixa',
        dataInstalacao: DateTime(2026, 12, 1),
        fabricante: 'IMIC', // apenas 1 troca no histórico -> fallback média geral = 500h
        horimetroInicialTractian: 10000,
        medicoes: const [],
        eventosMandibula: [
          EventoMandibula(
            id: 'e1',
            tipo: TipoEventoMandibula.verificacaoFechamento,
            data: DateTime(2026, 12, 22),
            horimetro: 10100,
            aberturaPolegadas: '4"',
            statusFechamento: StatusFechamento.semCurso,
          ),
        ],
      );

      final res = PredicaoMandibulaService.calcular(
        ciclo: ciclo,
        historicoTrocas: historico,
        agora: DateTime(2026, 12, 23),
      );

      expect(res.mediaHistoricaHoras, 500.0);
      expect(res.fonteMedia, 'Média Mandíbula Fixa (4 trocas)');
      expect(res.horasRestantes, 400.0);
      expect(res.statusAlerta, AlertaVidaUtil.critico); // semCurso força crítico
    });

    test('deve serializar e desserializar CicloRevestimento com eventosMandibula', () {
      final ciclo = CicloRevestimento(
        cpf: '01010326',
        equipamentoId: 'BR-01',
        componenteCodigo: '01',
        componenteNome: 'Mandíbula Fixa',
        dataInstalacao: DateTime(2026, 12, 1),
        medicoes: const [],
        eventosMandibula: [
          EventoMandibula(
            id: 'e1',
            tipo: TipoEventoMandibula.verificacaoFechamento,
            data: DateTime(2026, 12, 10),
            horimetro: 10120,
            aberturaPolegadas: '3.1/2"',
            statusFechamento: StatusFechamento.proximoLimite,
            observacao: 'Quase sem curso',
          ),
        ],
      );

      final decoded = CicloRevestimento.fromJson(ciclo.toJson());
      expect(decoded.eventosMandibula.length, 1);
      expect(decoded.eventosMandibula.first.aberturaPolegadas, '3.1/2"');
      expect(decoded.eventosMandibula.first.statusFechamento, StatusFechamento.proximoLimite);
      expect(decoded.eventosMandibula.first.observacao, 'Quase sem curso');
    });
  });
}

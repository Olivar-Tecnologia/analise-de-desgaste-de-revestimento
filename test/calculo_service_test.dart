import 'package:flutter_test/flutter_test.dart';
import 'package:revestimento_app/models/ciclo_revestimento.dart';
import 'package:revestimento_app/models/medicao.dart';
import 'package:revestimento_app/services/calculo_service.dart';

void main() {
  group('CalculoService Tests', () {
    test('deve calcular corretamente desgaste, taxa mm/h e horas restantes', () {
      final ciclo = CicloRevestimento(
        cpf: '02010126',
        equipamentoId: 'BR-02',
        componenteCodigo: '01',
        componenteNome: 'Manto',
        dataInstalacao: DateTime(2026, 7, 1),
        margemDescarte: 25.0,
        medicoes: [
          Medicao(
            id: 'm0',
            data: DateTime(2026, 7, 1),
            horimetro: 0.0,
            tipo: TipoMedicao.inicial,
            espessuras: {'A': 31.0, 'B': 53.0, 'C': 86.0, 'D': 43.0},
          ),
          Medicao(
            id: 'm1',
            data: DateTime(2026, 8, 10),
            horimetro: 511.0,
            tipo: TipoMedicao.intermediaria,
            espessuras: {'A': 29.0, 'B': 37.0, 'C': 35.0, 'D': 30.0},
          ),
        ],
      );

      final resultado = CalculoService.calcularCiclo(ciclo);

      // Ponto A: Novo = 31, Atual = 29 -> Desgaste = 2.0
      // Taxa = 2.0 / 511 = 0.00391389 mm/h
      // Limite = 31 * 0.25 = 7.75 mm
      // Residual = 29 - 7.75 = 21.25 mm
      // Horas restantes = 21.25 / (2.0 / 511) = 5429.375 h
      final pontoA = resultado.porPonto['A']!;
      expect(pontoA.desgasteAcumulado, closeTo(2.0, 0.01));
      expect(pontoA.taxaGlobal, closeTo(2.0 / 511.0, 0.0001));
      expect(pontoA.limiteDescarte, closeTo(7.75, 0.01));
      expect(pontoA.espessuraResidual, closeTo(21.25, 0.01));
      expect(pontoA.horasRestantes, closeTo(5429.375, 0.1));

      // Ponto C: Novo = 86, Atual = 35 -> Desgaste = 51.0
      // Taxa = 51.0 / 511 = 0.0998043 mm/h
      // Limite = 86 * 0.25 = 21.5 mm
      // Residual = 35 - 21.5 = 13.5 mm
      // Horas restantes = 13.5 / (51.0 / 511) = 135.26 h
      final pontoC = resultado.porPonto['C']!;
      expect(pontoC.desgasteAcumulado, closeTo(51.0, 0.01));
      expect(pontoC.taxaGlobal, closeTo(51.0 / 511.0, 0.0001));
      expect(pontoC.limiteDescarte, closeTo(21.5, 0.01));
      expect(pontoC.espessuraResidual, closeTo(13.5, 0.01));
      expect(pontoC.horasRestantes, closeTo(135.26, 0.1));

      // Ponto C é o ponto crítico do Manto
      expect(resultado.pontoCritico, equals('C'));
      expect(resultado.horasRestantes, closeTo(135.26, 0.1));

      // Projeções por regime (8h, 16h, 18h, 24h)
      expect(resultado.projecoesRegime.keys, containsAll([8.0, 16.0, 18.0, 24.0]));
      expect(resultado.projecoesRegime.containsKey(19.0), isFalse);
      expect(resultado.projecoesRegime.containsKey(22.0), isFalse);

      final projecao18h = resultado.projecoesRegime[18.0]!;
      expect(projecao18h.diasRestantes, closeTo(135.26 / 18.0, 0.05));

      final projecao24h = resultado.projecoesRegime[24.0]!;
      expect(projecao24h.diasRestantes, closeTo(135.26 / 24.0, 0.05));
    });

    test('deve calcular taxa de desgaste por intervalo entre medições intermediárias', () {
      final ciclo = CicloRevestimento(
        cpf: '02021026',
        equipamentoId: 'BR-02',
        componenteCodigo: '02',
        componenteNome: 'Bojo',
        dataInstalacao: DateTime(2026, 7, 1),
        margemDescarte: 25.0,
        medicoes: [
          Medicao(
            id: 'm0',
            data: DateTime(2026, 7, 1),
            horimetro: 0.0,
            tipo: TipoMedicao.inicial,
            espessuras: {'A': 30.0, 'B': 50.0, 'C': 62.0, 'D': 80.0},
          ),
          Medicao(
            id: 'm1',
            data: DateTime(2026, 7, 18),
            horimetro: 250.0,
            tipo: TipoMedicao.intermediaria,
            espessuras: {'A': 29.0, 'B': 40.0, 'C': 49.0, 'D': 60.0},
          ),
          Medicao(
            id: 'm2',
            data: DateTime(2026, 8, 10),
            horimetro: 511.0,
            tipo: TipoMedicao.intermediaria,
            espessuras: {'A': 28.0, 'B': 30.0, 'C': 36.0, 'D': 40.0},
          ),
        ],
      );

      final resultado = CalculoService.calcularCiclo(ciclo);
      final pontoB = resultado.porPonto['B']!;

      // Ponto B M1=40, M2=30 -> Desgaste intervalo = 10mm
      // Delta horímetro = 511 - 250 = 261h
      // Taxa intervalo = 10 / 261 = 0.0383 mm/h
      expect(pontoB.desgasteIntervalo, closeTo(10.0, 0.01));
      expect(pontoB.taxaIntervalo, closeTo(10.0 / 261.0, 0.0001));
    });

    test('deve calcular corretamente desgaste para o britador HP200 (A:33, B:55, C:60, D:78)', () {
      final cicloHP200 = CicloRevestimento(
        cpf: '03010126',
        equipamentoId: 'BR-03',
        componenteCodigo: '01',
        componenteNome: 'Manto',
        dataInstalacao: DateTime(2026, 7, 10),
        margemDescarte: 25.0,
        medicoes: [
          Medicao(
            id: 'hp200_m0',
            data: DateTime(2026, 7, 10),
            horimetro: 0.0,
            tipo: TipoMedicao.inicial,
            espessuras: {'A': 33.0, 'B': 55.0, 'C': 60.0, 'D': 78.0},
          ),
          Medicao(
            id: 'hp200_m1',
            data: DateTime(2026, 8, 5),
            horimetro: 340.0,
            tipo: TipoMedicao.intermediaria,
            espessuras: {'A': 30.0, 'B': 46.0, 'C': 48.0, 'D': 60.0},
          ),
        ],
      );

      final resultado = CalculoService.calcularCiclo(cicloHP200);

      // Ponto A: Novo = 33, Atual = 30 -> Desgaste = 3.0 mm
      // Limite = 33 * 0.25 = 8.25 mm
      // Residual = 30 - 8.25 = 21.75 mm
      // Taxa = 3.0 / 340 = 0.0088235 mm/h
      final pontoA = resultado.porPonto['A']!;
      expect(pontoA.desgasteAcumulado, closeTo(3.0, 0.01));
      expect(pontoA.limiteDescarte, closeTo(8.25, 0.01));
      expect(pontoA.espessuraResidual, closeTo(21.75, 0.01));
      expect(pontoA.taxaGlobal, closeTo(3.0 / 340.0, 0.0001));

      // Ponto D: Novo = 78, Atual = 60 -> Desgaste = 18.0 mm
      // Limite = 78 * 0.25 = 19.5 mm
      // Residual = 60 - 19.5 = 40.5 mm
      // Taxa = 18.0 / 340 = 0.052941 mm/h
      final pontoD = resultado.porPonto['D']!;
      expect(pontoD.desgasteAcumulado, closeTo(18.0, 0.01));
      expect(pontoD.limiteDescarte, closeTo(19.5, 0.01));
      expect(pontoD.espessuraResidual, closeTo(40.5, 0.01));
      expect(pontoD.taxaGlobal, closeTo(18.0 / 340.0, 0.0001));
    });
  });
}

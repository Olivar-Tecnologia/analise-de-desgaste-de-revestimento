import 'package:flutter_test/flutter_test.dart';
import 'package:revestimento_app/models/ciclo_revestimento.dart';
import 'package:revestimento_app/models/medicao.dart';
import 'package:revestimento_app/models/registro_troca.dart';
import 'package:revestimento_app/services/historico_trocas_service.dart';

void main() {
  group('HistoricoTrocasService Tests', () {
    final registros = [
      RegistroTroca(
        id: 'r1',
        equipamentoId: 'BR-02',
        componenteNome: 'Manto',
        numeroDoc: '100',
        dataEntrada: DateTime(2025, 1, 1),
        dataSaida: DateTime(2025, 2, 1),
        horimetroInicialTractian: 1000,
        horimetroFinalTractian: 1400,
        horasTrabalhadasTractian: 400,
        horimetroInicialProd: 900,
        horimetroFinalProd: 1280,
        horasTrabalhadasProd: 380,
        diasEmOperacao: 31,
        tonRomProcessada: 240000,
        tonPorHora: 631.5,
        perfil: 'Grosso',
        fabricante: 'ONIX',
        status: 'Substituído',
      ),
      RegistroTroca(
        id: 'r2',
        equipamentoId: 'BR-02',
        componenteNome: 'Manto',
        numeroDoc: '101',
        dataEntrada: DateTime(2025, 2, 1),
        dataSaida: DateTime(2025, 3, 10),
        horimetroInicialTractian: 1400,
        horimetroFinalTractian: 2000,
        horasTrabalhadasTractian: 600,
        horimetroInicialProd: 1280,
        horimetroFinalProd: 1850,
        horasTrabalhadasProd: 570,
        diasEmOperacao: 37,
        tonRomProcessada: 350000,
        tonPorHora: 614.0,
        perfil: 'Grosso',
        fabricante: 'ONIX ESPECIAL',
        status: 'Substituído',
      ),
      RegistroTroca(
        id: 'r3',
        equipamentoId: 'BR-02',
        componenteNome: 'Manto',
        numeroDoc: '102',
        dataEntrada: DateTime(2025, 3, 10),
        dataSaida: DateTime(2025, 5, 1),
        horimetroInicialTractian: 2000,
        horimetroFinalTractian: 2800,
        horasTrabalhadasTractian: 800,
        horimetroInicialProd: 1850,
        horimetroFinalProd: 2600,
        horasTrabalhadasProd: 750,
        diasEmOperacao: 52,
        tonRomProcessada: 460000,
        tonPorHora: 613.3,
        perfil: 'Grosso',
        fabricante: 'FORNAC',
        status: 'Substituído',
      ),
      RegistroTroca(
        id: 'r4_invertido',
        equipamentoId: 'BR-01',
        componenteNome: 'Mandíbula Fixa',
        numeroDoc: '103',
        dataEntrada: DateTime(2025, 4, 1),
        dataSaida: DateTime(2025, 4, 20),
        horimetroInicialTractian: 3000,
        horimetroFinalTractian: 3100,
        horasTrabalhadasTractian: 100,
        diasEmOperacao: 19,
        perfil: 'D-WT',
        fabricante: 'FORNAC',
        status: 'Invertido',
      ),
    ];

    test('deve calcular mediana corretamente para listas ímpares e pares', () {
      expect(HistoricoTrocasService.calcularMediana([400, 600, 800]), 600.0);
      expect(HistoricoTrocasService.calcularMediana([400, 600, 800, 1000]), 700.0);
      expect(HistoricoTrocasService.calcularMediana([]), 0.0);
    });

    test('deve avaliar desempenho com tolerância de ±5% sobre a mediana', () {
      const mediana = 500.0;
      expect(HistoricoTrocasService.avaliarDesempenho(525.0, mediana), DesempenhoTroca.naMediana);
      expect(HistoricoTrocasService.avaliarDesempenho(475.0, mediana), DesempenhoTroca.naMediana);
      expect(HistoricoTrocasService.avaliarDesempenho(526.0, mediana), DesempenhoTroca.acima);
      expect(HistoricoTrocasService.avaliarDesempenho(474.0, mediana), DesempenhoTroca.abaixo);
    });

    test('deve considerar apenas Substituído e unificar ONIX variantes na mediana e máximo', () {
      final analise = HistoricoTrocasService.analisar(
        todosRegistros: registros,
        equipamentoId: 'TODOS',
        componenteNome: 'TODAS',
        fabricante: 'TODOS',
      );

      // r4_invertido deve ser ignorado -> 3 registros
      expect(analise.registrosTabela.length, 3);
      expect(analise.medianaReferencia, 600.0);
      expect(analise.ultimaTroca?.id, 'r3');
      expect(analise.desempenhoUltimaTroca, DesempenhoTroca.acima);
      expect(analise.registroRecorde?.id, 'r3');

      // Apenas 2 fornecedores: FORNAC (mediana 800, max 800) e ONIX (400 e 600 -> mediana 500, max 600)
      expect(analise.resumosPorFornecedor.length, 2);
      final fornac = analise.resumosPorFornecedor.firstWhere((f) => f.fabricante == 'FORNAC');
      final onix = analise.resumosPorFornecedor.firstWhere((f) => f.fabricante == 'ONIX');
      expect(fornac.medianaHoras, 800.0);
      expect(fornac.maxHoras, 800.0);
      expect(onix.quantidade, 2);
      expect(onix.medianaHoras, 500.0);
      expect(onix.maxHoras, 600.0);
    });

    test('deve sugerir últimos horímetros iniciais para nova montagem ou troca', () {
      final sug = HistoricoTrocasService.sugerirHorimetrosIniciais(
        registros,
        'BR-02',
        'Manto',
      );
      expect(sug.tractian, 2800.0);
      expect(sug.prod, 2600.0);
    });

    test('deve serializar e desserializar CicloRevestimento com novos campos e RegistroTroca', () {
      final ciclo = CicloRevestimento(
        cpf: '02010526',
        equipamentoId: 'BR-02',
        componenteCodigo: '01',
        componenteNome: 'Manto',
        dataInstalacao: DateTime(2026, 12, 9),
        perfil: 'Grosso',
        fabricante: 'FORNAC',
        numeroDoc: '229099',
        horimetroInicialTractian: 8676,
        horimetroInicialProd: 9056.41,
        observacoes: 'Fornecedor FORNAC liga especial',
        medicoes: [
          Medicao(
            id: 'm0',
            data: DateTime(2026, 12, 9),
            horimetro: 0,
            tipo: TipoMedicao.inicial,
            espessuras: {'A': 31, 'B': 53, 'C': 86, 'D': 43},
          ),
        ],
      );

      final decodedCiclo = CicloRevestimento.fromJson(ciclo.toJson());
      expect(decodedCiclo.perfil, 'Grosso');
      expect(decodedCiclo.fabricante, 'FORNAC');
      expect(decodedCiclo.numeroDoc, '229099');
      expect(decodedCiclo.horimetroInicialTractian, 8676);
      expect(decodedCiclo.horimetroInicialProd, 9056.41);
      expect(decodedCiclo.observacoes, 'Fornecedor FORNAC liga especial');

      final reg = registros.first;
      final decodedReg = RegistroTroca.fromJson(reg.toJson());
      expect(decodedReg.id, reg.id);
      expect(decodedReg.horasBase, 400.0);
      expect(decodedReg.horasTrabalhadasProd, 380.0);
    });
  });
}

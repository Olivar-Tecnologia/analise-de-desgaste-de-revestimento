import 'package:flutter_test/flutter_test.dart';
import 'package:revestimento_app/models/ciclo_revestimento.dart';
import 'package:revestimento_app/models/medicao.dart';
import 'package:revestimento_app/models/registro_troca.dart';
import 'package:revestimento_app/services/historico_trocas_service.dart';

void main() {
  group('HistoricoTrocasService Tests', () {
    final registros = [
      RegistroTroca(
        id: 'r1_2024',
        equipamentoId: 'BR-02',
        componenteNome: 'Manto',
        numeroDoc: '100',
        dataEntrada: DateTime(2024, 1, 1),
        dataSaida: DateTime(2024, 2, 1),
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
        id: 'r2_2025',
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
        id: 'r3_2026',
        equipamentoId: 'BR-02',
        componenteNome: 'Manto',
        numeroDoc: '102',
        dataEntrada: DateTime(2026, 3, 10),
        dataSaida: DateTime(2026, 5, 1),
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
      RegistroTroca(
        id: 'r5_outlier_1000',
        equipamentoId: 'BR-02',
        componenteNome: 'Manto',
        numeroDoc: '104',
        dataEntrada: DateTime(2026, 5, 1),
        dataSaida: DateTime(2026, 9, 1),
        horimetroInicialTractian: 2800,
        horimetroFinalTractian: 4050,
        horasTrabalhadasTractian: 1250,
        horimetroInicialProd: 2600,
        horimetroFinalProd: 3650,
        horasTrabalhadasProd: 1050,
        diasEmOperacao: 123,
        tonRomProcessada: 650000,
        tonPorHora: 619.0,
        perfil: 'Grosso',
        fabricante: 'FORNAC',
        status: 'Substituído',
      ),
    ];

    test('deve calcular média corretamente', () {
      expect(HistoricoTrocasService.calcularMedia([400, 600, 800]), 600.0);
      expect(HistoricoTrocasService.calcularMedia([400, 600]), 500.0);
      expect(HistoricoTrocasService.calcularMedia([]), 0.0);
    });

    test('deve avaliar desempenho com tolerância de ±5% sobre a média', () {
      const media = 500.0;
      expect(HistoricoTrocasService.avaliarDesempenho(525.0, media), DesempenhoTroca.naMedia);
      expect(HistoricoTrocasService.avaliarDesempenho(475.0, media), DesempenhoTroca.naMedia);
      expect(HistoricoTrocasService.avaliarDesempenho(526.0, media), DesempenhoTroca.acima);
      expect(HistoricoTrocasService.avaliarDesempenho(474.0, media), DesempenhoTroca.abaixo);
    });

    test('deve desconsiderar > 1000h nos cálculos e gráficos mantendo-o na tabela, e calcular evolução anual', () {
      final analise = HistoricoTrocasService.analisar(
        todosRegistros: registros,
        equipamentoId: 'TODOS',
        componenteNome: 'TODAS',
        fabricante: 'TODOS',
      );

      // Na tabela aparecem todos os 4 Substituídos (inclui r5_outlier_1000, exclui r4_invertido)
      expect(analise.registrosTabela.length, 4);
      expect(analise.qtdForaDaMedia, 1);

      // Nos cálculos e gráfico cronológico entram apenas os 3 <= 1000h (400, 600, 800) -> média 600h
      expect(analise.registrosCronologicos.length, 3);
      expect(analise.mediaReferencia, 600.0);
      expect(analise.mediaFiltrada, 600.0);
      expect(analise.ultimaTroca?.id, 'r3_2026');
      expect(analise.desempenhoUltimaTroca, DesempenhoTroca.acima);
      expect(analise.registroRecorde?.id, 'r3_2026');

      // Outlier avaliado como foraDaMedia
      final outlier = analise.registrosTabela.firstWhere((r) => r.id == 'r5_outlier_1000');
      expect(
        HistoricoTrocasService.avaliarRegistro(outlier, analise.mediaReferencia),
        DesempenhoTroca.foraDaMedia,
      );

      // Evolução anual: 2024 (400h), 2025 (600h, +50%), 2026 (800h, +33.3%)
      expect(analise.evolucaoAnual.length, 3);
      expect(analise.evolucaoAnual[0].ano, 2024);
      expect(analise.evolucaoAnual[0].mediaHoras, 400.0);
      expect(analise.evolucaoAnual[0].variacaoPercentualAnterior, isNull);

      expect(analise.evolucaoAnual[1].ano, 2025);
      expect(analise.evolucaoAnual[1].mediaHoras, 600.0);
      expect(analise.evolucaoAnual[1].variacaoPercentualAnterior, closeTo(50.0, 0.01));

      expect(analise.evolucaoAnual[2].ano, 2026);
      expect(analise.evolucaoAnual[2].mediaHoras, 800.0);
      expect(analise.evolucaoAnual[2].variacaoPercentualAnterior, closeTo(33.33, 0.05));
    });

    test('deve incluir revestimentos Em uso na tabela sem entrar no cálculo das médias', () {
      final cicloAtivo = CicloRevestimento(
        cpf: '02010526',
        equipamentoId: 'BR-02',
        componenteCodigo: '01',
        componenteNome: 'Manto',
        dataInstalacao: DateTime(2026, 12, 10),
        perfil: 'Grosso',
        fabricante: 'FORNAC',
        numeroDoc: '229111',
        horimetroInicialTractian: 8676,
        horimetroInicialProd: 9056.41,
        observacoes: 'Montagem nova',
        medicoes: [
          Medicao(
            id: 'm0',
            data: DateTime(2026, 12, 10),
            horimetro: 0,
            tipo: TipoMedicao.inicial,
            espessuras: {'A': 31, 'B': 53, 'C': 86, 'D': 43},
          ),
        ],
      );

      final analise = HistoricoTrocasService.analisar(
        todosRegistros: registros,
        ciclosAtivos: [cicloAtivo],
        equipamentoId: 'TODOS',
        componenteNome: 'TODAS',
        fabricante: 'TODOS',
      );

      // Tabela deve conter o registro Em uso no topo + 4 Substituídos = 5
      expect(analise.registrosTabela.length, 5);
      expect(analise.registrosTabela.first.isEmUso, isTrue);
      expect(analise.registrosTabela.first.cpfCiclo, '02010526');
      expect(
        HistoricoTrocasService.avaliarRegistro(
          analise.registrosTabela.first,
          analise.mediaReferencia,
        ),
        DesempenhoTroca.emUso,
      );

      // Cálculos de média continuam exatamente os mesmos (600.0)
      expect(analise.mediaReferencia, 600.0);
      expect(analise.mediaFiltrada, 600.0);
      expect(analise.registrosCronologicos.length, 3);
    });

    test('deve sugerir últimos horímetros iniciais para nova montagem ou troca', () {
      final sug = HistoricoTrocasService.sugerirHorimetrosIniciais(
        registros,
        'BR-02',
        'Manto',
      );
      expect(sug.tractian, 4050.0);
      expect(sug.prod, 3650.0);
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

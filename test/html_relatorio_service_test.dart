import 'package:flutter_test/flutter_test.dart';
import 'package:revestimento_app/models/ciclo_revestimento.dart';
import 'package:revestimento_app/models/equipamento.dart';
import 'package:revestimento_app/models/medicao.dart';
import 'package:revestimento_app/services/html_relatorio_service.dart';
import 'package:revestimento_app/services/pdf_service.dart';

void main() {
  group('HtmlRelatorioService & PdfService Tests', () {
    final equip = Equipamento.defaultEquipamentos().firstWhere((e) => e.id == 'BR-02');
    final cicloManto = CicloRevestimento(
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
          espessuras: {'A': 56.0, 'B': 56.0, 'C': 78.0, 'D': 43.0},
        ),
        Medicao(
          id: 'm1',
          data: DateTime(2026, 7, 15),
          horimetro: 31.0,
          tipo: TipoMedicao.intermediaria,
          espessuras: {'A': 55.0, 'B': 55.0, 'C': 76.0, 'D': 40.0},
        ),
      ],
    );

    test('deve gerar relatorio HTML com grafico em linha, horimetro no resumo e duas paginas', () {
      final html = HtmlRelatorioService.gerarHtmlRelatorio(
        equipamento: equip,
        ciclosAtivos: [cicloManto],
        inspetor: 'Fernando Sanchez',
        regimeHorasDia: 16.0,
      );

      // Verifica estrutura de páginas
      expect(html, contains('id="pagina-1"'));
      expect(html, contains('id="pagina-2"'));
      expect(html, contains('page-break'));

      // Verifica recursos de edição interativa
      expect(html, contains('contenteditable="true"'));
      expect(html, contains('adicionarKpi()'));
      expect(html, contains('removerKpi(this)'));
      expect(html, contains('kpi-container'));

      // Verifica cabeçalhos e metadados
      expect(html, contains('BR-02'));
      expect(html, contains('Fernando Sanchez'));
      expect(html, contains('16 h/dia'));
      expect(html, contains('8 h/dia (1 turno)'));
      expect(html, contains('16 h/dia (2 turnos)'));
      expect(html, contains('18 h/dia (2 turnos)'));
      expect(html, contains('24 h/dia (3 turnos)'));

      // Verifica a presença do horímetro da última medição no título do Resumo
      expect(html, contains('RESUMO — MANTO HORIMETRO 31 H'));

      // Verifica a presença do gráfico em linha (Perfil de Espessura) e suas legendas
      expect(html, contains('Perfil de Espessura (mm)'));
      expect(html, contains('Novo (M0)'));
      expect(html, contains('Atual'));
      expect(html, contains('Limite Descarte'));
      expect(html, contains('polyline'));

      // Verifica a Página 2 com as fórmulas conforme solicitado
      expect(html, contains('MEMÓRIA DE CÁLCULO DETALHADA E FÓRMULAS DE DESGASTE'));
      expect(html, contains('PONTO B'));
      expect(html, contains('Desgaste'));
      expect(html, contains('Taxa'));
      expect(html, contains('Limite'));
      expect(html, contains('Horas restantes:'));
      expect(html, contains('Dias restantes:'));

      // Verifica se traz a data prevista para a troca
      expect(html, contains('Data prevista para a troca:'));
      expect(html, contains('Data Prevista'));
    });

    test('deve gerar relatorio PDF binario sem erros', () async {
      final pdfBytes = await PdfService.gerarRelatorioPdf(
        equipamento: equip,
        ciclosAtivos: [cicloManto],
        inspetor: 'Fernando Sanchez',
        regimeHorasDia: 16.0,
      );

      expect(pdfBytes, isNotNull);
      expect(pdfBytes.length, greaterThan(1000));
    });
  });
}

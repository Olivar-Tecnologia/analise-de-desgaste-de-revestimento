import 'package:flutter_test/flutter_test.dart';
import 'package:revestimento_app/models/ciclo_revestimento.dart';
import 'package:revestimento_app/services/cpf_service.dart';

void main() {
  group('CpfService Tests', () {
    test('deve gerar CPF no formato de 8 dígitos EECCSSAA corretamente', () {
      // BR-02 (02), Manto (01), Sequencial 1, Ano 2026 -> 02010126
      final cpfManto = CpfService.gerarCPF(
        codigoEquipamento: '02',
        codigoComponente: '01',
        sequencial: 1,
        ano: 2026,
      );
      expect(cpfManto, equals('02010126'));

      // BR-02 (02), Bojo (02), Sequencial 10, Ano 2026 -> 02021026
      final cpfBojo = CpfService.gerarCPF(
        codigoEquipamento: '02',
        codigoComponente: '02',
        sequencial: 10,
        ano: 2026,
      );
      expect(cpfBojo, equals('02021026'));

      // BR-01 (01), Mandíbula Fixa (01), Sequencial 1, Ano 2026 -> 01010126
      final cpfMandibulaFixa = CpfService.gerarCPF(
        codigoEquipamento: '01',
        codigoComponente: '01',
        sequencial: 1,
        ano: 2026,
      );
      expect(cpfMandibulaFixa, equals('01010126'));

      // BR-03 (03), Manto (01), Sequencial 1, Ano 2026 -> 03010126
      final cpfBR03Manto = CpfService.gerarCPF(
        codigoEquipamento: '03',
        codigoComponente: '01',
        sequencial: 1,
        ano: 2026,
      );
      expect(cpfBR03Manto, equals('03010126'));

      // BR-04 (04), Bojo (02), Sequencial 1, Ano 2026 -> 04020126
      final cpfBR04Bojo = CpfService.gerarCPF(
        codigoEquipamento: '04',
        codigoComponente: '02',
        sequencial: 1,
        ano: 2026,
      );
      expect(cpfBR04Bojo, equals('04020126'));
    });

    test('deve validar CPFs válidos e inválidos', () {
      expect(CpfService.validarCPF('02021026'), isTrue);
      expect(CpfService.validarCPF('01010126'), isTrue);
      expect(CpfService.validarCPF('0202102'), isFalse); // 7 dígitos
      expect(CpfService.validarCPF('020210269'), isFalse); // 9 dígitos
      expect(CpfService.validarCPF('0202102A'), isFalse); // Caractere não numérico
    });

    test('deve decodificar o CPF em equipamento, componente, sequencial e ano', () {
      final dec = CpfService.decodificarCPF('02021026');
      expect(dec, isNotNull);
      expect(dec!['equipamento'], equals('02'));
      expect(dec['componente'], equals('02'));
      expect(dec['sequencial'], equals('10'));
      expect(dec['ano'], equals('26'));
    });

    test('deve autoincrementar o sequencial com base no histórico existente', () {
      final historico = [
        CicloRevestimento(
          cpf: '02020126',
          equipamentoId: 'BR-02',
          componenteCodigo: '02',
          componenteNome: 'Bojo',
          dataInstalacao: DateTime(2026, 1, 1),
          medicoes: [],
        ),
        CicloRevestimento(
          cpf: '02020226',
          equipamentoId: 'BR-02',
          componenteCodigo: '02',
          componenteNome: 'Bojo',
          dataInstalacao: DateTime(2026, 2, 1),
          medicoes: [],
        ),
      ];

      final proximoSeq = CpfService.proximoSequencial(
        codigoEquipamento: '02',
        codigoComponente: '02',
        ano: 2026,
        historico: historico,
      );

      expect(proximoSeq, equals(3));
    });
  });
}

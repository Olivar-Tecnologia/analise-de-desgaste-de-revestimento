import '../models/ciclo_revestimento.dart';

class CpfService {
  /// Gera o CPF formatado de 8 dígitos: EECCSSAA
  static String gerarCPF({
    required String codigoEquipamento, // ex: '01', '02'
    required String codigoComponente,  // ex: '01', '02'
    required int sequencial,           // ex: 1, 10
    required int ano,                  // ex: 2026 ou 26
  }) {
    final ee = codigoEquipamento.padLeft(2, '0').substring(0, 2);
    final cc = codigoComponente.padLeft(2, '0').substring(0, 2);
    final ss = sequencial.toString().padLeft(2, '0');
    final aa = (ano % 100).toString().padLeft(2, '0');

    return '$ee$cc$ss$aa';
  }

  /// Valida se o CPF possui exatamente 8 dígitos numéricos
  static bool validarCPF(String cpf) {
    final clean = cpf.trim();
    if (clean.length != 8) return false;
    return RegExp(r'^\d{8}$').hasMatch(clean);
  }

  /// Decodifica as partes do CPF
  static Map<String, String>? decodificarCPF(String cpf) {
    final clean = cpf.trim();
    if (!validarCPF(clean)) return null;

    return {
      'equipamento': clean.substring(0, 2),
      'componente': clean.substring(2, 4),
      'sequencial': clean.substring(4, 6),
      'ano': clean.substring(6, 8),
    };
  }

  /// Retorna o próximo número sequencial para um equipamento, componente e ano
  static int proximoSequencial({
    required String codigoEquipamento,
    required String codigoComponente,
    required int ano,
    required List<CicloRevestimento> historico,
  }) {
    final aa = (ano % 100).toString().padLeft(2, '0');
    final ee = codigoEquipamento.padLeft(2, '0');
    final cc = codigoComponente.padLeft(2, '0');

    int maiorSeq = 0;

    for (final ciclo in historico) {
      final dec = decodificarCPF(ciclo.cpf);
      if (dec != null) {
        if (dec['equipamento'] == ee &&
            dec['componente'] == cc &&
            dec['ano'] == aa) {
          final seq = int.tryParse(dec['sequencial'] ?? '0') ?? 0;
          if (seq > maiorSeq) {
            maiorSeq = seq;
          }
        }
      }
    }

    return maiorSeq + 1;
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/ciclo_revestimento.dart';
import '../models/medicao.dart';
import '../theme/app_theme.dart';

const Map<String, Color> corPonto = {
  'A': Color(0xFF60A5FA),
  'B': Color(0xFF34D399),
  'C': Color(0xFFFBBF24),
  'D': Color(0xFFF87171),
};

class DialogNovaMedicao extends StatefulWidget {
  final CicloRevestimento ciclo;
  final Function(Medicao) onSalvar;

  const DialogNovaMedicao({
    super.key,
    required this.ciclo,
    required this.onSalvar,
  });

  @override
  State<DialogNovaMedicao> createState() => _DialogNovaMedicaoState();
}

class _DialogNovaMedicaoState extends State<DialogNovaMedicao> {
  DateTime _dataSelecionada = DateTime.now();
  late TextEditingController _horimetroCtrl;
  final TextEditingController _obsCtrl = TextEditingController();
  TipoMedicao _tipoSelecionado = TipoMedicao.intermediaria;

  final Map<String, TextEditingController> _espessuraCtrls = {};

  @override
  void initState() {
    super.initState();
    final ultimaMedicao = widget.ciclo.ultimaMedicao;
    final ultimoHorimetro = ultimaMedicao?.horimetro ?? 0.0;
    _horimetroCtrl = TextEditingController(text: ultimoHorimetro > 0 ? (ultimoHorimetro + 50).toStringAsFixed(0) : '100');

    for (final p in pontosPadrao) {
      final ultimoValor = ultimaMedicao?.espessuras[p] ?? 30.0;
      // sugestão inicial levemente menor que a última medição
      _espessuraCtrls[p] = TextEditingController(text: ultimoValor.toStringAsFixed(1));
    }
  }

  @override
  void dispose() {
    _horimetroCtrl.dispose();
    _obsCtrl.dispose();
    for (final c in _espessuraCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _parse(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '.')) ?? 0.0;

  void _salvar() {
    final horimetro = _parse(_horimetroCtrl);
    if (horimetro <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um horímetro válido maior que zero.')),
      );
      return;
    }

    final espessuras = <String, double>{};
    for (final p in pontosPadrao) {
      final val = _parse(_espessuraCtrls[p]!);
      if (val <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Informe uma espessura válida para o Ponto $p.')),
        );
        return;
      }
      espessuras[p] = val;
    }

    final novaMedicao = Medicao(
      id: 'm_${DateTime.now().millisecondsSinceEpoch}',
      data: _dataSelecionada,
      horimetro: horimetro,
      tipo: _tipoSelecionado,
      espessuras: espessuras,
      observacoes: _obsCtrl.text.trim(),
    );

    widget.onSalvar(novaMedicao);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final dateFormat = DateFormat('dd/MM/yyyy');
    final proximoIndice = widget.ciclo.medicoes.length;

    return AlertDialog(
      backgroundColor: colors.cardSecondaryBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: colors.isDark ? const Color(0xFF2563EB).withValues(alpha: 0.2) : const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(Icons.add_chart, color: colors.primaryLight, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nova Medição M$proximoIndice',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: colors.textPrimary),
                ),
                Text(
                  '${widget.ciclo.componenteNome} · CPF: ${widget.ciclo.cpf}',
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Data e Horímetro
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _dataSelecionada,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: colors.isDark
                                    ? const ColorScheme.dark(
                                        primary: Color(0xFF2563EB),
                                        surface: Color(0xFF1A1D23),
                                      )
                                    : ColorScheme.light(
                                        primary: const Color(0xFF2563EB),
                                        surface: Colors.white,
                                      ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setState(() => _dataSelecionada = picked);
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Data da Medição',
                          prefixIcon: Icon(Icons.calendar_today, size: 16),
                        ),
                        child: Text(
                          dateFormat.format(_dataSelecionada),
                          style: TextStyle(fontSize: 13, color: colors.textPrimary),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _horimetroCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Horímetro (h)',
                        prefixIcon: Icon(Icons.timer, size: 16),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Tipo de medição
              DropdownButtonFormField<TipoMedicao>(
                initialValue: _tipoSelecionado,
                decoration: const InputDecoration(
                  labelText: 'Estágio da Medição',
                ),
                dropdownColor: colors.cardSecondaryBg,
                items: [
                  DropdownMenuItem(
                    value: TipoMedicao.intermediaria,
                    child: Text(TipoMedicao.intermediaria.label, style: TextStyle(color: colors.textPrimary)),
                  ),
                  DropdownMenuItem(
                    value: TipoMedicao.finalTroca,
                    child: Text(TipoMedicao.finalTroca.label, style: TextStyle(color: colors.textPrimary)),
                  ),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _tipoSelecionado = val);
                },
              ),
              const SizedBox(height: 16),

              Text(
                'Espessuras Medidas no Ultrassom (mm)',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: colors.textSecondary),
              ),
              const SizedBox(height: 8),

              // Campos A, B, C, D
              Row(
                children: pontosPadrao.map((p) {
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        children: [
                          Text(
                            'Ponto $p',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: corPonto[p],
                            ),
                          ),
                          const SizedBox(height: 4),
                          TextField(
                            controller: _espessuraCtrls[p],
                            textAlign: TextAlign.center,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                            ],
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              TextField(
                controller: _obsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Observações de Campo (opcional)',
                  hintText: 'Ex: Fechamento ajustado para 16mm',
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancelar', style: TextStyle(color: colors.textSecondary)),
        ),
        ElevatedButton.icon(
          onPressed: _salvar,
          icon: const Icon(Icons.check, size: 18),
          label: const Text('Salvar Medição'),
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

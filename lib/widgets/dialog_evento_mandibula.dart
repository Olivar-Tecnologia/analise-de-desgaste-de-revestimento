import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/ciclo_revestimento.dart';
import '../models/evento_mandibula.dart';
import '../theme/app_theme.dart';

/// Modal para registrar uma verificação de fechamento (meta 3.1/2")
/// ou uma inversão de mandíbula no BR-01.
class DialogEventoMandibula extends StatefulWidget {
  final CicloRevestimento ciclo;
  final TipoEventoMandibula tipoInicial;
  final double horimetroSugerido;
  final int inversoesAtuais;
  final Function(EventoMandibula evento) onSalvar;

  const DialogEventoMandibula({
    super.key,
    required this.ciclo,
    required this.tipoInicial,
    required this.horimetroSugerido,
    required this.inversoesAtuais,
    required this.onSalvar,
  });

  @override
  State<DialogEventoMandibula> createState() => _DialogEventoMandibulaState();
}

class _DialogEventoMandibulaState extends State<DialogEventoMandibula> {
  late TipoEventoMandibula _tipo;
  DateTime _data = DateTime.now();
  late TextEditingController _horimetroCtrl;
  final TextEditingController _aberturaCtrl = TextEditingController(text: '3.1/2"');
  final TextEditingController _obsCtrl = TextEditingController();
  StatusFechamento _statusFechamento = StatusFechamento.noPadrao;

  static const List<String> _aberturasSugeridas = [
    '3.1/2"',
    '3.3/4"',
    '4"',
    '3.1/4"',
  ];

  @override
  void initState() {
    super.initState();
    _tipo = widget.tipoInicial;
    _horimetroCtrl = TextEditingController(
      text: widget.horimetroSugerido > 0
          ? widget.horimetroSugerido.toStringAsFixed(0)
          : '',
    );
  }

  @override
  void dispose() {
    _horimetroCtrl.dispose();
    _aberturaCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  void _salvar() {
    final horimetro =
        double.tryParse(_horimetroCtrl.text.trim().replaceAll(',', '.'));
    if (horimetro == null || horimetro < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informe o horímetro Tractian atual válido.'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    if (_tipo == TipoEventoMandibula.verificacaoFechamento &&
        _aberturaCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informe a abertura medida em polegadas (ex: 3.1/2").'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    final evento = EventoMandibula(
      id: 'ev_${DateTime.now().millisecondsSinceEpoch}',
      tipo: _tipo,
      data: _data,
      horimetro: horimetro,
      aberturaPolegadas: _tipo == TipoEventoMandibula.verificacaoFechamento
          ? _aberturaCtrl.text.trim()
          : null,
      statusFechamento: _tipo == TipoEventoMandibula.verificacaoFechamento
          ? _statusFechamento
          : null,
      observacao: _obsCtrl.text.trim(),
    );

    widget.onSalvar(evento);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final df = DateFormat('dd/MM/yyyy');
    final isInversao = _tipo == TipoEventoMandibula.inversao;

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
              color: (isInversao ? colors.warning : colors.primary)
                  .withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              isInversao ? Icons.autorenew : Icons.straighten,
              color: isInversao ? colors.warning : colors.primaryLight,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isInversao
                      ? 'Registrar ${widget.inversoesAtuais + 1}ª Inversão'
                      : 'Verificar Fechamento (APF)',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  '${widget.ciclo.equipamentoId} · ${widget.ciclo.componenteNome} (CPF ${widget.ciclo.cpf})',
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Seletor rápido de tipo de evento
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Text('Fechamento (3.1/2")'),
                      selected: !isInversao,
                      selectedColor: colors.primary,
                      backgroundColor: colors.innerBoxBg,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: !isInversao ? Colors.white : colors.textSecondary,
                      ),
                      onSelected: (_) => setState(
                          () => _tipo = TipoEventoMandibula.verificacaoFechamento),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: Text('Inversão (${widget.inversoesAtuais + 1}ª)'),
                      selected: isInversao,
                      selectedColor: colors.warning,
                      backgroundColor: colors.innerBoxBg,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isInversao ? Colors.black : colors.textSecondary,
                      ),
                      onSelected: (_) =>
                          setState(() => _tipo = TipoEventoMandibula.inversao),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Data e Horímetro Tractian
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _data,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setState(() => _data = picked);
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Data do Registro',
                          prefixIcon: Icon(Icons.calendar_today, size: 15),
                        ),
                        child: Text(
                          df.format(_data),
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
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(
                        labelText: 'Horímetro Tractian (h)',
                        prefixIcon: Icon(Icons.timer, size: 15),
                      ),
                    ),
                  ),
                ],
              ),

              if (!isInversao) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _aberturaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Abertura Medida (polegadas)',
                    hintText: 'Ex: 3.1/2", 3.3/4", 4"',
                    prefixIcon: Icon(Icons.straighten, size: 16),
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: _aberturasSugeridas
                      .map((ab) => ActionChip(
                            label: Text(ab, style: const TextStyle(fontSize: 11)),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => setState(() => _aberturaCtrl.text = ab),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<StatusFechamento>(
                  initialValue: _statusFechamento,
                  decoration: const InputDecoration(
                    labelText: 'Status do Fechamento',
                    prefixIcon: Icon(Icons.fact_check_outlined, size: 16),
                  ),
                  dropdownColor: colors.cardSecondaryBg,
                  items: StatusFechamento.values
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.label,
                                style: TextStyle(color: colors.textPrimary, fontSize: 13)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _statusFechamento = v);
                  },
                ),
              ] else ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.warning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.warning.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.autorenew, size: 18, color: colors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'A inversão será somada ao histórico da peça sem encerrar o ciclo. O tempo total continuará sendo acumulado até a troca.',
                          style: TextStyle(fontSize: 11, color: colors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),
              TextField(
                controller: _obsCtrl,
                decoration: InputDecoration(
                  labelText: 'Observação (opcional)',
                  hintText: isInversao
                      ? 'Ex: Mandíbula invertida para equalizar desgaste'
                      : 'Ex: Fechamento ajustado após aperto',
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
          label: Text(isInversao ? 'Registrar Inversão' : 'Salvar Verificação'),
          style: ElevatedButton.styleFrom(
            backgroundColor: isInversao ? colors.warning : colors.primary,
            foregroundColor: isInversao ? Colors.black : Colors.white,
            textStyle: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

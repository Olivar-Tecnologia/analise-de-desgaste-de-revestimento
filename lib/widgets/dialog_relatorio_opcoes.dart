import 'package:material_ui/material_ui.dart';
import '../models/calculo_resultado.dart';
import '../models/equipamento.dart';
import '../theme/app_theme.dart';

class DialogRelatorioOpcoes extends StatefulWidget {
  final Equipamento equipamento;
  final Function(String inspetor, double regime) onAbrirHtml;
  final Function(String inspetor, double regime)? onBaixarPdf;

  const DialogRelatorioOpcoes({
    super.key,
    required this.equipamento,
    required this.onAbrirHtml,
    this.onBaixarPdf,
  });

  @override
  State<DialogRelatorioOpcoes> createState() => _DialogRelatorioOpcoesState();
}

class _DialogRelatorioOpcoesState extends State<DialogRelatorioOpcoes> {
  final _formKey = GlobalKey<FormState>();
  final _inspetorController = TextEditingController(text: 'Fernando Henrique');
  double _regimeSelecionado = regimeReferenciaPadrao;

  @override
  void dispose() {
    _inspetorController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return AlertDialog(
      backgroundColor: colors.cardSecondaryBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.border),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: colors.isDark
                  ? const Color(0xFF2563EB).withValues(alpha: 0.2)
                  : const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.description,
              color: colors.primaryLight,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gerar Relatório de Desgaste',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  widget.equipamento.nome,
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: colors.accentInfoBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: colors.primaryLight,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'O relatório possui 2 páginas: Página 1 com KPIs e Resumo Executivo, e Página 2 com a Memória de Cálculo detalhada dos pontos ABCD.',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.isDark
                              ? const Color(0xFFCBD5E1)
                              : const Color(0xFF1D4ED8),
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Inspetor / Responsável Técnico',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _inspetorController,
                decoration: InputDecoration(
                  hintText: 'Ex: Fernando Sanchez',
                  prefixIcon: Icon(
                    Icons.person_outline,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Informe o nome do inspetor';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              Text(
                'Regime Operacional de Referência',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<double>(
                initialValue: _regimeSelecionado,
                decoration: InputDecoration(
                  prefixIcon: Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ),
                dropdownColor: colors.cardSecondaryBg,
                items: regimesOperacionaisPadrao
                    .map(
                      (reg) => DropdownMenuItem<double>(
                        value: reg,
                        child: Text(
                          labelRegimeOperacional(reg, comBarraDia: true),
                          style: TextStyle(color: colors.textPrimary),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _regimeSelecionado = val);
                  }
                },
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancelar',
            style: TextStyle(color: colors.textSecondary),
          ),
        ),
        if (widget.onBaixarPdf != null)
          OutlinedButton.icon(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                final inspetor = _inspetorController.text.trim();
                Navigator.of(context).pop();
                widget.onBaixarPdf!(inspetor, _regimeSelecionado);
              }
            },
            icon: const Icon(Icons.download, size: 15),
            label: const Text('Baixar PDF'),
            style: OutlinedButton.styleFrom(
              foregroundColor: colors.textSecondary,
              side: BorderSide(color: colors.border),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              textStyle: const TextStyle(fontSize: 12),
            ),
          ),
        ElevatedButton.icon(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              final inspetor = _inspetorController.text.trim();
              Navigator.of(context).pop();
              widget.onAbrirHtml(inspetor, _regimeSelecionado);
            }
          },
          icon: const Icon(Icons.edit_note, size: 18),
          label: const Text('Abrir Editor HTML (Editar & Imprimir)'),
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

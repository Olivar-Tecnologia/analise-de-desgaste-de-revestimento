import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../models/medicao.dart';
import '../models/registro_troca.dart';
import '../services/cpf_service.dart';
import '../services/historico_trocas_service.dart';
import '../theme/app_theme.dart';
import 'dialog_nova_medicao.dart'; // Para reutilizar corPonto

class DialogNovoCiclo extends StatefulWidget {
  final Equipamento equipamento;
  final List<CicloRevestimento> historicoCiclos;
  final List<RegistroTroca> historicoTrocas;
  final Function(CicloRevestimento) onSalvar;

  const DialogNovoCiclo({
    super.key,
    required this.equipamento,
    required this.historicoCiclos,
    this.historicoTrocas = const [],
    required this.onSalvar,
  });

  @override
  State<DialogNovoCiclo> createState() => _DialogNovoCicloState();
}

class _DialogNovoCicloState extends State<DialogNovoCiclo> {
  late ComponenteInfo _componenteSelecionado;
  DateTime _dataInstalacao = DateTime.now();
  late TextEditingController _cpfCtrl;
  late TextEditingController _horimetroCtrl;
  late TextEditingController _margemCtrl;
  late TextEditingController _numDocCtrl;
  late TextEditingController _horIniTractianCtrl;
  late TextEditingController _horIniProdCtrl;
  final TextEditingController _fabOutroCtrl = TextEditingController();
  final TextEditingController _perfilOutroCtrl = TextEditingController();
  final TextEditingController _obsCtrl = TextEditingController();

  String _fabricanteSel = fabricantesPadrao.first;
  late String _perfilSel;

  late Map<String, TextEditingController> _espessuraNovaCtrls;

  @override
  void initState() {
    super.initState();
    _componenteSelecionado = widget.equipamento.componentes.first;
    _horimetroCtrl = TextEditingController(
      text: widget.equipamento.horimetroAtual.toStringAsFixed(0),
    );
    _margemCtrl = TextEditingController(
      text: widget.equipamento.margemDescartePadrao.toStringAsFixed(0),
    );
    _cpfCtrl = TextEditingController();
    _numDocCtrl = TextEditingController();
    _perfilSel = widget.equipamento.id == 'BR-01' ? 'D-WT' : 'Grosso';

    final sug = HistoricoTrocasService.sugerirHorimetrosIniciais(
      widget.historicoTrocas,
      widget.equipamento.id,
      _componenteSelecionado.nome,
    );
    _horIniTractianCtrl = TextEditingController(
      text: sug.tractian != null ? sug.tractian!.toStringAsFixed(0) : '',
    );
    _horIniProdCtrl = TextEditingController(
      text: sug.prod != null
          ? (sug.prod! == sug.prod!.roundToDouble()
              ? sug.prod!.toStringAsFixed(0)
              : sug.prod!.toStringAsFixed(2))
          : '',
    );

    // Inicializa espessuras novas com o padrão cadastrado para este modelo de britador
    _espessuraNovaCtrls = {
      for (final p in pontosPadrao)
        p: TextEditingController(
          text: (widget.equipamento.medidasNovasPadrao[p] ?? 30.0).toStringAsFixed(0),
        ),
    };

    _atualizarCpfSugerido();
  }

  void _atualizarHorimetrosSugeridos() {
    final sug = HistoricoTrocasService.sugerirHorimetrosIniciais(
      widget.historicoTrocas,
      widget.equipamento.id,
      _componenteSelecionado.nome,
    );
    _horIniTractianCtrl.text =
        sug.tractian != null ? sug.tractian!.toStringAsFixed(0) : '';
    _horIniProdCtrl.text = sug.prod != null
        ? (sug.prod! == sug.prod!.roundToDouble()
            ? sug.prod!.toStringAsFixed(0)
            : sug.prod!.toStringAsFixed(2))
        : '';
  }

  void _atualizarCpfSugerido() {
    final anoAtual = _dataInstalacao.year;
    final seq = CpfService.proximoSequencial(
      codigoEquipamento: widget.equipamento.codigo,
      codigoComponente: _componenteSelecionado.codigo,
      ano: anoAtual,
      historico: widget.historicoCiclos,
    );

    final cpfGerado = CpfService.gerarCPF(
      codigoEquipamento: widget.equipamento.codigo,
      codigoComponente: _componenteSelecionado.codigo,
      sequencial: seq,
      ano: anoAtual,
    );

    _cpfCtrl.text = cpfGerado;
  }

  @override
  void dispose() {
    _cpfCtrl.dispose();
    _horimetroCtrl.dispose();
    _margemCtrl.dispose();
    _numDocCtrl.dispose();
    _horIniTractianCtrl.dispose();
    _horIniProdCtrl.dispose();
    _fabOutroCtrl.dispose();
    _perfilOutroCtrl.dispose();
    _obsCtrl.dispose();
    for (final c in _espessuraNovaCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _parse(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '.')) ?? 0.0;

  double? _parseOpt(TextEditingController c) {
    final t = c.text.trim().replaceAll(',', '.');
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  void _salvar() {
    final cpf = _cpfCtrl.text.trim();
    if (!CpfService.validarCPF(cpf)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('O CPF deve conter exatamente 8 dígitos numéricos (EECCSSAA).'),
        ),
      );
      return;
    }

    final bool isMandibula = widget.equipamento.tipo == TipoEquipamento.mandibula;
    final horimetro = _parse(_horimetroCtrl);
    final margem = _parse(_margemCtrl);

    final Map<String, double> espessurasNovas = {};
    if (!isMandibula) {
      for (final p in pontosPadrao) {
        final val = _parse(_espessuraNovaCtrls[p]!);
        if (val <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Informe a espessura nova do ponto $p.')),
          );
          return;
        }
        espessurasNovas[p] = val;
      }
    }

    // Cria a Medição 0 (M0 - Inicial)
    final medicaoInicial = Medicao(
      id: 'm0_${DateTime.now().millisecondsSinceEpoch}',
      data: _dataInstalacao,
      horimetro: isMandibula ? (_parseOpt(_horIniTractianCtrl) ?? horimetro) : horimetro,
      tipo: TipoMedicao.inicial,
      espessuras: espessurasNovas,
      observacoes: isMandibula
          ? 'Instalação inicial da mandíbula (controle por inversões)'
          : 'Medição inicial pré-montagem (novo)',
    );

    final fabFinal = _fabricanteSel == 'OUTRO'
        ? HistoricoTrocasService.normalizarFabricante(_fabOutroCtrl.text)
        : _fabricanteSel;
    final perfilFinal = _perfilSel == 'OUTRO'
        ? _perfilOutroCtrl.text.trim()
        : _perfilSel;

    final novoCiclo = CicloRevestimento(
      cpf: cpf,
      equipamentoId: widget.equipamento.id,
      componenteCodigo: _componenteSelecionado.codigo,
      componenteNome: _componenteSelecionado.nome,
      dataInstalacao: _dataInstalacao,
      margemDescarte: margem > 0 ? margem : 25.0,
      status: StatusCiclo.ativo,
      medicoes: [medicaoInicial],
      observacoes: _obsCtrl.text.trim(),
      perfil: perfilFinal.isNotEmpty ? perfilFinal : null,
      fabricante: fabFinal != 'NÃO INFORMADO' ? fabFinal : null,
      numeroDoc: _numDocCtrl.text.trim().isNotEmpty ? _numDocCtrl.text.trim() : null,
      horimetroInicialTractian: _parseOpt(_horIniTractianCtrl),
      horimetroInicialProd: _parseOpt(_horIniProdCtrl),
    );

    widget.onSalvar(novoCiclo);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final dateFormat = DateFormat('dd/MM/yyyy');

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
              color: colors.isDark ? const Color(0xFF10B981).withValues(alpha: 0.2) : const Color(0xFFD1FAE5),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(Icons.build_circle, color: colors.isDark ? const Color(0xFF34D399) : const Color(0xFF047857), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Instalar Novo Revestimento',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: colors.textPrimary),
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
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Componente
              DropdownButtonFormField<ComponenteInfo>(
                initialValue: _componenteSelecionado,
                decoration: const InputDecoration(
                  labelText: 'Tipo de Componente',
                  prefixIcon: Icon(Icons.category, size: 18),
                ),
                dropdownColor: colors.cardSecondaryBg,
                items: widget.equipamento.componentes.map((c) {
                  return DropdownMenuItem(
                    value: c,
                    child: Text('${c.nome} (Código ${c.codigo})', style: TextStyle(color: colors.textPrimary)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _componenteSelecionado = val;
                      _atualizarCpfSugerido();
                      _atualizarHorimetrosSugeridos();
                    });
                  }
                },
              ),
              const SizedBox(height: 12),

              // Fabricante, Perfil e Nº Doc (SAP)
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      initialValue: _fabricanteSel,
                      decoration: const InputDecoration(
                        labelText: 'Fabricante',
                        prefixIcon: Icon(Icons.factory_outlined, size: 16),
                      ),
                      dropdownColor: colors.cardSecondaryBg,
                      items: [
                        ...fabricantesPadrao.map((f) => DropdownMenuItem(
                              value: f,
                              child: Text(f, style: TextStyle(color: colors.textPrimary)),
                            )),
                        DropdownMenuItem(
                          value: 'OUTRO',
                          child: Text('Outro...', style: TextStyle(color: colors.textSecondary)),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _fabricanteSel = val);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      initialValue: _perfilSel,
                      decoration: const InputDecoration(
                        labelText: 'Perfil',
                        prefixIcon: Icon(Icons.layers_outlined, size: 16),
                      ),
                      dropdownColor: colors.cardSecondaryBg,
                      items: [
                        ...perfisPadrao.map((p) => DropdownMenuItem(
                              value: p,
                              child: Text(p, style: TextStyle(color: colors.textPrimary)),
                            )),
                        DropdownMenuItem(
                          value: 'OUTRO',
                          child: Text('Outro...', style: TextStyle(color: colors.textSecondary)),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _perfilSel = val);
                      },
                    ),
                  ),
                ],
              ),
              if (_fabricanteSel == 'OUTRO' || _perfilSel == 'OUTRO') ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (_fabricanteSel == 'OUTRO')
                      Expanded(
                        child: TextField(
                          controller: _fabOutroCtrl,
                          decoration: const InputDecoration(labelText: 'Nome do Fabricante'),
                        ),
                      ),
                    if (_fabricanteSel == 'OUTRO' && _perfilSel == 'OUTRO')
                      const SizedBox(width: 10),
                    if (_perfilSel == 'OUTRO')
                      Expanded(
                        child: TextField(
                          controller: _perfilOutroCtrl,
                          decoration: const InputDecoration(labelText: 'Especificar Perfil'),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),

              TextField(
                controller: _numDocCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nº Doc (Requisição SAP)',
                  hintText: 'Ex: 228473',
                  prefixIcon: Icon(Icons.receipt_long_outlined, size: 16),
                ),
              ),
              const SizedBox(height: 12),

              // CPF e Margem
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _cpfCtrl,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                        color: colors.isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
                      ),
                      maxLength: 8,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'CPF (EECCSSAA)',
                        helperText: 'Código de rastreio único',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _margemCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(
                        labelText: 'Margem (%)',
                        suffixText: '%',
                        helperText: 'Descarte',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Data e Horímetro
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _dataInstalacao,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: colors.isDark
                                    ? const ColorScheme.dark(primary: Color(0xFF2563EB), surface: Color(0xFF1A1D23))
                                    : ColorScheme.light(primary: const Color(0xFF2563EB), surface: Colors.white),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (picked != null) {
                          setState(() {
                            _dataInstalacao = picked;
                            _atualizarCpfSugerido();
                          });
                        }
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Data Montagem',
                          prefixIcon: Icon(Icons.calendar_today, size: 16),
                        ),
                        child: Text(
                          dateFormat.format(_dataInstalacao),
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
                        labelText: 'Horímetro M0 (h)',
                        prefixIcon: Icon(Icons.timer, size: 16),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Horímetros Iniciais Tractian e Prod (para Histórico de Trocas)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _horIniTractianCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(
                        labelText: 'Hor. Inicial Tractian (h)',
                        hintText: 'Sugestão automática',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _horIniProdCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                      decoration: const InputDecoration(
                        labelText: 'Hor. Inicial Prod (h)',
                        hintText: 'Sugestão automática',
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.equipamento.tipo != TipoEquipamento.mandibula) ...[
                const SizedBox(height: 16),

                Text(
                  'Medição M0 — Espessuras Novas / Pré-montagem (mm)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: colors.textSecondary),
                ),
                const SizedBox(height: 8),

                // Pontos A, B, C, D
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
                              controller: _espessuraNovaCtrls[p],
                              textAlign: TextAlign.center,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ] else ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.accentInfoBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 17, color: colors.primaryLight),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Britador de Mandíbula (BR-01): o acompanhamento é feito em campo pelo fechamento (3.1/2") e registro de inversões, sem medição ultrassônica ABCD.',
                          style: TextStyle(fontSize: 11, color: colors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),

              TextField(
                controller: _obsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Observações / Fornecedor / Liga (opcional)',
                  hintText: 'Ex: Liga Manganês 18% - Fornecedor X',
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
          label: const Text('Registrar Montagem'),
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.success,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../models/registro_troca.dart';
import '../services/historico_trocas_service.dart';
import '../theme/app_theme.dart';

/// Modal para registrar a troca/descarte de um revestimento ativo
/// ou lançar manualmente uma troca concluída no histórico.
class DialogDescartarCiclo extends StatefulWidget {
  final CicloRevestimento? ciclo;
  final RegistroTroca? registroEdicao;
  final List<Equipamento> equipamentos;
  final List<RegistroTroca> historicoTrocas;
  final Function(RegistroTroca registro) onConfirmar;

  const DialogDescartarCiclo({
    super.key,
    this.ciclo,
    this.registroEdicao,
    required this.equipamentos,
    this.historicoTrocas = const [],
    required this.onConfirmar,
  });

  @override
  State<DialogDescartarCiclo> createState() => _DialogDescartarCicloState();
}

class _DialogDescartarCicloState extends State<DialogDescartarCiclo> {
  late String _equipamentoId;
  late String _componenteNome;
  late DateTime _dataEntrada;
  DateTime _dataSaida = DateTime.now();

  late TextEditingController _numDocCtrl;
  late TextEditingController _fabOutroCtrl;
  late TextEditingController _perfilOutroCtrl;
  late TextEditingController _horIniTractianCtrl;
  late TextEditingController _horFimTractianCtrl;
  late TextEditingController _horIniProdCtrl;
  late TextEditingController _horFimProdCtrl;
  late TextEditingController _horasProdCtrl;
  late TextEditingController _tonCtrl;
  late TextEditingController _obsCtrl;

  String _fabricanteSel = fabricantesPadrao.first;
  String _perfilSel = perfisPadrao.first;
  String _motivoSel = motivosTrocaPadrao.first;
  bool _syncingProd = false;

  bool get _isEdit => widget.registroEdicao != null;
  bool get _isEditEmUso => _isEdit && widget.registroEdicao!.isEmUso;
  bool get _isManual => widget.ciclo == null && !_isEdit;

  @override
  void initState() {
    super.initState();
    final c = widget.ciclo;
    final reg = widget.registroEdicao;

    if (reg != null) {
      _equipamentoId = reg.equipamentoId;
      _componenteNome = reg.componenteNome;
      _dataEntrada = reg.dataEntrada;
      _dataSaida = reg.dataSaida ?? DateTime.now();
    } else if (c != null) {
      _equipamentoId = c.equipamentoId;
      _componenteNome = c.componenteNome;
      _dataEntrada = c.dataInstalacao;
    } else {
      final firstEquip = widget.equipamentos.isNotEmpty
          ? widget.equipamentos.first
          : Equipamento.defaultEquipamentos().first;
      _equipamentoId = firstEquip.id;
      _componenteNome = firstEquip.componentes.first.nome;
      _dataEntrada = DateTime.now().subtract(const Duration(days: 30));
    }

    _numDocCtrl = TextEditingController(text: reg?.numeroDoc ?? c?.numeroDoc ?? '');
    _fabOutroCtrl = TextEditingController();
    _perfilOutroCtrl = TextEditingController();
    _obsCtrl = TextEditingController(text: reg?.observacoes ?? c?.observacoes ?? '');

    final fabRaw = (reg?.fabricante ?? c?.fabricante ?? '').trim().toUpperCase();
    if (fabRaw.isNotEmpty) {
      final fabNorm = HistoricoTrocasService.normalizarFabricante(fabRaw);
      if (fabricantesPadrao.contains(fabNorm)) {
        _fabricanteSel = fabNorm;
      } else {
        _fabricanteSel = 'OUTRO';
        _fabOutroCtrl.text = fabRaw;
      }
    }

    final perfilRaw = (reg?.perfil ?? c?.perfil ?? '').trim();
    if (perfilRaw.isNotEmpty) {
      if (perfisPadrao.contains(perfilRaw)) {
        _perfilSel = perfilRaw;
      } else {
        _perfilSel = 'OUTRO';
        _perfilOutroCtrl.text = perfilRaw;
      }
    } else {
      _perfilSel = _equipamentoId == 'BR-01' ? 'D-WT' : 'Grosso';
    }

    if (reg != null && motivosTrocaPadrao.contains(reg.motivoTroca)) {
      _motivoSel = reg.motivoTroca;
    }

    final sugeridos = HistoricoTrocasService.sugerirHorimetrosIniciais(
      widget.historicoTrocas,
      _equipamentoId,
      _componenteNome,
    );

    final iniTractian = reg != null
        ? reg.horimetroInicialTractian
        : (c?.horimetroInicialTractian ?? sugeridos.tractian);
    final iniProd = reg != null
        ? reg.horimetroInicialProd
        : (c?.horimetroInicialProd ?? sugeridos.prod);

    _horIniTractianCtrl = TextEditingController(
      text: iniTractian != null ? iniTractian.toStringAsFixed(0) : '',
    );
    _horFimTractianCtrl = TextEditingController(
      text: reg?.horimetroFinalTractian != null
          ? reg!.horimetroFinalTractian!.toStringAsFixed(0)
          : '',
    );

    _horIniProdCtrl = TextEditingController(
      text: iniProd != null ? _fmtNum(iniProd) : '',
    );
    _horFimProdCtrl = TextEditingController(
      text: reg?.horimetroFinalProd != null ? _fmtNum(reg!.horimetroFinalProd!) : '',
    );
    _horasProdCtrl = TextEditingController(
      text: reg?.horasTrabalhadasProd != null ? _fmtNum(reg!.horasTrabalhadasProd!) : '',
    );
    _tonCtrl = TextEditingController(
      text: reg?.tonRomProcessada != null ? reg!.tonRomProcessada!.toStringAsFixed(0) : '',
    );
  }

  String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  double? _parseOpt(TextEditingController c) {
    final txt = c.text.trim().replaceAll(',', '.');
    if (txt.isEmpty) return null;
    return double.tryParse(txt);
  }

  void _atualizarSugestaoHorimetros() {
    final sug = HistoricoTrocasService.sugerirHorimetrosIniciais(
      widget.historicoTrocas,
      _equipamentoId,
      _componenteNome,
    );
    setState(() {
      _horIniTractianCtrl.text =
          sug.tractian != null ? sug.tractian!.toStringAsFixed(0) : '';
      _horIniProdCtrl.text = sug.prod != null ? _fmtNum(sug.prod!) : '';
      if (_equipamentoId == 'BR-01') {
        _perfilSel = 'D-WT';
      } else if (_perfilSel == 'D-WT') {
        _perfilSel = 'Grosso';
      }
    });
  }

  void _onHorFimProdChanged(String _) {
    if (_syncingProd) return;
    _syncingProd = true;
    final ini = _parseOpt(_horIniProdCtrl);
    final fim = _parseOpt(_horFimProdCtrl);
    if (ini != null && fim != null && fim >= ini) {
      _horasProdCtrl.text = (fim - ini).toStringAsFixed(2);
    }
    _syncingProd = false;
    setState(() {});
  }

  void _onHorasProdChanged(String _) {
    if (_syncingProd) return;
    _syncingProd = true;
    final ini = _parseOpt(_horIniProdCtrl);
    final hrs = _parseOpt(_horasProdCtrl);
    if (ini != null && hrs != null && hrs >= 0) {
      _horFimProdCtrl.text = (ini + hrs).toStringAsFixed(2);
    }
    _syncingProd = false;
    setState(() {});
  }

  double? get _horasTractianCalc {
    final ini = _parseOpt(_horIniTractianCtrl);
    final fim = _parseOpt(_horFimTractianCtrl);
    if (ini != null && fim != null) return fim - ini;
    return null;
  }

  double? get _horasProdCalc {
    final hrsDirect = _parseOpt(_horasProdCtrl);
    if (hrsDirect != null) return hrsDirect;
    final ini = _parseOpt(_horIniProdCtrl);
    final fim = _parseOpt(_horFimProdCtrl);
    if (ini != null && fim != null) return fim - ini;
    return null;
  }

  double? get _tonPorHoraPreview {
    final ton = _parseOpt(_tonCtrl);
    final hrs = _horasProdCalc ?? _horasTractianCalc;
    if (ton != null && hrs != null && hrs > 0) {
      return ton / hrs;
    }
    return null;
  }

  @override
  void dispose() {
    _numDocCtrl.dispose();
    _fabOutroCtrl.dispose();
    _perfilOutroCtrl.dispose();
    _horIniTractianCtrl.dispose();
    _horFimTractianCtrl.dispose();
    _horIniProdCtrl.dispose();
    _horFimProdCtrl.dispose();
    _horasProdCtrl.dispose();
    _tonCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  void _salvar() {
    final iniTract = _parseOpt(_horIniTractianCtrl);
    final iniProd = _parseOpt(_horIniProdCtrl);

    final fabricanteFinal = _fabricanteSel == 'OUTRO'
        ? HistoricoTrocasService.normalizarFabricante(_fabOutroCtrl.text)
        : _fabricanteSel;
    final perfilFinal = _perfilSel == 'OUTRO'
        ? _perfilOutroCtrl.text.trim()
        : _perfilSel;

    if (_isEditEmUso) {
      final regOriginal = widget.registroEdicao!;
      final registroAtualizado = regOriginal.copyWith(
        equipamentoId: _equipamentoId,
        componenteNome: _componenteNome,
        numeroDoc: _numDocCtrl.text.trim(),
        dataEntrada: _dataEntrada,
        horimetroInicialProd: iniProd,
        horimetroInicialTractian: iniTract,
        diasEmOperacao: DateTime.now().difference(_dataEntrada).inDays.clamp(0, 99999),
        perfil: perfilFinal,
        fabricante: fabricanteFinal,
        observacoes: _obsCtrl.text.trim(),
      );
      widget.onConfirmar(registroAtualizado);
      Navigator.of(context).pop();
      return;
    }

    final fimTract = _parseOpt(_horFimTractianCtrl);

    if (iniTract == null || fimTract == null) {
      _mostrarErro('Informe o Horímetro Inicial e Final Tractian LOA.');
      return;
    }
    if (fimTract <= iniTract) {
      _mostrarErro('O Horímetro Final Tractian deve ser maior que o Inicial.');
      return;
    }

    final hrsTract = fimTract - iniTract;

    final hrsProdDirect = _parseOpt(_horasProdCtrl);
    var fimProd = _parseOpt(_horFimProdCtrl);
    double? hrsProd = hrsProdDirect;

    if (iniProd != null && fimProd != null) {
      if (fimProd < iniProd) {
        _mostrarErro('O Horímetro Final Prod não pode ser menor que o Inicial Prod.');
        return;
      }
      hrsProd ??= fimProd - iniProd;
    } else if (iniProd != null && hrsProdDirect != null) {
      fimProd = iniProd + hrsProdDirect;
      hrsProd = hrsProdDirect;
    }

    final ton = _parseOpt(_tonCtrl);
    final horasDiv = (hrsProd != null && hrsProd > 0) ? hrsProd : hrsTract;
    final tonH = (ton != null && horasDiv > 0) ? ton / horasDiv : null;

    final dias = _dataSaida.difference(_dataEntrada).inDays.clamp(0, 99999);

    final idRegistro = _isEdit
        ? widget.registroEdicao!.id
        : (widget.ciclo != null
            ? 'troca_${widget.ciclo!.cpf}'
            : 'troca_${_equipamentoId.replaceAll('-', '')}_${DateTime.now().millisecondsSinceEpoch}');

    final registro = RegistroTroca(
      id: idRegistro,
      equipamentoId: _equipamentoId,
      componenteNome: _componenteNome,
      numeroDoc: _numDocCtrl.text.trim(),
      dataEntrada: _dataEntrada,
      dataSaida: _dataSaida,
      horimetroInicialProd: iniProd,
      horimetroFinalProd: fimProd,
      horasTrabalhadasProd: hrsProd,
      horimetroInicialTractian: iniTract,
      horimetroFinalTractian: fimTract,
      horasTrabalhadasTractian: hrsTract,
      diasEmOperacao: dias,
      tonRomProcessada: ton,
      tonPorHora: tonH,
      perfil: perfilFinal,
      fabricante: fabricanteFinal,
      motivoTroca: _motivoSel,
      status: _isEdit ? widget.registroEdicao!.status : 'Substituído',
      observacoes: _obsCtrl.text.trim(),
      cpfCiclo: widget.registroEdicao?.cpfCiclo ?? widget.ciclo?.cpf,
    );

    widget.onConfirmar(registro);
    Navigator.of(context).pop();
  }

  void _mostrarErro(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: const Color(0xFFEF4444)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final df = DateFormat('dd/MM/yyyy');

    final equipAtual = widget.equipamentos.firstWhere(
      (e) => e.id == _equipamentoId,
      orElse: () => Equipamento.defaultEquipamentos().first,
    );

    final hrsTract = _horasTractianCalc;
    final hrsProd = _horasProdCalc;
    final tonH = _tonPorHoraPreview;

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
              color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.swap_horiz, color: Color(0xFFF59E0B), size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEditEmUso
                      ? 'Editar Revestimento Em Uso'
                      : (_isEdit
                          ? 'Editar Registro de Troca'
                          : (_isManual
                              ? 'Registrar Troca no Histórico'
                              : 'Registrar Troca / Descarte')),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  _isEdit
                      ? '$_equipamentoId · $_componenteNome (Correção de dados)'
                      : (_isManual
                          ? 'Alimentará os gráficos e tabela de trocas'
                          : '${widget.ciclo!.equipamentoId} · ${widget.ciclo!.componenteNome} (CPF ${widget.ciclo!.cpf})'),
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isManual || (_isEdit && !_isEditEmUso)) ...[
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _equipamentoId,
                        decoration: const InputDecoration(labelText: 'Britador'),
                        dropdownColor: colors.cardSecondaryBg,
                        items: widget.equipamentos
                            .map((e) => DropdownMenuItem(
                                  value: e.id,
                                  child: Text(e.id, style: TextStyle(color: colors.textPrimary)),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            final eq = widget.equipamentos.firstWhere((e) => e.id == v);
                            _equipamentoId = v;
                            _componenteNome = eq.componentes.first.nome;
                            _atualizarSugestaoHorimetros();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        initialValue: equipAtual.componentes.any((c) => c.nome == _componenteNome)
                            ? _componenteNome
                            : equipAtual.componentes.first.nome,
                        decoration: const InputDecoration(labelText: 'Peça / Lado'),
                        dropdownColor: colors.cardSecondaryBg,
                        items: equipAtual.componentes
                            .map((c) => DropdownMenuItem(
                                  value: c.nome,
                                  child: Text(c.nome, style: TextStyle(color: colors.textPrimary)),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            _componenteNome = v;
                            _atualizarSugestaoHorimetros();
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],

              // Datas Entrada / Saída
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: (_isManual || _isEdit)
                          ? () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _dataEntrada,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2035),
                              );
                              if (picked != null) setState(() => _dataEntrada = picked);
                            }
                          : null,
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Data Entrada',
                          prefixIcon: Icon(Icons.calendar_today, size: 15),
                        ),
                        child: Text(
                          df.format(_dataEntrada),
                          style: TextStyle(
                            fontSize: 13,
                            color: (_isManual || _isEdit)
                                ? colors.textPrimary
                                : colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!_isEditEmUso) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _dataSaida,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) setState(() => _dataSaida = picked);
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Data Troca / Saída',
                            prefixIcon: Icon(Icons.event, size: 15),
                          ),
                          child: Text(
                            df.format(_dataSaida),
                            style: TextStyle(fontSize: 13, color: colors.textPrimary),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),

              // Nº Doc, Fabricante e Perfil
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _numDocCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nº Doc (SAP)',
                        hintText: 'Ex: 223141',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 3,
                    child: DropdownButtonFormField<String>(
                      initialValue: _fabricanteSel,
                      decoration: const InputDecoration(labelText: 'Fabricante'),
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
                      onChanged: (v) {
                        if (v != null) setState(() => _fabricanteSel = v);
                      },
                    ),
                  ),
                ],
              ),
              if (_fabricanteSel == 'OUTRO') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _fabOutroCtrl,
                  decoration: const InputDecoration(labelText: 'Nome do Fabricante'),
                ),
              ],
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _perfilSel,
                      decoration: const InputDecoration(labelText: 'Perfil'),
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
                      onChanged: (v) {
                        if (v != null) setState(() => _perfilSel = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _motivoSel,
                      decoration: const InputDecoration(labelText: 'Motivo da Troca'),
                      dropdownColor: colors.cardSecondaryBg,
                      items: motivosTrocaPadrao
                          .map((m) => DropdownMenuItem(
                                value: m,
                                child: Text(m, style: TextStyle(color: colors.textPrimary)),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _motivoSel = v);
                      },
                    ),
                  ),
                ],
              ),
              if (_perfilSel == 'OUTRO') ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _perfilOutroCtrl,
                  decoration: const InputDecoration(labelText: 'Especificar Perfil'),
                ),
              ],
              const SizedBox(height: 14),

              // Bloco Tractian LOA (Padrão dos Gráficos)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.innerBoxBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Horímetro Tractian LOA (Base dos Gráficos)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: colors.primaryLight,
                          ),
                        ),
                        if (hrsTract != null)
                          Text(
                            '${hrsTract.toStringAsFixed(0)} h trab.',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: hrsTract > 0 ? colors.success : colors.danger,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _horIniTractianCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                            decoration: const InputDecoration(labelText: 'Inicial Tractian (h)'),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        if (!_isEditEmUso) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _horFimTractianCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                              decoration: const InputDecoration(
                                labelText: 'Final Tractian (h) *',
                                hintText: 'Leitura na troca',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Informe apenas o horímetro contínuo na troca (sem somar medições anteriores).',
                      style: TextStyle(fontSize: 10, color: colors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Bloco Horímetro Prod (Planilha Interna Mina)
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.innerBoxBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Horímetro Produção (Planilha Mina)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: colors.textSecondary,
                          ),
                        ),
                        if (hrsProd != null)
                          Text(
                            '${hrsProd.toStringAsFixed(1)} h prod',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _horIniProdCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                            decoration: const InputDecoration(labelText: 'Inicial Prod (h)'),
                            onChanged: _onHorFimProdChanged,
                          ),
                        ),
                        if (!_isEditEmUso) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _horFimProdCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                              decoration: const InputDecoration(labelText: 'Final Prod (h)'),
                              onChanged: _onHorFimProdChanged,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _horasProdCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                              decoration: const InputDecoration(labelText: 'Horas Trab. Prod'),
                              onChanged: _onHorasProdChanged,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (!_isEditEmUso) ...[
                // Ton ROM Processada
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _tonCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                        decoration: const InputDecoration(
                          labelText: 'Ton ROM Processada (t)',
                          hintText: 'Ex: 273556',
                          prefixIcon: Icon(Icons.scale_outlined, size: 16),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Ton / Hora'),
                        child: Text(
                          tonH != null ? '${tonH.toStringAsFixed(1)} t/h' : '—',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],

              TextField(
                controller: _obsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Observações da Troca (opcional)',
                  hintText: 'Ex: Revestimento reformado, troca programada...',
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
          label: Text(
            _isEdit
                ? 'Salvar Alterações'
                : (_isManual ? 'Salvar no Histórico' : 'Confirmar Troca / Descarte'),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFEAB308),
            foregroundColor: Colors.black,
            textStyle: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

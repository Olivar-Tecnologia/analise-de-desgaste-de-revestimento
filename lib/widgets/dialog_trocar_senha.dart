import 'package:material_ui/material_ui.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class DialogTrocarSenhaObrigatoria extends StatefulWidget {
  final String? senhaAtualInicial;

  const DialogTrocarSenhaObrigatoria({
    super.key,
    this.senhaAtualInicial,
  });

  @override
  State<DialogTrocarSenhaObrigatoria> createState() =>
      _DialogTrocarSenhaObrigatoriaState();
}

class _DialogTrocarSenhaObrigatoriaState
    extends State<DialogTrocarSenhaObrigatoria> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _senhaAtualCtrl;
  final _novaSenhaCtrl = TextEditingController();
  final _confirmarCtrl = TextEditingController();
  bool _carregando = false;
  bool _ocultarAtual = true;
  bool _ocultarNova = true;
  bool _ocultarConfirmar = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _senhaAtualCtrl =
        TextEditingController(text: widget.senhaAtualInicial ?? '');
  }

  @override
  void dispose() {
    _senhaAtualCtrl.dispose();
    _novaSenhaCtrl.dispose();
    _confirmarCtrl.dispose();
    super.dispose();
  }

  Future<void> _submeter() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _carregando = true;
      _erro = null;
    });

    final erro = await authService.concluirTrocaSenhaObrigatoria(
      senhaAtual: _senhaAtualCtrl.text,
      novaSenha: _novaSenhaCtrl.text,
    );

    if (!mounted) return;
    if (erro == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _carregando = false;
        _erro = erro;
      });
    }
  }

  Future<void> _cancelarESair() async {
    await authService.sair();
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final precisaInformarAtual =
        widget.senhaAtualInicial == null || widget.senhaAtualInicial!.isEmpty;

    return AlertDialog(
      backgroundColor: colors.cardSecondaryBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Icon(Icons.password_outlined, color: colors.warning, size: 22),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Primeiro Acesso — Alterar Senha',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: colors.warning.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  'Por segurança, você precisa definir uma senha pessoal antes de liberar o modo de edição.',
                  style: TextStyle(fontSize: 12, color: colors.textPrimary),
                ),
              ),
              const SizedBox(height: 14),
              if (precisaInformarAtual) ...[
                TextFormField(
                  controller: _senhaAtualCtrl,
                  obscureText: _ocultarAtual,
                  decoration: InputDecoration(
                    labelText: 'Senha Atual (padrão)',
                    prefixIcon: const Icon(Icons.lock_clock_outlined, size: 18),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _ocultarAtual
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 18,
                      ),
                      onPressed: () =>
                          setState(() => _ocultarAtual = !_ocultarAtual),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Informe a senha atual' : null,
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _novaSenhaCtrl,
                obscureText: _ocultarNova,
                autofocus: !precisaInformarAtual,
                decoration: InputDecoration(
                  labelText: 'Nova Senha (mín. 6 caracteres)',
                  prefixIcon: const Icon(Icons.key_outlined, size: 18),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _ocultarNova
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _ocultarNova = !_ocultarNova),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.length < 6) {
                    return 'A nova senha deve ter pelo menos 6 caracteres';
                  }
                  if (_senhaAtualCtrl.text.isNotEmpty &&
                      v == _senhaAtualCtrl.text) {
                    return 'A nova senha deve ser diferente da senha padrão';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmarCtrl,
                obscureText: _ocultarConfirmar,
                decoration: InputDecoration(
                  labelText: 'Confirmar Nova Senha',
                  prefixIcon: const Icon(Icons.check_circle_outline, size: 18),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _ocultarConfirmar
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _ocultarConfirmar = !_ocultarConfirmar),
                  ),
                ),
                validator: (v) {
                  if (v != _novaSenhaCtrl.text) {
                    return 'As senhas não conferem';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _submeter(),
              ),
              if (_erro != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: colors.danger.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    _erro!,
                    style: TextStyle(fontSize: 12, color: colors.danger),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _carregando ? null : _cancelarESair,
          child: const Text('Sair'),
        ),
        ElevatedButton.icon(
          onPressed: _carregando ? null : _submeter,
          icon: _carregando
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save_outlined, size: 16),
          label: Text(_carregando ? 'Salvando...' : 'Salvar Nova Senha'),
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

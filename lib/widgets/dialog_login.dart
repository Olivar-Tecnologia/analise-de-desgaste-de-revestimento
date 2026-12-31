import 'package:material_ui/material_ui.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'dialog_trocar_senha.dart';

class DialogLogin extends StatefulWidget {
  const DialogLogin({super.key});

  @override
  State<DialogLogin> createState() => _DialogLoginState();
}

class _DialogLoginState extends State<DialogLogin> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _senhaCtrl = TextEditingController();
  bool _carregando = false;
  bool _ocultarSenha = true;
  String? _erro;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _senhaCtrl.dispose();
    super.dispose();
  }

  Future<void> _submeter() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _carregando = true;
      _erro = null;
    });

    final erro = await authService.entrar(
      _emailCtrl.text.trim(),
      _senhaCtrl.text,
    );

    if (!mounted) return;
    if (erro == null) {
      if (authService.trocaSenhaObrigatoria) {
        final senhaAtual = _senhaCtrl.text;
        final nav = Navigator.of(context);
        nav.pop(false);
        final trocou = await showDialog<bool>(
          context: nav.context,
          barrierDismissible: false,
          builder: (_) => DialogTrocarSenhaObrigatoria(
            senhaAtualInicial: senhaAtual,
          ),
        );
        if (trocou == true && nav.context.mounted) {
          ScaffoldMessenger.of(nav.context).showSnackBar(
            const SnackBar(
              content: Text('Senha alterada com sucesso! Modo editor liberado.'),
              backgroundColor: Color(0xFF10B981),
            ),
          );
        }
      } else {
        Navigator.of(context).pop(true);
      }
    } else {
      setState(() {
        _carregando = false;
        _erro = erro;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AlertDialog(
      backgroundColor: colors.cardSecondaryBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Icon(Icons.lock_outline, color: colors.primaryLight, size: 22),
          const SizedBox(width: 10),
          const Text(
            'Acesso de Editor',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Entre com seu e-mail e senha autorizados para liberar inserções, edições e exclusões.',
                style: TextStyle(fontSize: 12, color: colors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'E-mail',
                  prefixIcon: Icon(Icons.email_outlined, size: 18),
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty || !v.contains('@')) {
                    return 'Informe um e-mail válido';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _submeter(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _senhaCtrl,
                obscureText: _ocultarSenha,
                decoration: InputDecoration(
                  labelText: 'Senha',
                  prefixIcon: const Icon(Icons.key_outlined, size: 18),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _ocultarSenha
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () =>
                        setState(() => _ocultarSenha = !_ocultarSenha),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) {
                    return 'Informe a senha';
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
              const SizedBox(height: 10),
              Text(
                'Cadastro restrito à administração.',
                style: TextStyle(
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _carregando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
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
              : const Icon(Icons.login, size: 16),
          label: Text(_carregando ? 'Entrando...' : 'Entrar'),
          style: ElevatedButton.styleFrom(
            backgroundColor: colors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

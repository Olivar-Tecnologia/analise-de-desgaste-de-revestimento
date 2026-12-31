import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Controla a autenticação e autorização de editores.
///
/// Por padrão, o app abre em **Modo Visualizador** (sem usuário logado).
/// Apenas usuários autenticados no Firebase Auth que possuam documento ativo
/// na coleção `usuarios/{uid}` com `role` `'editor'` ou `'admin'` podem editar.
class AuthService extends ChangeNotifier {
  User? _currentUser;
  bool _autorizado = false;
  bool _trocaSenhaObrigatoria = false;
  String? _usuarioNome;
  String? _usuarioRole;
  bool _inicializado = false;
  StreamSubscription<User?>? _authSub;

  User? get currentUser => _currentUser;
  bool get trocaSenhaObrigatoria => _trocaSenhaObrigatoria;
  bool get podeEditar =>
      _currentUser != null && _autorizado && !_trocaSenhaObrigatoria;
  String? get usuarioEmail => _currentUser?.email;
  String? get usuarioNome => _usuarioNome;
  String? get usuarioRole => _usuarioRole;
  bool get inicializado => _inicializado;

  Future<void> init() async {
    if (_inicializado) return;
    _inicializado = true;

    if (Firebase.apps.isEmpty) return;

    try {
      final auth = FirebaseAuth.instance;
      _currentUser = auth.currentUser;
      if (_currentUser != null) {
        await _validarAutorizacaoFirestore(_currentUser!);
      }

      _authSub = auth.authStateChanges().listen((user) async {
        _currentUser = user;
        if (user != null) {
          await _validarAutorizacaoFirestore(user);
        } else {
          _limparPermissoes();
        }
        notifyListeners();
      });
    } catch (e) {
      debugPrint('Erro ao inicializar AuthService: $e');
    }
  }

  Future<bool> _validarAutorizacaoFirestore(User user) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(user.uid)
          .get();

      if (!doc.exists) {
        _limparPermissoes();
        await FirebaseAuth.instance.signOut();
        _currentUser = null;
        return false;
      }

      final data = doc.data()!;
      final ativo = data['ativo'] == true;
      final role = (data['role'] as String?)?.toLowerCase().trim() ?? '';
      final trocaObrigatoria = data['trocaSenhaObrigatoria'] == true;
      final permitido = ativo && (role == 'editor' || role == 'admin');

      if (!permitido) {
        _limparPermissoes();
        await FirebaseAuth.instance.signOut();
        _currentUser = null;
        return false;
      }

      _autorizado = true;
      _trocaSenhaObrigatoria = trocaObrigatoria;
      _usuarioRole = role;
      _usuarioNome = (data['nome'] as String?)?.trim().isNotEmpty == true
          ? (data['nome'] as String).trim()
          : user.email;
      return true;
    } catch (e) {
      debugPrint('Erro ao validar permissão: $e');
      _limparPermissoes();
      return false;
    }
  }

  void _limparPermissoes() {
    _autorizado = false;
    _trocaSenhaObrigatoria = false;
    _usuarioNome = null;
    _usuarioRole = null;
  }

  /// Realiza login com e-mail e senha e valida o perfil no Firestore (`usuarios/{uid}`).
  /// Retorna `null` em caso de sucesso, ou uma mensagem de erro amigável.
  Future<String?> entrar(String email, String senha) async {
    if (Firebase.apps.isEmpty) {
      return 'Firebase não inicializado.';
    }

    try {
      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: senha,
      );
      final user = cred.user;
      if (user == null) {
        return 'Não foi possível autenticar o usuário.';
      }

      final autorizado = await _validarAutorizacaoFirestore(user);
      if (!autorizado) {
        notifyListeners();
        return 'Usuário autenticado, mas sem cadastro ativo de editor.';
      }

      _currentUser = user;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          return 'E-mail ou senha incorretos.';
        case 'invalid-email':
          return 'Formato de e-mail inválido.';
        case 'user-disabled':
          return 'Esta conta foi desativada.';
        case 'too-many-requests':
          return 'Muitas tentativas. Aguarde alguns minutos e tente novamente.';
        default:
          return 'Erro ao entrar (${e.code}).';
      }
    } catch (e) {
      return 'Erro inesperado ao entrar: $e';
    }
  }

  /// Atualiza a senha no primeiro acesso e libera a flag `trocaSenhaObrigatoria` no Firestore.
  Future<String?> concluirTrocaSenhaObrigatoria({
    required String senhaAtual,
    required String novaSenha,
  }) async {
    final user = _currentUser ?? FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      return 'Sessão expirada. Faça login novamente.';
    }

    try {
      try {
        await user.updatePassword(novaSenha);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'requires-recent-login') {
          final cred = EmailAuthProvider.credential(
            email: user.email!,
            password: senhaAtual,
          );
          await user.reauthenticateWithCredential(cred);
          await user.updatePassword(novaSenha);
        } else {
          rethrow;
        }
      }

      await FirebaseFirestore.instance
          .collection('usuarios')
          .doc(user.uid)
          .update({'trocaSenhaObrigatoria': false});

      _trocaSenhaObrigatoria = false;
      _autorizado = true;
      _currentUser = user;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'weak-password':
          return 'Senha muito fraca. Use pelo menos 6 caracteres.';
        case 'wrong-password':
        case 'invalid-credential':
          return 'Senha atual incorreta.';
        default:
          return 'Erro ao atualizar senha (${e.code}).';
      }
    } catch (e) {
      return 'Erro ao concluir troca de senha: $e';
    }
  }

  /// Encerra a sessão e retorna o aplicativo ao Modo Visualizador.
  Future<void> sair() async {
    _limparPermissoes();
    _currentUser = null;
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (e) {
        debugPrint('Erro ao sair: $e');
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

final authService = AuthService();

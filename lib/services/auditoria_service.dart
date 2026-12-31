import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'auth_service.dart';

/// Registra trilha de auditoria imutável na coleção `auditoria` do Firestore.
class AuditoriaService {
  static CollectionReference<Map<String, dynamic>> get _colAuditoria =>
      FirebaseFirestore.instance.collection('auditoria');

  static Future<void> registrar({
    required String acao,
    required String colecao,
    required String documentoId,
    required String resumo,
    Map<String, dynamic>? antes,
    Map<String, dynamic>? depois,
  }) async {
    if (Firebase.apps.isEmpty || !authService.podeEditar) return;
    final user = authService.currentUser;
    if (user == null) return;

    try {
      await _colAuditoria.add({
        'timestamp': FieldValue.serverTimestamp(),
        'dataIso': DateTime.now().toUtc().toIso8601String(),
        'usuarioUid': user.uid,
        'usuarioEmail': user.email ?? '',
        'usuarioNome': authService.usuarioNome ?? user.email ?? '',
        'acao': acao,
        'colecao': colecao,
        'documentoId': documentoId,
        'resumo': resumo,
        if (antes != null) 'antes': antes,
        if (depois != null) 'depois': depois,
      });
    } catch (e) {
      debugPrint('Erro ao gravar log de auditoria: $e');
    }
  }
}

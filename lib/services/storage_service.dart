import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../models/evento_mandibula.dart';
import '../models/medicao.dart';
import '../models/registro_troca.dart';

class StorageService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static CollectionReference<Map<String, dynamic>> get _colEquipamentos =>
      _db.collection('equipamentos');
  static CollectionReference<Map<String, dynamic>> get _colCiclos =>
      _db.collection('ciclos');
  static CollectionReference<Map<String, dynamic>> get _colHistoricoTrocas =>
      _db.collection('historico_trocas');

  // ─────────────────────────────────────────────
  // EQUIPAMENTOS
  // ─────────────────────────────────────────────

  /// Carrega os equipamentos do Firestore.
  /// Se a coleção estiver vazia ou ocorrer erro, retorna a lista padrão.
  static Future<List<Equipamento>> carregarEquipamentos() async {
    try {
      final snapshot = await _colEquipamentos.get();

      if (snapshot.docs.isEmpty) {
        final defaults = Equipamento.defaultEquipamentos();
        await salvarEquipamentos(defaults);
        return defaults;
      }

      final carregados = snapshot.docs
          .map((doc) => Equipamento.fromJson(doc.data()))
          .toList();

      // Garante que todos os britadores padrão existam (para novos deployments)
      final defaults = Equipamento.defaultEquipamentos();
      bool atualizado = false;
      for (final def in defaults) {
        if (!carregados.any((e) => e.id == def.id)) {
          carregados.add(def);
          atualizado = true;
        }
      }
      if (atualizado) {
        await salvarEquipamentos(carregados);
      }

      return carregados;
    } catch (e) {
      return Equipamento.defaultEquipamentos();
    }
  }

  /// Salva a lista completa de equipamentos no Firestore (upsert por ID).
  static Future<void> salvarEquipamentos(List<Equipamento> equipamentos) async {
    try {
      final batch = _db.batch();
      for (final eq in equipamentos) {
        batch.set(_colEquipamentos.doc(eq.id), eq.toJson());
      }
      await batch.commit();
    } catch (_) {}
  }

  // ─────────────────────────────────────────────
  // CICLOS DE REVESTIMENTO
  // ─────────────────────────────────────────────

  /// Carrega todos os ciclos do Firestore.
  static Future<List<CicloRevestimento>> carregarCiclos() async {
    try {
      final snapshot = await _colCiclos.get();
      if (snapshot.docs.isEmpty) return [];
      return snapshot.docs
          .map((doc) => CicloRevestimento.fromJson(doc.data()))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Salva a lista completa de ciclos no Firestore.
  /// Remove documentos que não estão mais na lista.
  static Future<void> salvarCiclos(List<CicloRevestimento> ciclos) async {
    final snapshot = await _colCiclos.get();
    final cpfsExistentes = snapshot.docs.map((d) => d.id).toSet();
    final cpfsNovos = ciclos.map((c) => c.cpf).toSet();

    final batch = _db.batch();

    for (final ciclo in ciclos) {
      batch.set(_colCiclos.doc(ciclo.cpf), ciclo.toJson());
    }

    // Remove ciclos que não estão mais na lista
    for (final cpf in cpfsExistentes.difference(cpfsNovos)) {
      batch.delete(_colCiclos.doc(cpf));
    }

    await batch.commit();
  }

  /// Salva ou atualiza um ciclo individual (upsert pelo CPF).
  static Future<void> salvarCiclo(CicloRevestimento ciclo) async {
    await _colCiclos.doc(ciclo.cpf).set(ciclo.toJson());
  }

  /// Adiciona uma nova medição a um ciclo existente.
  static Future<void> adicionarMedicao(String cpf, Medicao medicao) async {
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final novasMedicoes = List<Medicao>.from(ciclo.medicoes)..add(medicao);
    novasMedicoes.sort((a, b) => a.horimetro.compareTo(b.horimetro));
    final atualizado = ciclo.copyWith(medicoes: novasMedicoes);
    await _colCiclos.doc(cpf).set(atualizado.toJson());
  }

  /// Remove uma medição pelo ID.
  static Future<void> removerMedicao(String cpf, String medicaoId) async {
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final novasMedicoes =
        ciclo.medicoes.where((m) => m.id != medicaoId).toList();
    final atualizado = ciclo.copyWith(medicoes: novasMedicoes);
    await _colCiclos.doc(cpf).set(atualizado.toJson());
  }

  /// Marca um ciclo como descartado.
  static Future<void> descartarCiclo(String cpf, DateTime dataDescarte) async {
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final atualizado = ciclo.copyWith(
      status: StatusCiclo.descartado,
      dataDescarte: dataDescarte,
    );
    await _colCiclos.doc(cpf).set(atualizado.toJson());
  }

  /// Exclui permanentemente um ciclo do Firestore.
  static Future<void> excluirCiclo(String cpf) async {
    await _colCiclos.doc(cpf).delete();
  }

  /// Adiciona um evento de fechamento ou inversão em um ciclo de mandíbula (BR-01).
  static Future<void> adicionarEventoMandibula(
    String cpf,
    EventoMandibula evento,
  ) async {
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final novosEventos = List<EventoMandibula>.from(ciclo.eventosMandibula)
      ..add(evento);
    novosEventos.sort((a, b) => a.data.compareTo(b.data));
    final atualizado = ciclo.copyWith(eventosMandibula: novosEventos);
    await _colCiclos.doc(cpf).set(atualizado.toJson());
  }

  /// Remove um evento de mandíbula pelo ID.
  static Future<void> removerEventoMandibula(
    String cpf,
    String eventoId,
  ) async {
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final novosEventos =
        ciclo.eventosMandibula.where((e) => e.id != eventoId).toList();
    final atualizado = ciclo.copyWith(eventosMandibula: novosEventos);
    await _colCiclos.doc(cpf).set(atualizado.toJson());
  }

  /// Deleta todos os ciclos (reset completo).
  static Future<void> resetarDados() async {
    final snapshot = await _colCiclos.get();
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await batch.commit();
  }

  // ─────────────────────────────────────────────
  // HISTÓRICO DE TROCAS (COLEÇÃO historico_trocas)
  // ─────────────────────────────────────────────

  /// Carrega todos os registros de troca do Firestore.
  static Future<List<RegistroTroca>> carregarHistoricoTrocas() async {
    try {
      final snapshot = await _colHistoricoTrocas.get();
      if (snapshot.docs.isEmpty) return [];
      final list = snapshot.docs
          .map((doc) => RegistroTroca.fromJson(doc.data()))
          .toList();
      list.sort((a, b) => b.dataReferencia.compareTo(a.dataReferencia));
      return list;
    } catch (e) {
      return [];
    }
  }

  /// Salva ou atualiza um registro no histórico de trocas.
  static Future<void> salvarRegistroTroca(RegistroTroca registro) async {
    await _colHistoricoTrocas.doc(registro.id).set(registro.toJson());
  }

  /// Exclui um registro do histórico de trocas.
  static Future<void> excluirRegistroTroca(String id) async {
    await _colHistoricoTrocas.doc(id).delete();
  }
}


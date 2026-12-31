import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/ciclo_revestimento.dart';
import '../models/equipamento.dart';
import '../models/evento_mandibula.dart';
import '../models/medicao.dart';
import '../models/registro_troca.dart';
import 'auditoria_service.dart';
import 'auth_service.dart';

class StorageService {
  static void _exigirPermissaoEdicao() {
    if (!authService.podeEditar) {
      throw StateError('Modo visualizador: faça login para editar.');
    }
  }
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
        if (authService.podeEditar) {
          await salvarEquipamentos(defaults);
        }
        return defaults;
      }

      final carregados = snapshot.docs
          .map((doc) => Equipamento.fromJson(doc.data()))
          .toList();

      // Garante que todos os britadores padrão existam e mantém o nome sincronizado
      final defaults = Equipamento.defaultEquipamentos();
      bool atualizado = false;
      for (final def in defaults) {
        final idx = carregados.indexWhere((e) => e.id == def.id);
        if (idx == -1) {
          carregados.add(def);
          atualizado = true;
        } else if (carregados[idx].nome != def.nome) {
          carregados[idx] = carregados[idx].copyWith(nome: def.nome);
          atualizado = true;
        }
      }
      if (atualizado && authService.podeEditar) {
        await salvarEquipamentos(carregados);
      }

      return carregados;
    } catch (e) {
      return Equipamento.defaultEquipamentos();
    }
  }

  /// Salva a lista completa de equipamentos no Firestore (upsert por ID).
  static Future<void> salvarEquipamentos(
    List<Equipamento> equipamentos, {
    String? resumoAuditoria,
  }) async {
    _exigirPermissaoEdicao();
    final batch = _db.batch();
    for (final eq in equipamentos) {
      batch.set(_colEquipamentos.doc(eq.id), eq.toJson());
    }
    await batch.commit();
    if (resumoAuditoria != null) {
      await AuditoriaService.registrar(
        acao: 'atualizar_equipamentos',
        colecao: 'equipamentos',
        documentoId: equipamentos.map((e) => e.id).join(','),
        resumo: resumoAuditoria,
      );
    }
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
    _exigirPermissaoEdicao();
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
    _exigirPermissaoEdicao();
    final docAntes = await _colCiclos.doc(ciclo.cpf).get();
    await _colCiclos.doc(ciclo.cpf).set(ciclo.toJson());
    await AuditoriaService.registrar(
      acao: docAntes.exists ? 'editar_ciclo' : 'instalar_revestimento',
      colecao: 'ciclos',
      documentoId: ciclo.cpf,
      resumo: '${ciclo.equipamentoId} · ${ciclo.componenteNome} (CPF ${ciclo.cpf})',
      antes: docAntes.data(),
      depois: ciclo.toJson(),
    );
  }

  /// Adiciona uma nova medição a um ciclo existente.
  static Future<void> adicionarMedicao(String cpf, Medicao medicao) async {
    _exigirPermissaoEdicao();
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final novasMedicoes = List<Medicao>.from(ciclo.medicoes)..add(medicao);
    novasMedicoes.sort((a, b) => a.horimetro.compareTo(b.horimetro));
    final atualizado = ciclo.copyWith(medicoes: novasMedicoes);
    await _colCiclos.doc(cpf).set(atualizado.toJson());
    await AuditoriaService.registrar(
      acao: 'registrar_medicao',
      colecao: 'ciclos',
      documentoId: cpf,
      resumo:
          '${ciclo.equipamentoId} · ${ciclo.componenteNome} (CPF $cpf) · Medição ${medicao.horimetro.toStringAsFixed(0)}h',
      antes: doc.data(),
      depois: atualizado.toJson(),
    );
  }

  /// Remove uma medição pelo ID.
  static Future<void> removerMedicao(String cpf, String medicaoId) async {
    _exigirPermissaoEdicao();
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final novasMedicoes =
        ciclo.medicoes.where((m) => m.id != medicaoId).toList();
    final atualizado = ciclo.copyWith(medicoes: novasMedicoes);
    await _colCiclos.doc(cpf).set(atualizado.toJson());
    await AuditoriaService.registrar(
      acao: 'remover_medicao',
      colecao: 'ciclos',
      documentoId: cpf,
      resumo:
          '${ciclo.equipamentoId} · ${ciclo.componenteNome} (CPF $cpf) · Remoção de medição $medicaoId',
      antes: doc.data(),
      depois: atualizado.toJson(),
    );
  }

  /// Marca um ciclo como descartado.
  static Future<void> descartarCiclo(String cpf, DateTime dataDescarte) async {
    _exigirPermissaoEdicao();
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final atualizado = ciclo.copyWith(
      status: StatusCiclo.descartado,
      dataDescarte: dataDescarte,
    );
    await _colCiclos.doc(cpf).set(atualizado.toJson());
    await AuditoriaService.registrar(
      acao: 'descartar_ciclo',
      colecao: 'ciclos',
      documentoId: cpf,
      resumo:
          '${ciclo.equipamentoId} · ${ciclo.componenteNome} (CPF $cpf) · Descartado',
      antes: doc.data(),
      depois: atualizado.toJson(),
    );
  }

  /// Exclui permanentemente um ciclo do Firestore.
  static Future<void> excluirCiclo(String cpf) async {
    _exigirPermissaoEdicao();
    final docAntes = await _colCiclos.doc(cpf).get();
    await _colCiclos.doc(cpf).delete();
    await AuditoriaService.registrar(
      acao: 'excluir_ciclo',
      colecao: 'ciclos',
      documentoId: cpf,
      resumo: 'Exclusão de ciclo CPF $cpf',
      antes: docAntes.data(),
    );
  }

  /// Adiciona um evento de fechamento ou inversão em um ciclo de mandíbula (BR-01).
  static Future<void> adicionarEventoMandibula(
    String cpf,
    EventoMandibula evento,
  ) async {
    _exigirPermissaoEdicao();
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final novosEventos = List<EventoMandibula>.from(ciclo.eventosMandibula)
      ..add(evento);
    novosEventos.sort((a, b) => a.data.compareTo(b.data));
    final atualizado = ciclo.copyWith(eventosMandibula: novosEventos);
    await _colCiclos.doc(cpf).set(atualizado.toJson());
    await AuditoriaService.registrar(
      acao: 'registrar_evento_mandibula',
      colecao: 'ciclos',
      documentoId: cpf,
      resumo:
          '${ciclo.equipamentoId} · ${ciclo.componenteNome} (CPF $cpf) · ${evento.tipo.name}',
      antes: doc.data(),
      depois: atualizado.toJson(),
    );
  }

  /// Remove um evento de mandíbula pelo ID.
  static Future<void> removerEventoMandibula(
    String cpf,
    String eventoId,
  ) async {
    _exigirPermissaoEdicao();
    final doc = await _colCiclos.doc(cpf).get();
    if (!doc.exists) return;

    final ciclo = CicloRevestimento.fromJson(doc.data()!);
    final novosEventos =
        ciclo.eventosMandibula.where((e) => e.id != eventoId).toList();
    final atualizado = ciclo.copyWith(eventosMandibula: novosEventos);
    await _colCiclos.doc(cpf).set(atualizado.toJson());
    await AuditoriaService.registrar(
      acao: 'remover_evento_mandibula',
      colecao: 'ciclos',
      documentoId: cpf,
      resumo:
          '${ciclo.equipamentoId} · ${ciclo.componenteNome} (CPF $cpf) · Remoção de evento $eventoId',
      antes: doc.data(),
      depois: atualizado.toJson(),
    );
  }

  /// Deleta todos os ciclos (reset completo).
  static Future<void> resetarDados() async {
    _exigirPermissaoEdicao();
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
    _exigirPermissaoEdicao();
    final docAntes = await _colHistoricoTrocas.doc(registro.id).get();
    await _colHistoricoTrocas.doc(registro.id).set(registro.toJson());
    await AuditoriaService.registrar(
      acao: docAntes.exists ? 'editar_troca' : 'registrar_troca',
      colecao: 'historico_trocas',
      documentoId: registro.id,
      resumo:
          '${registro.equipamentoId} · ${registro.componenteNome} (${registro.status})',
      antes: docAntes.data(),
      depois: registro.toJson(),
    );
  }

  /// Exclui um registro do histórico de trocas.
  static Future<void> excluirRegistroTroca(String id) async {
    _exigirPermissaoEdicao();
    final docAntes = await _colHistoricoTrocas.doc(id).get();
    await _colHistoricoTrocas.doc(id).delete();
    await AuditoriaService.registrar(
      acao: 'excluir_troca',
      colecao: 'historico_trocas',
      documentoId: id,
      resumo: 'Exclusão de registro do histórico ($id)',
      antes: docAntes.data(),
    );
  }
}


import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'models/calculo_resultado.dart';
import 'models/ciclo_revestimento.dart';
import 'models/equipamento.dart';
import 'models/evento_mandibula.dart';
import 'models/medicao.dart';
import 'models/registro_troca.dart';
import 'services/auth_service.dart';
import 'services/calculo_service.dart';
import 'services/historico_trocas_service.dart';
import 'services/html_open_service.dart';
import 'services/html_relatorio_service.dart';
import 'services/pdf_download_service.dart';
import 'services/pdf_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';
import 'widgets/card_equipamento.dart';
import 'widgets/card_revestimento.dart';
import 'widgets/dashboard_cockpit_view.dart';
import 'widgets/dialog_descartar_ciclo.dart';
import 'widgets/dialog_evento_mandibula.dart';
import 'widgets/dialog_login.dart';
import 'widgets/dialog_nova_medicao.dart';
import 'widgets/dialog_novo_ciclo.dart';
import 'widgets/dialog_relatorio_opcoes.dart';
import 'widgets/dialog_trocar_senha.dart';
import 'widgets/historico_trocas_view.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await themeController.init();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await authService.init();
  } catch (e, stack) {
    debugPrint('Erro ao inicializar Firebase: $e\n$stack');
  }
  runApp(const RevestimentoApp());
}

class RevestimentoApp extends StatelessWidget {
  const RevestimentoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Vida Útil & Rastreabilidade de Revestimentos',
          debugShowCheckedModeBanner: false,
          theme: AppThemes.lightTheme,
          darkTheme: AppThemes.darkTheme,
          themeMode: themeController.themeMode,
          home: const MainScreen(),
        );
      },
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _tabIndex = 0;
  bool _carregando = true;
  List<Equipamento> _equipamentos = [];
  List<CicloRevestimento> _ciclos = [];
  List<RegistroTroca> _historicoTrocas = [];
  String? _equipamentoFiltroId;

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  Future<void> _carregarDados() async {
    if (mounted) setState(() => _carregando = true);
    try {
      final equipamentos = await StorageService.carregarEquipamentos();
      final ciclos = await StorageService.carregarCiclos();
      final historico = await StorageService.carregarHistoricoTrocas();

      if (mounted) {
        setState(() {
          _equipamentos = equipamentos;
          _ciclos = ciclos;
          _historicoTrocas = historico;
          if (_equipamentoFiltroId == null && equipamentos.isNotEmpty) {
            _equipamentoFiltroId = equipamentos.first.id;
          }
          _carregando = false;
        });
      }
    } catch (e, stack) {
      debugPrint('Erro ao carregar dados: $e\n$stack');
      if (mounted) {
        final defaults = Equipamento.defaultEquipamentos();
        setState(() {
          _equipamentos = defaults;
          _ciclos = [];
          _historicoTrocas = [];
          if (_equipamentoFiltroId == null && defaults.isNotEmpty) {
            _equipamentoFiltroId = defaults.first.id;
          }
          _carregando = false;
        });
      }
    }
  }

  bool _verificarPermissaoEdicao() {
    if (authService.podeEditar) return true;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Modo visualizador: faça login para realizar alterações.'),
          backgroundColor: Color(0xFFF59E0B),
        ),
      );
    }
    return false;
  }

  Future<void> _abrirModalLogin() async {
    final logado = await showDialog<bool>(
      context: context,
      builder: (_) => const DialogLogin(),
    );
    if (logado == true || authService.podeEditar) {
      await _carregarDados();
    }
  }

  Future<void> _abrirModalTrocarSenhaObrigatoria() async {
    final trocou = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const DialogTrocarSenhaObrigatoria(),
    );
    if (trocou == true) {
      await _carregarDados();
    }
  }

  Future<void> _adicionarCiclo(CicloRevestimento novoCiclo) async {
    if (!_verificarPermissaoEdicao()) return;
    try {
      await StorageService.salvarCiclo(novoCiclo);
      await StorageService.salvarRegistroTroca(
        HistoricoTrocasService.registroEmUsoFromCiclo(novoCiclo),
      );
      await _carregarDados();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Revestimento ${novoCiclo.componenteNome} (${novoCiclo.cpf}) instalado com sucesso!',
            ),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar no Firestore: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _adicionarMedicao(String cpf, Medicao medicao) async {
    if (!_verificarPermissaoEdicao()) return;
    try {
      await StorageService.adicionarMedicao(cpf, medicao);
      await _carregarDados();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Nova medição de ultrassom registrada e vida útil recalculada!',
            ),
            backgroundColor: Color(0xFF2563EB),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao registrar medição: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _removerMedicao(String cpf, String medicaoId) async {
    if (!_verificarPermissaoEdicao()) return;
    try {
      await StorageService.removerMedicao(cpf, medicaoId);
      await _carregarDados();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao remover medição: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _abrirModalEventoMandibula(
    CicloRevestimento ciclo,
    TipoEventoMandibula tipo,
  ) async {
    if (!_verificarPermissaoEdicao()) return;
    final horimetroAtual = ciclo.eventosMandibula.isNotEmpty
        ? ciclo.eventosMandibula.last.horimetro
        : (ciclo.horimetroInicialTractian ??
              ciclo.medicaoInicial?.horimetro ??
              0.0);
    final invCount = ciclo.eventosMandibula
        .where((e) => e.tipo == TipoEventoMandibula.inversao)
        .length;

    await showDialog<void>(
      context: context,
      builder: (ctx) => DialogEventoMandibula(
        ciclo: ciclo,
        tipoInicial: tipo,
        horimetroSugerido: horimetroAtual,
        inversoesAtuais: invCount,
        onSalvar: (evento) async {
          try {
            await StorageService.adicionarEventoMandibula(ciclo.cpf, evento);
            await _carregarDados();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    evento.tipo == TipoEventoMandibula.inversao
                        ? 'Inversão registrada com sucesso!'
                        : 'Verificação de fechamento salva!',
                  ),
                  backgroundColor: const Color(0xFF10B981),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erro ao salvar evento: $e'),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _removerEventoMandibula(String cpf, String eventoId) async {
    if (!_verificarPermissaoEdicao()) return;
    try {
      await StorageService.removerEventoMandibula(cpf, eventoId);
      await _carregarDados();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao remover evento: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _descartarCiclo(CicloRevestimento ciclo) async {
    if (!_verificarPermissaoEdicao()) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => DialogDescartarCiclo(
        ciclo: ciclo,
        equipamentos: _equipamentos,
        historicoTrocas: _historicoTrocas,
        onConfirmar: (registro) async {
          try {
            await StorageService.salvarRegistroTroca(registro);
            await StorageService.descartarCiclo(
              ciclo.cpf,
              registro.dataReferencia,
            );
            await _carregarDados();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Troca de ${ciclo.componenteNome} registrada no histórico (${registro.horasBase.toStringAsFixed(0)}h Tractian)!',
                  ),
                  backgroundColor: const Color(0xFF10B981),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erro ao registrar troca: $e'),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _abrirModalTrocaManual() async {
    if (!_verificarPermissaoEdicao()) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => DialogDescartarCiclo(
        equipamentos: _equipamentos,
        historicoTrocas: _historicoTrocas,
        onConfirmar: (registro) async {
          try {
            await StorageService.salvarRegistroTroca(registro);
            await _carregarDados();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Registro adicionado ao Histórico de Trocas!'),
                  backgroundColor: Color(0xFF10B981),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erro ao salvar registro: $e'),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _editarRegistroTroca(RegistroTroca registro) async {
    if (!_verificarPermissaoEdicao()) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => DialogDescartarCiclo(
        registroEdicao: registro,
        equipamentos: _equipamentos,
        historicoTrocas: _historicoTrocas,
        onConfirmar: (atualizado) async {
          try {
            await StorageService.salvarRegistroTroca(atualizado);
            if (atualizado.isEmUso && atualizado.cpfCiclo != null) {
              final cicloVinculado = _ciclos
                  .where((c) => c.cpf == atualizado.cpfCiclo)
                  .firstOrNull;
              if (cicloVinculado != null) {
                final cicloAtualizado = cicloVinculado.copyWith(
                  dataInstalacao: atualizado.dataEntrada,
                  numeroDoc: atualizado.numeroDoc,
                  fabricante: atualizado.fabricante,
                  perfil: atualizado.perfil,
                  horimetroInicialTractian: atualizado.horimetroInicialTractian,
                  horimetroInicialProd: atualizado.horimetroInicialProd,
                  observacoes: atualizado.observacoes,
                );
                await StorageService.salvarCiclo(cicloAtualizado);
              }
            }
            await _carregarDados();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Registro do histórico atualizado com sucesso!',
                  ),
                  backgroundColor: Color(0xFF10B981),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erro ao atualizar registro: $e'),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _excluirRegistroTroca(String id) async {
    if (!_verificarPermissaoEdicao()) return;
    try {
      await StorageService.excluirRegistroTroca(id);
      await _carregarDados();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao excluir registro: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _excluirCiclo(String cpf) async {
    if (!_verificarPermissaoEdicao()) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.of(ctx).cardSecondaryBg,
        title: const Text('Confirmar Exclusão'),
        content: Text(
          'Deseja excluir permanentemente o registro do revestimento CPF $cpf?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Color(0xFF9CA3AF)),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
            ),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      try {
        await StorageService.excluirCiclo(cpf);
        final emUsoDoc = _historicoTrocas
            .where((r) => r.id == 'troca_$cpf' && r.isEmUso)
            .firstOrNull;
        if (emUsoDoc != null) {
          await StorageService.excluirRegistroTroca(emUsoDoc.id);
        }
        await _carregarDados();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao excluir ciclo: $e'),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        }
      }
    }
  }

  void _abrirModalNovoCiclo(Equipamento equip) {
    if (!_verificarPermissaoEdicao()) return;
    showDialog(
      context: context,
      builder: (ctx) => DialogNovoCiclo(
        equipamento: equip,
        historicoCiclos: _ciclos,
        historicoTrocas: _historicoTrocas,
        onSalvar: _adicionarCiclo,
      ),
    );
  }

  void _abrirModalNovaMedicao(CicloRevestimento ciclo) {
    if (!_verificarPermissaoEdicao()) return;
    showDialog(
      context: context,
      builder: (ctx) => DialogNovaMedicao(
        ciclo: ciclo,
        onSalvar: (medicao) => _adicionarMedicao(ciclo.cpf, medicao),
      ),
    );
  }

  void _abrirModalGerarRelatorio(
    Equipamento equip,
    List<CicloRevestimento> ciclosAtivos,
  ) {
    if (ciclosAtivos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nenhum revestimento ativo instalado para gerar o relatório.',
          ),
          backgroundColor: Color(0xFFEAB308),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => DialogRelatorioOpcoes(
        equipamento: equip,
        onAbrirHtml: (inspetor, regime) async {
          try {
            final htmlContent = HtmlRelatorioService.gerarHtmlRelatorio(
              equipamento: equip,
              ciclosAtivos: ciclosAtivos,
              inspetor: inspetor,
              regimeHorasDia: regime,
            );

            final fileName = 'Relatorio_Desgaste_${equip.id}.html';
            await HtmlOpenService.abrirHtml(htmlContent, fileName);

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Relatório interativo aberto no navegador para edição e impressão!',
                  ),
                  backgroundColor: Color(0xFF10B981),
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erro ao abrir relatório HTML: $e'),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            }
          }
        },
        onBaixarPdf: (inspetor, regime) async {
          try {
            final pdfBytes = await PdfService.gerarRelatorioPdf(
              equipamento: equip,
              ciclosAtivos: ciclosAtivos,
              inspetor: inspetor,
              regimeHorasDia: regime,
            );

            final fileName = 'Relatorio_Desgaste_${equip.id}.pdf';
            await PdfDownloadService.baixarPdf(pdfBytes, fileName);
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erro ao gerar relatório em PDF: $e'),
                  backgroundColor: const Color(0xFFEF4444),
                ),
              );
            }
          }
        },
      ),
    );
  }

  void _abrirModalEditarHorimetro(Equipamento equip) {
    if (!_verificarPermissaoEdicao()) return;
    final ctrl = TextEditingController(
      text: equip.horimetroAtual.toStringAsFixed(0),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.of(ctx).cardSecondaryBg,
        title: Text(
          'Atualizar Horímetro — ${equip.id}',
          style: TextStyle(
            fontSize: 16,
            color: AppColors.of(ctx).textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Informe o horímetro atual para o britador ${equip.nome}:',
              style: const TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Horímetro Atual (h)',
                suffixText: 'h',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Color(0xFF9CA3AF)),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final novoH = double.tryParse(ctrl.text.replaceAll(',', '.'));
              if (novoH != null) {
                final atualizados = _equipamentos.map((e) {
                  return e.id == equip.id
                      ? e.copyWith(horimetroAtual: novoH)
                      : e;
                }).toList();
                await StorageService.salvarEquipamentos(
                  atualizados,
                  resumoAuditoria:
                      'Atualização de horímetro ${equip.id}: ${novoH.toStringAsFixed(0)}h',
                );
                await _carregarDados();
                if (mounted) Navigator.of(ctx).pop();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
            ),
            child: const Text(
              'Salvar',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final colors = AppColors.of(context);
    final equipAtual = _equipamentos.firstWhere(
      (e) => e.id == _equipamentoFiltroId,
      orElse: () => _equipamentos.first,
    );

    final ciclosAtivosDoEquip = _ciclos
        .where(
          (c) =>
              c.equipamentoId == equipAtual.id && c.status == StatusCiclo.ativo,
        )
        .toList();

    return AnimatedBuilder(
      animation: authService,
      builder: (context, _) {
        final podeEditar = authService.podeEditar;
        return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(
              Icons.shield_outlined,
              color: Color(0xFF60A5FA),
              size: 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Text(
                    'Vida Útil de Revestimento',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Controle & Rastreabilidade CPF (EECCSSAA)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: colors.appbarBg,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.border)),
            ),
            child: Row(
              children: [
                _buildTabItem(0, 'Dashboard Geral', Icons.speed_outlined),
                _buildTabItem(
                  1,
                  'Revestimentos Ativos',
                  Icons.dashboard_outlined,
                ),
                _buildTabItem(2, 'Histórico de Trocas', Icons.history),
                _buildTabItem(
                  3,
                  'Calculadora Rápida',
                  Icons.calculate_outlined,
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (MediaQuery.of(context).size.width >= 900)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: podeEditar
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.success.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: colors.success.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 14,
                            color: colors.success,
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 180),
                            child: Text(
                              'Editor: ${authService.usuarioNome ?? authService.usuarioEmail ?? ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: colors.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.border.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.visibility_outlined,
                            size: 14,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Modo Visualizador',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: podeEditar
                ? OutlinedButton.icon(
                    onPressed: () async {
                      await authService.sair();
                    },
                    icon: const Icon(Icons.logout, size: 15),
                    label: const Text('Sair'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.danger,
                      side: BorderSide(
                        color: colors.danger.withValues(alpha: 0.5),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                : ElevatedButton.icon(
                    onPressed: authService.trocaSenhaObrigatoria
                        ? _abrirModalTrocarSenhaObrigatoria
                        : _abrirModalLogin,
                    icon: Icon(
                      authService.trocaSenhaObrigatoria
                          ? Icons.password_outlined
                          : Icons.login,
                      size: 15,
                    ),
                    label: Text(
                      authService.trocaSenhaObrigatoria
                          ? 'Definir Nova Senha'
                          : 'Entrar',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: authService.trocaSenhaObrigatoria
                          ? colors.warning
                          : colors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
          ),
          AnimatedBuilder(
            animation: themeController,
            builder: (ctx, _) {
              return IconButton(
                icon: Icon(
                  themeController.isDarkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  color: themeController.isDarkMode
                      ? const Color(0xFFFBBF24)
                      : const Color(0xFF475569),
                ),
                tooltip: themeController.isDarkMode
                    ? 'Modo Claro'
                    : 'Modo Escuro',
                onPressed: themeController.toggleTheme,
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.refresh, color: colors.textSecondary),
            tooltip: 'Recarregar dados',
            onPressed: _carregarDados,
          ),
        ],
      ),
      body: SafeArea(
        child: _tabIndex == 0
            ? DashboardCockpitView(
                equipamentos: _equipamentos,
                ciclos: _ciclos,
                historicoTrocas: _historicoTrocas,
                onVerDetalhesEquipamento: (equipId) {
                  setState(() {
                    _equipamentoFiltroId = equipId;
                    _tabIndex = 1;
                  });
                },
                onAbrirModalRelatorio: (equip, ciclosDoEquip) {
                  _abrirModalGerarRelatorio(equip, ciclosDoEquip);
                },
                onAtualizarHorimetro: (equip) {
                  _abrirModalEditarHorimetro(equip);
                },
              )
            : (_tabIndex == 1
                  ? _buildTabAtivos(equipAtual, ciclosAtivosDoEquip)
                  : (_tabIndex == 2
                        ? HistoricoTrocasView(
                            equipamentos: _equipamentos,
                            registros: _historicoTrocas,
                            ciclos: _ciclos,
                            podeEditar: podeEditar,
                            onRegistrarTrocaManual: _abrirModalTrocaManual,
                            onRegistrarTrocaCiclo: _descartarCiclo,
                            onEditarRegistro: _editarRegistroTroca,
                            onExcluirRegistro: _excluirRegistroTroca,
                          )
                        : const CalculadoraAvulsaView())),
      ),
    );
      },
    );
  }

  Widget _buildTabItem(int index, String label, IconData icon) {
    final isSelected = _tabIndex == index;
    final colors = AppColors.of(context);
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tabIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: isSelected ? colors.primary : Colors.transparent,
                width: 2.5,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? colors.primaryLight : colors.textSecondary,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: isSelected
                        ? colors.textPrimary
                        : colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabAtivos(
    Equipamento equipAtual,
    List<CicloRevestimento> ciclosAtivos,
  ) {
    // Calcular gargalo geral do conjunto (menor horas entre manto e bojo, etc.)
    String? conjuntoLimitante;
    double? menorHorasConjunto;

    for (final c in ciclosAtivos) {
      final res = CalculoService.calcularCiclo(c);
      if (res.horasRestantes != null) {
        if (menorHorasConjunto == null ||
            res.horasRestantes! < menorHorasConjunto) {
          menorHorasConjunto = res.horasRestantes;
          conjuntoLimitante = '${c.componenteNome} (Ponto ${res.pontoCritico})';
        }
      }
    }

    final colors = AppColors.of(context);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Seletor de Britadores (Tabs horizontais)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _equipamentos.map((e) {
              final isSel = e.id == _equipamentoFiltroId;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(e.nome),
                  selected: isSel,
                  selectedColor: colors.primarySurface,
                  backgroundColor: colors.cardSecondaryBg,
                  labelStyle: TextStyle(
                    color: isSel ? colors.primaryLight : colors.textSecondary,
                    fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                  side: BorderSide(
                    color: isSel ? colors.primary : colors.border,
                  ),
                  onSelected: (_) =>
                      setState(() => _equipamentoFiltroId = e.id),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        // Header do Equipamento selecionado
        CardEquipamento(
          equipamento: equipAtual,
          ciclosAtivos: ciclosAtivos,
          podeEditar: authService.podeEditar,
          onInstalarNovo: () => _abrirModalNovoCiclo(equipAtual),
          onAtualizarHorimetro: () => _abrirModalEditarHorimetro(equipAtual),
          onGerarRelatorio: () =>
              _abrirModalGerarRelatorio(equipAtual, ciclosAtivos),
        ),

        // Banner de Gargalo Geral do Britador
        if (conjuntoLimitante != null && menorHorasConjunto != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: colors.accentInfoBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.primary.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.speed, color: Color(0xFF60A5FA), size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Elemento Limitante do Conjunto Britador',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF93C5FD),
                        ),
                      ),
                      Text(
                        '$conjuntoLimitante · ${menorHorasConjunto.toStringAsFixed(0)}h restantes',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Estimativa de ${(menorHorasConjunto / regimeReferenciaPadrao).toStringAsFixed(1)} dias no regime padrão (18h - 2 turnos)',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF9CA3AF),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        // Lista de Cards de Revestimentos
        if (ciclosAtivos.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: colors.cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.build_circle_outlined,
                  size: 48,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Nenhum revestimento ativo montado neste britador.',
                  style: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
                ),
                if (authService.podeEditar) ...[
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => _abrirModalNovoCiclo(equipAtual),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Registrar Montagem com CPF'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          )
        else
          ...ciclosAtivos.map(
            (c) => CardRevestimento(
              ciclo: c,
              historicoTrocas: _historicoTrocas,
              podeEditar: authService.podeEditar,
              onNovaMedicao: () => _abrirModalNovaMedicao(c),
              onRemoverMedicao: (mId) => _removerMedicao(c.cpf, mId),
              onNovoEventoMandibula: (tipo) =>
                  _abrirModalEventoMandibula(c, tipo),
              onRemoverEventoMandibula: (evId) =>
                  _removerEventoMandibula(c.cpf, evId),
              onDescartar: () => _descartarCiclo(c),
              onExcluir: () => _excluirCiclo(c.cpf),
            ),
          ),
      ],
    );
  }
}

/// Aba com a Calculadora Rápida / Instantânea avulsa
class CalculadoraAvulsaView extends StatefulWidget {
  const CalculadoraAvulsaView({super.key});

  @override
  State<CalculadoraAvulsaView> createState() => _CalculadoraAvulsaViewState();
}

class _CalculadoraAvulsaViewState extends State<CalculadoraAvulsaView> {
  String _modeloSelecionado = 'HP300';
  final TextEditingController horimetroCtrl = TextEditingController(
    text: '511',
  );
  final TextEditingController margemCtrl = TextEditingController(text: '25');

  late final Map<String, TextEditingController> mantoNovoCtrl;
  late final Map<String, TextEditingController> mantoAtualCtrl;
  late final Map<String, TextEditingController> bojoNovoCtrl;
  late final Map<String, TextEditingController> bojoAtualCtrl;

  @override
  void initState() {
    super.initState();
    mantoNovoCtrl = {
      'A': TextEditingController(text: '31'),
      'B': TextEditingController(text: '53'),
      'C': TextEditingController(text: '86'),
      'D': TextEditingController(text: '43'),
    };
    mantoAtualCtrl = {
      'A': TextEditingController(text: '29'),
      'B': TextEditingController(text: '37'),
      'C': TextEditingController(text: '35'),
      'D': TextEditingController(text: '30'),
    };
    bojoNovoCtrl = {
      'A': TextEditingController(text: '31'),
      'B': TextEditingController(text: '53'),
      'C': TextEditingController(text: '86'),
      'D': TextEditingController(text: '43'),
    };
    bojoAtualCtrl = {
      'A': TextEditingController(text: '28'),
      'B': TextEditingController(text: '32'),
      'C': TextEditingController(text: '40'),
      'D': TextEditingController(text: '31'),
    };
  }

  void _aplicarPresetModelo(String modelo) {
    setState(() {
      _modeloSelecionado = modelo;
      if (modelo == 'HP300') {
        // HP300: A:31, B:53, C:86, D:43
        mantoNovoCtrl['A']!.text = '31';
        mantoNovoCtrl['B']!.text = '53';
        mantoNovoCtrl['C']!.text = '86';
        mantoNovoCtrl['D']!.text = '43';

        bojoNovoCtrl['A']!.text = '31';
        bojoNovoCtrl['B']!.text = '53';
        bojoNovoCtrl['C']!.text = '86';
        bojoNovoCtrl['D']!.text = '43';

        mantoAtualCtrl['A']!.text = '29';
        mantoAtualCtrl['B']!.text = '37';
        mantoAtualCtrl['C']!.text = '35';
        mantoAtualCtrl['D']!.text = '30';

        bojoAtualCtrl['A']!.text = '28';
        bojoAtualCtrl['B']!.text = '32';
        bojoAtualCtrl['C']!.text = '40';
        bojoAtualCtrl['D']!.text = '31';
        horimetroCtrl.text = '511';
      } else {
        // HP200: A:33, B:55, C:60, D:78
        mantoNovoCtrl['A']!.text = '33';
        mantoNovoCtrl['B']!.text = '55';
        mantoNovoCtrl['C']!.text = '60';
        mantoNovoCtrl['D']!.text = '78';

        bojoNovoCtrl['A']!.text = '33';
        bojoNovoCtrl['B']!.text = '55';
        bojoNovoCtrl['C']!.text = '60';
        bojoNovoCtrl['D']!.text = '78';

        mantoAtualCtrl['A']!.text = '30';
        mantoAtualCtrl['B']!.text = '46';
        mantoAtualCtrl['C']!.text = '48';
        mantoAtualCtrl['D']!.text = '60';

        bojoAtualCtrl['A']!.text = '31';
        bojoAtualCtrl['B']!.text = '48';
        bojoAtualCtrl['C']!.text = '50';
        bojoAtualCtrl['D']!.text = '65';
        horimetroCtrl.text = '340';
      }
    });
  }

  double _parse(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '.')) ?? 0;

  Map<String, double> _mapFrom(Map<String, TextEditingController> ctrls) {
    return {for (final p in pontosPadrao) p: _parse(ctrls[p]!)};
  }

  @override
  Widget build(BuildContext context) {
    final horimetro = _parse(horimetroCtrl);
    final margem = _parse(margemCtrl);

    // Criar ciclos fictícios para rodar no motor de cálculo
    final cicloManto = CicloRevestimento(
      cpf: 'SIM-MANTO',
      equipamentoId: 'SIM',
      componenteCodigo: '01',
      componenteNome: 'Manto (Simulação)',
      dataInstalacao: DateTime.now(),
      margemDescarte: margem,
      medicoes: [
        Medicao(
          id: 'sim_m0',
          data: DateTime.now().subtract(const Duration(days: 20)),
          horimetro: 0,
          tipo: TipoMedicao.inicial,
          espessuras: _mapFrom(mantoNovoCtrl),
        ),
        Medicao(
          id: 'sim_m1',
          data: DateTime.now(),
          horimetro: horimetro,
          tipo: TipoMedicao.intermediaria,
          espessuras: _mapFrom(mantoAtualCtrl),
        ),
      ],
    );

    final cicloBojo = CicloRevestimento(
      cpf: 'SIM-BOJO',
      equipamentoId: 'SIM',
      componenteCodigo: '02',
      componenteNome: 'Bojo (Simulação)',
      dataInstalacao: DateTime.now(),
      margemDescarte: margem,
      medicoes: [
        Medicao(
          id: 'sim_b0',
          data: DateTime.now().subtract(const Duration(days: 20)),
          horimetro: 0,
          tipo: TipoMedicao.inicial,
          espessuras: _mapFrom(bojoNovoCtrl),
        ),
        Medicao(
          id: 'sim_b1',
          data: DateTime.now(),
          horimetro: horimetro,
          tipo: TipoMedicao.intermediaria,
          espessuras: _mapFrom(bojoAtualCtrl),
        ),
      ],
    );

    final resManto = CalculoService.calcularCiclo(cicloManto);
    final resBojo = CalculoService.calcularCiclo(cicloBojo);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Simulador de Cálculo Rápido (Avulso)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Insira espessuras para cálculo instantâneo sem necessidade de salvar no banco.',
          style: TextStyle(fontSize: 12, color: Color(0xFF9CA3AF)),
        ),
        const SizedBox(height: 14),

        // Seletor de Modelo HP300 vs HP200
        Row(
          children: [
            const Text(
              'Modelo Base: ',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF9CA3AF),
              ),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('HP300 (BR-02)'),
              selected: _modeloSelecionado == 'HP300',
              selectedColor: const Color(0xFF2563EB),
              backgroundColor: AppColors.of(context).cardSecondaryBg,
              labelStyle: TextStyle(
                color: _modeloSelecionado == 'HP300'
                    ? Colors.white
                    : const Color(0xFF9CA3AF),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
              onSelected: (_) => _aplicarPresetModelo('HP300'),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('HP200 (BR-03 / BR-04)'),
              selected: _modeloSelecionado == 'HP200',
              selectedColor: const Color(0xFF10B981),
              backgroundColor: AppColors.of(context).cardSecondaryBg,
              labelStyle: TextStyle(
                color: _modeloSelecionado == 'HP200'
                    ? Colors.white
                    : const Color(0xFF9CA3AF),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
              onSelected: (_) => _aplicarPresetModelo('HP200'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Horímetro e Margem
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: horimetroCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Horímetro Total (h)',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: margemCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Margem Descarte (%)',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        _buildCardSimulacao('Manto', mantoNovoCtrl, mantoAtualCtrl, resManto),
        const SizedBox(height: 14),
        _buildCardSimulacao('Bojo', bojoNovoCtrl, bojoAtualCtrl, resBojo),
      ],
    );
  }

  Widget _buildCardSimulacao(
    String nome,
    Map<String, TextEditingController> novoCtrl,
    Map<String, TextEditingController> atualCtrl,
    CalculoCicloResultado resultado,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              nome,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              'Espessura Nova (mm)',
              style: TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 6),
            _linhaCampos(novoCtrl),
            const SizedBox(height: 10),
            const Text(
              'Espessura Atual (mm) — ultrassom',
              style: TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 6),
            _linhaCampos(atualCtrl),
            const SizedBox(height: 12),
            for (final p in pontosPadrao) _linhaResultadoPonto(p, resultado),
            if (resultado.pontoCritico != null &&
                resultado.horasRestantes != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.of(context).dangerBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Ponto limitante: ${resultado.pontoCritico} — '
                  '${resultado.horasRestantes!.toStringAsFixed(0)}h '
                  '(${(resultado.horasRestantes! / regimeReferenciaPadrao).toStringAsFixed(1)} dias a 18h/dia)',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFCA5A5),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _linhaCampos(Map<String, TextEditingController> ctrls) {
    return Row(
      children: [
        for (final p in pontosPadrao)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                children: [
                  Text(
                    p,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: corPonto[p],
                    ),
                  ),
                  const SizedBox(height: 2),
                  TextField(
                    controller: ctrls[p],
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    style: const TextStyle(fontSize: 13),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _linhaResultadoPonto(String p, CalculoCicloResultado resultado) {
    final r = resultado.porPonto[p];
    if (r == null) return const SizedBox.shrink();
    final dias = r.horasRestantes != null
        ? r.horasRestantes! / regimeReferenciaPadrao
        : null;

    return Builder(
      builder: (ctx) => Container(
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.of(ctx).border)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              child: Text(
                p,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: corPonto[p],
                ),
              ),
            ),
            Expanded(
              child: Text(
                'desgaste ${r.desgasteAcumulado.toStringAsFixed(1)}mm · '
                'taxa ${r.taxaGlobal.toStringAsFixed(4)}mm/h · '
                'limite ${r.limiteDescarte.toStringAsFixed(1)}mm',
                style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
              ),
            ),
            Text(
              r.horasRestantes != null
                  ? '${r.horasRestantes!.toStringAsFixed(0)}h (${dias!.toStringAsFixed(1)}d)'
                  : '—',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

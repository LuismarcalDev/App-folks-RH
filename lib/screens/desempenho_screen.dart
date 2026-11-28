import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/funcionario_service.dart';
import '../services/tarefa_service.dart';
import '../theme/app_colors.dart';

class DesempenhoScreen extends StatefulWidget {
  final List<Task>? tasks;

  const DesempenhoScreen({super.key, this.tasks});

  @override
  State<DesempenhoScreen> createState() => _DesempenhoScreenState();
}

class _DesempenhoScreenState extends State<DesempenhoScreen> {
  List<UserProfile> _funcionarios = [];
  List<Task> _localTasks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _funcionarios = List.from(UserSession.allUsers);
    _localTasks = widget.tasks != null
        ? List.from(widget.tasks!)
        : List.from(TaskSession.tasks);
    _carregarDados();
  }

  @override
  void didUpdateWidget(covariant DesempenhoScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tasks != null) {
      _localTasks = List.from(widget.tasks!);
    }
  }

  Future<void> _carregarDados() async {
    if (mounted && _funcionarios.isEmpty) {
      setState(() => _isLoading = true);
    }
    final results = await Future.wait([
      FuncionarioService.listarFuncionarios(),
      if (widget.tasks == null) TarefaService.listarTarefas(),
    ]);
    if (!mounted) return;
    setState(() {
      _funcionarios = List<UserProfile>.from(results[0] as List);
      if (widget.tasks == null && results.length > 1) {
        _localTasks = List<Task>.from(results[1] as List);
      }
      _isLoading = false;
    });
  }

  List<_FuncionarioDesempenho> _calcularDesempenhoFuncionarios(List<Task> allTasks) {
    final List<_FuncionarioDesempenho> lista = [];

    for (final func in _funcionarios) {
      final funcTasks = allTasks.where((t) {
        if (func.id != null && t.userId != null) {
          return t.userId == func.id;
        }
        return t.managerName.trim().toLowerCase() == func.name.trim().toLowerCase();
      }).toList();

      final total = funcTasks.length;
      final concluidas = funcTasks.where((t) => t.status == TaskStatus.concluido).length;
      final emAndamento = funcTasks.where((t) => t.status == TaskStatus.emAndamento).length;
      final pendentes = funcTasks.where((t) => t.status == TaskStatus.pendente).length;
      final taxa = total > 0 ? (concluidas / total) : 0.0;

      lista.add(
        _FuncionarioDesempenho(
          nome: func.name,
          cargo: func.role,
          tipo: func.tipo,
          iniciais: func.initials,
          total: total,
          concluidas: concluidas,
          emAndamento: emAndamento,
          pendentes: pendentes,
          taxaConclusao: taxa,
        ),
      );
    }

    // Ordena por maior número de concluídas e depois maior taxa de conclusão
    lista.sort((a, b) {
      final cmpRate = b.taxaConclusao.compareTo(a.taxaConclusao);
      if (cmpRate != 0) return cmpRate;
      final cmpDone = b.concluidas.compareTo(a.concluidas);
      if (cmpDone != 0) return cmpDone;
      return b.total.compareTo(a.total);
    });

    return lista;
  }

  @override
  Widget build(BuildContext context) {
    final user = UserSession.current;
    final perms = user.permissions;

    if (!perms.verDesempenho && !user.isAdmin) {
      return Scaffold(
        backgroundColor: AppColors.bgMain,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderSubtle, width: 1.0),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_person_outlined, color: Colors.amberAccent, size: 52),
                    const SizedBox(height: 14),
                    const Text(
                      'ACESSO RESTRITO AOS INDICADORES',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Olá, ${user.name} (${user.tipo.toUpperCase()}).\n'
                      'Sua conta não possui a permissão para visualizar métricas de desempenho.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final allTasks = widget.tasks ?? _localTasks;
    final total = allTasks.length;
    final emAndamento = allTasks.where((t) => t.status == TaskStatus.emAndamento).length;
    final pendentes = allTasks.where((t) => t.status == TaskStatus.pendente).length;
    final concluidas = allTasks.where((t) => t.status == TaskStatus.concluido).length;
    final desempenhoFuncionarios = _calcularDesempenhoFuncionarios(allTasks);

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _carregarDados,
          color: Colors.white,
          backgroundColor: AppColors.primaryNavy,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'DESEMPENHO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                  IconButton(
                    onPressed: _carregarDados,
                    tooltip: 'Atualizar indicadores',
                    icon: const Icon(Icons.refresh, color: Colors.white70, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _buildStatCard('Total', total.toString(), AppColors.primaryNavy),
                  const SizedBox(width: 8),
                  _buildStatCard('Andamento', emAndamento.toString(), const Color(0xFF2A4365)),
                  const SizedBox(width: 8),
                  _buildStatCard('Pendentes', pendentes.toString(), AppColors.warningAmber),
                  const SizedBox(width: 8),
                  _buildStatCard('Concluídas', concluidas.toString(), AppColors.successGreen),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderSubtle, width: 1.0),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Distribuição Geral por Status',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        SizedBox(
                          width: 90,
                          height: 90,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CircularProgressIndicator(
                                value: total > 0 ? (concluidas / total) : 0,
                                strokeWidth: 10,
                                backgroundColor: AppColors.primaryNavy,
                                color: AppColors.successGreen,
                              ),
                              Text(
                                total > 0 ? '${((concluidas / total) * 100).toInt()}%' : '0%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLegendItem('Em Andamento', AppColors.primaryNavy, emAndamento),
                              const SizedBox(height: 6),
                              _buildLegendItem('Pendente', AppColors.warningAmber, pendentes),
                              const SizedBox(height: 6),
                              _buildLegendItem('Concluído', AppColors.successGreen, concluidas),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'DESEMPENHO POR FUNCIONÁRIO',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primaryNavy,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Text(
                      '${desempenhoFuncionarios.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_isLoading && desempenhoFuncionarios.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                )
              else if (desempenhoFuncionarios.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: const Center(
                    child: Text(
                      'Nenhum funcionário encontrado para calcular desempenho.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                ...desempenhoFuncionarios.asMap().entries.map(
                      (entry) => _buildFuncionarioCard(entry.value, entry.key + 1),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFuncionarioCard(_FuncionarioDesempenho item, int posicao) {
    final pct = (item.taxaConclusao * 100).round();
    final progressColor = pct >= 70
        ? AppColors.successGreen
        : pct >= 40
            ? AppColors.warningAmber
            : Colors.redAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primaryNavy,
                child: Text(
                  item.iniciais,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '#$posicao ',
                          style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            item.nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.cargo} • ${item.tipo.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: progressColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: progressColor.withValues(alpha: 0.6)),
                ),
                child: Text(
                  '$pct%',
                  style: TextStyle(
                    color: progressColor,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: item.taxaConclusao,
              minHeight: 7,
              backgroundColor: Colors.white12,
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMiniMetric('Total', item.total, Colors.white70),
              _buildMiniMetric('Concluídas', item.concluidas, AppColors.successGreen),
              _buildMiniMetric('Andamento', item.emAndamento, Colors.lightBlueAccent),
              _buildMiniMetric('Pendentes', item.pendentes, AppColors.warningAmber),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMiniMetric(String label, int value, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value ',
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildStatCard(String title, String count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borderMedium, width: 1.0),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color, int count) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ),
        Text(
          count.toString(),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _FuncionarioDesempenho {
  final String nome;
  final String cargo;
  final String tipo;
  final String iniciais;
  final int total;
  final int concluidas;
  final int emAndamento;
  final int pendentes;
  final double taxaConclusao;

  const _FuncionarioDesempenho({
    required this.nome,
    required this.cargo,
    required this.tipo,
    required this.iniciais,
    required this.total,
    required this.concluidas,
    required this.emAndamento,
    required this.pendentes,
    required this.taxaConclusao,
  });
}

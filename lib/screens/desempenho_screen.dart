import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../services/funcionario_service.dart';
import '../services/tarefa_service.dart';
import '../theme/app_colors.dart';
import '../widgets/task_details_modal.dart';

class DesempenhoScreen extends StatefulWidget {
  final List<Task>? tasks;

  const DesempenhoScreen({super.key, this.tasks});

  @override
  State<DesempenhoScreen> createState() => _DesempenhoScreenState();
}

class _DesempenhoScreenState extends State<DesempenhoScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
      final noPrazo = funcTasks.where((t) => t.isCompletedOnTime).length;
      final tarefasAtrasadas = funcTasks
          .where((t) => t.isOverdue || t.isCompletedLate)
          .toList()
        ..sort((a, b) => a.dueDateOnly.compareTo(b.dueDateOnly));
      final foraDoPrazo = tarefasAtrasadas.length;
      final emAbertoNoPrazo = funcTasks
          .where((t) => t.status != TaskStatus.concluido && !t.isOverdue)
          .length;
      final taxaNoPrazo = total > 0 ? (noPrazo / total) : 0.0;

      lista.add(
        _FuncionarioDesempenho(
          nome: func.name,
          cargo: func.role,
          tipo: func.tipo,
          iniciais: func.initials,
          total: total,
          noPrazo: noPrazo,
          emAbertoNoPrazo: emAbertoNoPrazo,
          foraDoPrazo: foraDoPrazo,
          taxaNoPrazo: taxaNoPrazo,
          tarefasAtrasadas: tarefasAtrasadas,
        ),
      );
    }

    // Ordena por maior % de entrega dentro do prazo e depois maior volume entregue no prazo
    lista.sort((a, b) {
      final cmpRate = b.taxaNoPrazo.compareTo(a.taxaNoPrazo);
      if (cmpRate != 0) return cmpRate;
      final cmpOnTime = b.noPrazo.compareTo(a.noPrazo);
      if (cmpOnTime != 0) return cmpOnTime;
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
    final noPrazoGeral = allTasks.where((t) => t.isCompletedOnTime).length;
    final emAbertoGeral = allTasks
        .where((t) => t.status != TaskStatus.concluido && !t.isOverdue)
        .length;
    final atrasadasGeral =
        allTasks.where((t) => t.isCompletedLate || t.isOverdue).length;
    final pctGeralNoPrazo = total > 0 ? ((noPrazoGeral / total) * 100).round() : 0;

    final todosFuncionarios = _calcularDesempenhoFuncionarios(allTasks);
    final q = _searchQuery.trim().toLowerCase();
    final funcionariosFiltrados = q.isEmpty
        ? todosFuncionarios
        : todosFuncionarios.where((f) {
            return f.nome.toLowerCase().contains(q) ||
                f.cargo.toLowerCase().contains(q) ||
                f.tipo.toLowerCase().contains(q);
          }).toList();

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
                  _buildStatCard('No Prazo', noPrazoGeral.toString(), AppColors.successGreen),
                  const SizedBox(width: 8),
                  _buildStatCard('Em Aberto', emAbertoGeral.toString(), const Color(0xFF2A4365)),
                  const SizedBox(width: 8),
                  _buildStatCard('Atraso/Exp.', atrasadasGeral.toString(), Colors.redAccent.shade700),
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
                      'Entregas Dentro do Prazo (Geral)',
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
                                value: total > 0 ? (noPrazoGeral / total) : 0,
                                strokeWidth: 10,
                                backgroundColor: Colors.white12,
                                color: AppColors.successGreen,
                              ),
                              Text(
                                '$pctGeralNoPrazo%',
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
                              _buildLegendItem('Entregues no prazo', AppColors.successGreen, noPrazoGeral),
                              const SizedBox(height: 6),
                              _buildLegendItem('Em aberto (no prazo)', Colors.lightBlueAccent, emAbertoGeral),
                              const SizedBox(height: 6),
                              _buildLegendItem('Expiradas / Atraso', Colors.redAccent, atrasadasGeral),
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
                      '${funcionariosFiltrados.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Porcentagem calculada pelas tarefas entregues antes de expirar o prazo.',
                style: TextStyle(color: Colors.white54, fontSize: 11.5),
              ),
              const SizedBox(height: 10),

              // Barra de pesquisa de funcionário
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.bgInput,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _searchQuery.isNotEmpty
                        ? AppColors.borderFocused
                        : AppColors.borderSubtle,
                  ),
                ),
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  onChanged: (val) => setState(() => _searchQuery = val),
                  decoration: InputDecoration(
                    hintText: 'Pesquisar funcionário por nome ou cargo...',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 12.5),
                    prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 19),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close, color: Colors.white70, size: 17),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              if (_isLoading && todosFuncionarios.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                )
              else if (funcionariosFiltrados.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Center(
                    child: Text(
                      _searchQuery.trim().isNotEmpty
                          ? 'Nenhum funcionário encontrado para "$_searchQuery".'
                          : 'Nenhum funcionário encontrado para calcular desempenho.',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                ...funcionariosFiltrados.asMap().entries.map((entry) {
                  final rank = todosFuncionarios.indexOf(entry.value) + 1;
                  return _buildFuncionarioCard(entry.value, rank);
                }),
            ],
          ),
        ),
      ),
    );
  }

  void _abrirTarefasAtrasadas(_FuncionarioDesempenho item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final atrasadas = item.tarefasAtrasadas;
        return DraggableScrollableSheet(
          initialChildSize: atrasadas.isEmpty ? 0.42 : 0.68,
          minChildSize: 0.35,
          maxChildSize: 0.9,
          expand: false,
          builder: (_, scrollController) => Container(
            decoration: AppColors.modalSheetDecoration(),
            child: Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                  child: Row(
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
                            Text(
                              item.nome,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Tarefas atrasadas (${atrasadas.length}) • ${(item.taxaNoPrazo * 100).round()}% no prazo',
                              style: const TextStyle(color: Colors.white60, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Divider(color: Colors.white.withValues(alpha: 0.1), height: 1),
                Expanded(
                  child: atrasadas.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Icon(
                                  Icons.check_circle_outline,
                                  color: AppColors.successGreen,
                                  size: 48,
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Nenhuma tarefa atrasada!',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'Este funcionário está com todas as demandas em dia.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white60, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                          itemCount: atrasadas.length,
                          itemBuilder: (_, index) {
                            final task = atrasadas[index];
                            final isExpirada = task.isOverdue;
                            final badgeColor =
                                isExpirada ? Colors.redAccent : AppColors.warningAmber;
                            final badgeText = isExpirada
                                ? 'EXPIRADA (EM ABERTO)'
                                : 'ENTREGUE COM ATRASO';
                            final refDate = isExpirada
                                ? DateTime(
                                    DateTime.now().year,
                                    DateTime.now().month,
                                    DateTime.now().day,
                                  )
                                : (task.completedDateOnly ?? DateTime.now());
                            final diasAtraso =
                                refDate.difference(task.dueDateOnly).inDays;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              decoration: BoxDecoration(
                                color: AppColors.bgCard,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: badgeColor.withValues(alpha: 0.45),
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  TaskDetailsModal.show(
                                    context: context,
                                    task: task,
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: badgeColor.withValues(alpha: 0.2),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              badgeText,
                                              style: TextStyle(
                                                color: badgeColor,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          if (diasAtraso > 0)
                                            Text(
                                              diasAtraso == 1
                                                  ? '1 dia de atraso'
                                                  : '$diasAtraso dias de atraso',
                                              style: TextStyle(
                                                color: badgeColor,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        task.title,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (task.description.trim().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          task.description,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white60,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 10),
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.event_busy_outlined,
                                            size: 14,
                                            color: Colors.white54,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            'Prazo: ${task.dueDate}',
                                            style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 11.5,
                                            ),
                                          ),
                                          if (!isExpirada && task.completedAt != null) ...[
                                            const SizedBox(width: 12),
                                            Text(
                                              'Concluída: ${task.completedAt}',
                                              style: const TextStyle(
                                                color: Colors.white60,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ],
                                          const Spacer(),
                                          Text(
                                            task.priority.label,
                                            style: TextStyle(
                                              color: task.priority.color,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFuncionarioCard(_FuncionarioDesempenho item, int posicao) {
    final pct = (item.taxaNoPrazo * 100).round();
    final progressColor = item.total == 0
        ? Colors.white54
        : pct >= 70
            ? AppColors.successGreen
            : pct >= 40
                ? AppColors.warningAmber
                : Colors.redAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderSubtle, width: 1.0),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _abrirTarefasAtrasadas(item),
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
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
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${item.noPrazo}/${item.total} no prazo',
                          style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, color: Colors.white38, size: 18),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: item.taxaNoPrazo,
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
                    _buildMiniMetric('No prazo', item.noPrazo, AppColors.successGreen),
                    _buildMiniMetric('Em aberto', item.emAbertoNoPrazo, Colors.lightBlueAccent),
                    _buildMiniMetric('Atraso', item.foraDoPrazo, Colors.redAccent),
                  ],
                ),
              ],
            ),
          ),
        ),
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
  final int noPrazo;
  final int emAbertoNoPrazo;
  final int foraDoPrazo;
  final double taxaNoPrazo;
  final List<Task> tarefasAtrasadas;

  const _FuncionarioDesempenho({
    required this.nome,
    required this.cargo,
    required this.tipo,
    required this.iniciais,
    required this.total,
    required this.noPrazo,
    required this.emAbertoNoPrazo,
    required this.foraDoPrazo,
    required this.taxaNoPrazo,
    required this.tarefasAtrasadas,
  });
}

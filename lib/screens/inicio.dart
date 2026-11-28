import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../routes/app_routes.dart';
import '../services/funcionario_service.dart';
import '../services/notificacao_service.dart';
import '../services/push_notification_service.dart';
import '../services/tarefa_service.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_badges.dart';
import '../widgets/edit_task_modal.dart';
import '../widgets/task_card.dart';
import '../widgets/task_details_modal.dart';
import 'clientes.dart';
import 'desempenho_screen.dart';
import 'notificacao.dart';
import 'tarefas.dart';

class InicioScreen extends StatefulWidget {
  final int initialIndex;

  const InicioScreen({super.key, this.initialIndex = 0});

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> with WidgetsBindingObserver {
  late int _currentIndex;
  List<Task> _tasks = [];
  bool _isLoadingTasks = false;
  int _unreadNotifications = 0;
  int _notifRefreshTrigger = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentIndex = widget.initialIndex;
    _tasks = List.from(TaskSession.tasks);
    _sincronizarPermissoes();
    _carregarTarefas();
    _atualizarContadorNotificacoes();
    PushNotificationService.iniciar(
      onUnreadCountChanged: (count) {
        if (mounted && _unreadNotifications != count) {
          setState(() => _unreadNotifications = count);
        }
      },
    );
  }

  @override
  void dispose() {
    PushNotificationService.parar();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _sincronizarPermissoes();
      _atualizarContadorNotificacoes();
      PushNotificationService.verificarAgora();
    }
  }

  Future<void> _sincronizarPermissoes() async {
    final updated = await FuncionarioService.sincronizarUsuarioAtual();
    if (updated != null && mounted) {
      setState(() {});
    }
  }

  Future<void> _carregarTarefas() async {
    if (mounted) setState(() => _isLoadingTasks = true);
    final loaded = await TarefaService.listarTarefas();
    if (!mounted) return;
    setState(() {
      _tasks = List.from(loaded);
      _isLoadingTasks = false;
    });
  }

  Future<void> _recarregarDashboard() async {
    await Future.wait([
      _sincronizarPermissoes(),
      _carregarTarefas(),
      _atualizarContadorNotificacoes(),
    ]);
  }

  Future<void> _handleStatusUpdate(Task task, TaskStatus newStatus) async {
    final updated = await TarefaService.alterarStatusTarefa(task, newStatus);
    if (!mounted) return;
    setState(() {
      final idx = _tasks.indexWhere((t) => t.id == task.id);
      if (idx != -1) {
        _tasks[idx] = updated;
      }
    });
    _notificarAlteracaoTarefa();

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Status de "${task.title}" alterado para ${newStatus.label}'),
        backgroundColor: newStatus.color,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openEditTask(Task task) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => EditTaskModal(
        task: task,
        onTaskSaved: (updatedTask) {
          setState(() {
            final idx = _tasks.indexWhere((t) => t.id == updatedTask.id);
            if (idx != -1) {
              _tasks[idx] = updatedTask;
            }
          });
          _notificarAlteracaoTarefa();

          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Tarefa "${updatedTask.title}" atualizada com sucesso!'),
              backgroundColor: AppColors.primaryNavy,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 3),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleDeleteTask(Task task) async {
    final success = await TarefaService.excluirTarefa(task);
    if (!mounted) return;
    if (success) {
      setState(() {
        _tasks.removeWhere((t) => t.id == task.id);
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tarefa "${task.title}" excluída com sucesso.'),
          backgroundColor: Colors.redAccent.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _openTaskDetails(Task task, UserPermissions perms) {
    TaskDetailsModal.show(
      context: context,
      task: task,
      onStatusSelected: perms.alterarStatus
          ? (newStatus) => _handleStatusUpdate(task, newStatus)
          : null,
      onEdit: perms.editarTarefas ? () => _openEditTask(task) : null,
      onDelete: perms.excluirTarefas ? () => _handleDeleteTask(task) : null,
    );
  }

  Future<void> _atualizarContadorNotificacoes() async {
    final total = await NotificacaoService.contarNaoLidas();
    if (!mounted) return;
    setState(() {
      _unreadNotifications = total;
    });
  }

  void _selecionarAba(int index) {
    setState(() {
      _currentIndex = index;
      if (index == 4) {
        _notifRefreshTrigger++;
      }
    });
    if (index == 4) {
      _atualizarContadorNotificacoes();
    }
  }

  void _notificarAlteracaoTarefa() {
    setState(() {
      _notifRefreshTrigger++;
    });
    _atualizarContadorNotificacoes();
    PushNotificationService.verificarAgora();
  }

  void _abrirFuncionarios() {
    Navigator.of(context).pushNamed(AppRoute.funcionarios.path).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _abrirPerfil() {
    Navigator.of(context).pushNamed(AppRoute.perfil.path).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = UserSession.current;
    final perms = user.permissions;

    final screens = [
      _buildDashboardTab(user, perms),
      TarefasScreen(
        tasks: _tasks,
        onTasksLoaded: (loaded) {
          setState(() {
            _tasks = List.from(loaded);
          });
        },
        onTaskCreated: (newTask) {
          setState(() {
            _tasks.removeWhere((t) => t.id == newTask.id);
            _tasks.insert(0, newTask);
          });
          _notificarAlteracaoTarefa();
        },
        onStatusUpdated: (task, newStatus) {
          setState(() {
            final idx = _tasks.indexWhere((t) => t.id == task.id);
            if (idx != -1) {
              _tasks[idx] = _tasks[idx].copyWith(status: newStatus);
            }
          });
          _notificarAlteracaoTarefa();
        },
        onTaskEdited: (updatedTask) {
          setState(() {
            final idx = _tasks.indexWhere((t) => t.id == updatedTask.id);
            if (idx != -1) {
              _tasks[idx] = updatedTask;
            }
          });
          _notificarAlteracaoTarefa();
        },
        onTaskDeleted: (task) {
          setState(() {
            _tasks.removeWhere((t) => t.id == task.id);
          });
        },
      ),
      const ClientesScreen(),
      DesempenhoScreen(tasks: _tasks),
      NotificacaoScreen(
        refreshTrigger: _notifRefreshTrigger,
        onUnreadCountChanged: (count) {
          if (_unreadNotifications != count && mounted) {
            setState(() => _unreadNotifications = count);
          }
        },
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.bgMain,
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: screens,
          ),

          // Barra inferior flutuante
          Positioned(
            left: 20,
            right: 20,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              decoration: BoxDecoration(
                color: AppColors.bgNav,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: AppColors.borderMedium),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Expanded(child: _buildNavItem(0, Icons.home_outlined, 'Início')),
                  Expanded(child: _buildNavItem(1, Icons.assignment_outlined, 'Tarefas')),
                  Expanded(child: _buildNavItem(2, Icons.people_outline, 'Clientes')),
                  Expanded(child: _buildNavItem(3, Icons.bar_chart_outlined, 'Desempenho')),
                  Expanded(
                    child: _buildNavItem(
                      4,
                      Icons.notifications_none_outlined,
                      'Avisos',
                      badgeCount: _unreadNotifications,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardTab(UserProfile user, UserPermissions perms) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _recarregarDashboard,
        color: Colors.white,
        backgroundColor: AppColors.primaryNavy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
          // Header com Avatar e Nível
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: InkWell(
                  onTap: _abrirPerfil,
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
                    decoration: BoxDecoration(
                      color: AppColors.bgCard,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppColors.borderMedium),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ProfileAvatar(
                          size: 32,
                          icon: user.isAdmin ? Icons.admin_panel_settings_outlined : Icons.person,
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            user.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: user.isAdmin ? Colors.amber.shade800 : AppColors.primaryNavy,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            user.tipo.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (perms.funcionarios || user.isAdmin)
                Tooltip(
                  message: 'Gerenciar Funcionários',
                  child: InkWell(
                    onTap: _abrirFuncionarios,
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryNavy,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.borderMedium),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.admin_panel_settings, color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text(
                            'Funcionários',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 20),

          // Card de Boas-vindas
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Olá, ${user.name}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${user.role} • ${user.department}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Módulos com acesso liberado para você:',
                  style: TextStyle(color: Colors.white60, fontSize: 11.5),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildModuleBadge('Clientes', perms.clientes, () => _selecionarAba(2)),
                    _buildModuleBadge('Tarefas', perms.tarefas, () => _selecionarAba(1)),
                    _buildModuleBadge('Desempenho', perms.verDesempenho, () => _selecionarAba(3)),
                    _buildModuleBadge('Notificações', perms.notificacoes, () => _selecionarAba(4)),
                    if (perms.funcionarios)
                      _buildModuleBadge('Funcionários', true, _abrirFuncionarios),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Atalhos rápidos
          const Text(
            'NAVEGAÇÃO RÁPIDA',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _buildQuickAction(
                  title: 'Tarefas',
                  icon: Icons.assignment_outlined,
                  onTap: () => _selecionarAba(1),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildQuickAction(
                  title: 'Clientes',
                  icon: Icons.people_outline,
                  onTap: () => _selecionarAba(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildQuickAction(
                  title: 'Desempenho',
                  icon: Icons.bar_chart_outlined,
                  onTap: () => _selecionarAba(3),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildQuickAction(
                  title: 'Avisos',
                  icon: Icons.notifications_none,
                  badgeCount: _unreadNotifications,
                  onTap: () => _selecionarAba(4),
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Seção de Tarefas abaixo das Ações Rápidas
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text(
                    'TAREFAS',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primaryNavy,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Text(
                      '${_tasks.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (perms.tarefas)
                InkWell(
                  onTap: () => _selecionarAba(1),
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ver todas',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right, color: Colors.white70, size: 16),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          if (!perms.tarefas)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_outline, color: Colors.white54, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Seu perfil não possui permissão para visualizar tarefas.',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
                ],
              ),
            )
          else if (_isLoadingTasks && _tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            )
          else if (_tasks.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Column(
                children: [
                  const Icon(Icons.assignment_turned_in_outlined, color: Colors.white38, size: 32),
                  const SizedBox(height: 8),
                  const Text(
                    'Nenhuma tarefa cadastrada ainda',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _selecionarAba(1),
                    icon: const Icon(Icons.add, size: 16, color: Colors.white),
                    label: const Text(
                      'Ir para Tarefas',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: AppColors.borderMedium),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            )
          else
            ..._tasks.map(
              (task) => TaskCard(
                task: task,
                onTap: () => _openTaskDetails(task, perms),
                onStatusSelected: perms.alterarStatus
                    ? (newStatus) => _handleStatusUpdate(task, newStatus)
                    : null,
                onEdit: perms.editarTarefas ? () => _openEditTask(task) : null,
                onDelete: perms.excluirTarefas ? () => _handleDeleteTask(task) : null,
              ),
            ),
        ],
      ),
      ),
    );
  }

  Widget _buildQuickAction({
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          children: [
            _buildIconWithBadge(icon, Colors.white, 24, badgeCount),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModuleBadge(String name, bool enabled, VoidCallback onTap) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: enabled ? AppColors.primaryNavy : Colors.white10,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: enabled ? Colors.greenAccent.withValues(alpha: 0.4) : Colors.white12,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              enabled ? Icons.check_circle_outline : Icons.lock_outline,
              size: 13,
              color: enabled ? Colors.greenAccent : Colors.white38,
            ),
            const SizedBox(width: 4),
            Text(
              name,
              style: TextStyle(
                color: enabled ? Colors.white : Colors.white38,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconWithBadge(IconData icon, Color color, double size, int badgeCount) {
    if (badgeCount <= 0) {
      return Icon(icon, color: color, size: size);
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon, color: color, size: size),
        Positioned(
          top: -5,
          right: -8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
            decoration: BoxDecoration(
              color: Colors.redAccent.shade700,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.bgMain, width: 1),
            ),
            alignment: Alignment.center,
            child: Text(
              badgeCount > 99 ? '99+' : badgeCount.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.bold,
                height: 1.1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNavItem(
    int index,
    IconData icon,
    String label, {
    int badgeCount = 0,
  }) {
    final isSelected = _currentIndex == index;
    final iconColor = isSelected ? Colors.white : Colors.white60;

    return InkWell(
      onTap: () => _selecionarAba(index),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildIconWithBadge(icon, iconColor, 21, badgeCount),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: iconColor,
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

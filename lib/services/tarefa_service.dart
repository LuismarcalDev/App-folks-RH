import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/task_log.dart';
import '../models/user_profile.dart';
import 'api_service.dart';

class TarefaService {
  static Future<List<Task>> listarTarefas() async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiService.baseUrl}/api/tarefas'),
            headers: {
              'Content-Type': 'application/json',
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['tarefas'] as List<dynamic>)
            .map((e) => Task.fromJson(e as Map<String, dynamic>))
            .toList();
        TaskSession.tasks = list;
        return list;
      }
    } catch (e) {
      // Falha de rede ou timeout
    }
    return TaskSession.tasks;
  }

  static Future<Task?> criarTarefa(Task newTask) async {
    if (!UserSession.current.permissions.criarTarefas) {
      return null;
    }

    try {
      final response = await http
          .post(
            Uri.parse('${ApiService.baseUrl}/api/tarefas'),
            headers: {
              'Content-Type': 'application/json',
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
            body: jsonEncode(
              newTask.toJson(userId: newTask.userId ?? UserSession.currentOrNull?.id),
            ),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final created = Task.fromJson(data['tarefa'] as Map<String, dynamic>);
        TaskSession.tasks.removeWhere((t) => t.id == created.id);
        TaskSession.tasks.insert(0, created);
        return created;
      }
      if (response.statusCode == 403 || response.statusCode == 400) {
        return null;
      }
    } catch (_) {}

    TaskSession.tasks.insert(0, newTask);
    return newTask;
  }

  static Future<Task> editarTarefa(Task updatedTask) async {
    try {
      final response = await http
          .put(
            Uri.parse('${ApiService.baseUrl}/api/tarefas/${updatedTask.id}'),
            headers: {
              'Content-Type': 'application/json',
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
            body: jsonEncode(
              updatedTask.toJson(
                userId: updatedTask.userId ?? UserSession.currentOrNull?.id,
              ),
            ),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        if (data['tarefa'] != null) {
          final serverUpdated = Task.fromJson(data['tarefa'] as Map<String, dynamic>);
          final idx = TaskSession.tasks.indexWhere((t) => t.id == serverUpdated.id);
          if (idx != -1) {
            TaskSession.tasks[idx] = serverUpdated;
          }
          return serverUpdated;
        }
      }
    } catch (_) {}

    final idx = TaskSession.tasks.indexWhere((t) => t.id == updatedTask.id);
    if (idx != -1) {
      TaskSession.tasks[idx] = updatedTask;
    }
    return updatedTask;
  }

  static Future<Task> alterarStatusTarefa(Task task, TaskStatus newStatus) async {
    final updated = task.copyWith(
      status: newStatus,
      completedAt: newStatus == TaskStatus.concluido
          ? (task.completedAt ?? Task.formatDate(DateTime.now()))
          : null,
      clearCompletedAt: newStatus != TaskStatus.concluido,
    );
    try {
      await http
          .put(
            Uri.parse('${ApiService.baseUrl}/api/tarefas/${task.id}/status'),
            headers: {
              'Content-Type': 'application/json',
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
            body: jsonEncode({'status': newStatus.backendKey}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}

    final idx = TaskSession.tasks.indexWhere((t) => t.id == task.id);
    if (idx != -1) {
      TaskSession.tasks[idx] = updated;
    }
    return updated;
  }

  static Future<bool> excluirTarefa(Task task) async {
    try {
      final response = await http
          .delete(
            Uri.parse('${ApiService.baseUrl}/api/tarefas/${task.id}'),
            headers: {
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        TaskSession.tasks.removeWhere((t) => t.id == task.id);
        return true;
      }
      if (response.statusCode == 403 || response.statusCode == 400) {
        return false;
      }
    } catch (_) {}

    TaskSession.tasks.removeWhere((t) => t.id == task.id);
    return true;
  }

  static Future<List<TaskLog>> buscarLogs(String tarefaId) async {
    final tid = int.tryParse(tarefaId);
    if (tid == null) return [];

    try {
      final response = await http
          .get(
            Uri.parse('${ApiService.baseUrl}/api/tarefas/$tid/logs'),
            headers: {
              'Content-Type': 'application/json',
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final list = (data['logs'] as List<dynamic>?)
                ?.map((e) => TaskLog.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [];
        return list;
      }
    } catch (_) {}
    return [];
  }
}

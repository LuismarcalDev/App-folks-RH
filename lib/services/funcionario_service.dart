import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/user_profile.dart';
import 'api_service.dart';

class FuncionarioService {
  static String? lastError;

  static String? _extractError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final msg = decoded['erro'] ?? decoded['mensagem'] ?? decoded['message'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return msg.toString().trim();
        }
      }
    } catch (_) {}
    return null;
  }

  /// Atualiza os dados pessoais do perfil no servidor
  static Future<UserProfile?> atualizarPerfil({
    required int userId,
    required String nome,
    required String email,
    String? telefone,
    String? funcaoNome,
    AvatarChoice? avatarChoice,
    String? bio,
  }) async {
    lastError = null;
    try {
      final response = await http
          .put(
            Uri.parse('${ApiService.baseUrl}/api/funcionarios/$userId/perfil'),
            headers: {
              'Content-Type': 'application/json',
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
            body: jsonEncode({
              'nome': nome.trim(),
              'email': email.trim(),
              if (telefone != null) 'telefone': telefone.trim(),
              if (funcaoNome != null) 'funcao_nome': funcaoNome.trim(),
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final userMap = (data['funcionario'] ?? data['usuario']) as Map<String, dynamic>?;
        if (userMap != null) {
          final updated = UserProfile.fromBackendJson(userMap).copyWith(
            avatarChoice: avatarChoice ?? UserSession.current.avatarChoice,
            bio: (bio != null && bio.trim().isNotEmpty) ? bio.trim() : null,
          );
          UserSession.setCurrent(updated);
          return updated;
        }
      }
      lastError = _extractError(response.body) ?? 'Não foi possível salvar os dados do perfil.';
    } catch (_) {
      lastError = 'Sem conexão com o servidor ao salvar perfil.';
    }
    return null;
  }

  /// Sincroniza os dados e permissões do usuário logado direto do servidor
  static Future<UserProfile?> sincronizarUsuarioAtual() async {
    final current = UserSession.currentOrNull;
    final currentId = current?.id;
    if (current == null || currentId == null || currentId <= 0) return null;

    try {
      final response = await http
          .get(
            Uri.parse('${ApiService.baseUrl}/api/funcionarios/$currentId'),
            headers: {
              'Content-Type': 'application/json',
              'x-user-id': currentId.toString(),
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final userMap = (data['funcionario'] ?? data['usuario']) as Map<String, dynamic>?;
        if (userMap != null) {
          final fresh = UserProfile.fromBackendJson(userMap).copyWith(
            avatarChoice: current.avatarChoice,
            bio: current.bio.isNotEmpty ? current.bio : null,
          );
          UserSession.setCurrent(fresh);
          return fresh;
        }
      }
    } catch (_) {}
    return null;
  }

  /// Lista todos os funcionários e permissões do MySQL
  static Future<List<UserProfile>> listarFuncionarios() async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiService.baseUrl}/api/funcionarios'),
            headers: {
              'Content-Type': 'application/json',
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final rawList = (data['funcionarios'] ?? data['usuarios']) as List<dynamic>? ?? [];
        final list = rawList
            .map((e) => UserProfile.fromBackendJson(e as Map<String, dynamic>))
            .toList();

        if (list.isNotEmpty) {
          UserSession.allUsers = list;
          final currentId = UserSession.currentOrNull?.id;
          if (currentId != null) {
            final match = list.where((u) => u.id == currentId);
            if (match.isNotEmpty) {
              UserSession.setCurrent(match.first);
            }
          }
          return list;
        }
      }
    } catch (_) {}
    return UserSession.allUsers;
  }

  /// Salva cargo e permissões de um funcionário no MySQL
  static Future<UserProfile?> salvarPermissoes({
    required int funcionarioId,
    required String tipo,
    required UserPermissions permissions,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse('${ApiService.baseUrl}/api/funcionarios/$funcionarioId/permissoes'),
            headers: {
              'Content-Type': 'application/json',
              if (UserSession.currentOrNull?.id != null)
                'x-user-id': UserSession.current.id.toString(),
            },
            body: jsonEncode({
              'tipo': tipo,
              'permissoes': permissions.toJson(),
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final userMap = (data['funcionario'] ?? data['usuario']) as Map<String, dynamic>;
        final updated = UserProfile.fromBackendJson(userMap);

        final idx = UserSession.allUsers.indexWhere((u) => u.id == funcionarioId);
        if (idx != -1) {
          UserSession.allUsers[idx] = updated;
        }
        if (UserSession.currentOrNull?.id == funcionarioId) {
          UserSession.setCurrent(updated);
        }
        return updated;
      }
      lastError = _extractError(response.body) ?? 'Não foi possível salvar as permissões.';
    } catch (_) {
      lastError = 'Sem conexão com o servidor ao salvar permissões.';
    }
    return null;
  }
}

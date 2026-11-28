import 'package:shelf/shelf.dart';
import '../models/usuario_model.dart';
import '../services/usuario_service.dart';
import '../utils/api_response.dart';

class FuncionarioController {
  final UsuarioService _usuarioService = UsuarioService();

  Future<Response> listar(Request request) async {
    try {
      final usuarios = await _usuarioService.listarTodos();
      return ApiResponse.ok({
        'funcionarios': usuarios.map((u) => u.toJson()).toList(),
        'usuarios': usuarios.map((u) => u.toJson()).toList(),
      });
    } catch (e) {
      return ApiResponse.serverError('Erro ao listar funcionários: $e');
    }
  }

  Future<Response> buscarPorId(Request request, String id) async {
    try {
      final usuarioId = int.parse(id);
      final usuario = await _usuarioService.buscarPorId(usuarioId);
      if (usuario == null) {
        return ApiResponse.notFound('Funcionário não encontrado.');
      }
      return ApiResponse.ok({
        'funcionario': usuario.toJson(),
        'usuario': usuario.toJson(),
      });
    } catch (e) {
      return ApiResponse.serverError('Erro ao buscar funcionário: $e');
    }
  }

  Future<Response> atualizarPermissoes(Request request, String id) async {
    try {
      final usuarioId = int.parse(id);
      final actorId = int.tryParse(request.headers['x-user-id'] ?? '');
      if (actorId != null) {
        final actor = await _usuarioService.buscarPorId(actorId);
        if (actor != null &&
            !actor.permissoes.funcionarios &&
            actor.tipo.toLowerCase() != 'admin') {
          return ApiResponse.forbidden(
            'Acesso negado: apenas administradores podem alterar permissões.',
          );
        }
      }

      final body = await ApiResponse.readJsonBody(request);
      if (body.isEmpty) {
        return ApiResponse.badRequest('O corpo da requisição não pode estar vazio.');
      }

      final novoTipo = body['tipo']?.toString().toLowerCase().trim();
      final permMap = body['permissoes'] is Map<String, dynamic>
          ? body['permissoes'] as Map<String, dynamic>
          : body;

      final permissoes = PermissoesUsuario.fromJson(
        permMap,
        fallbackTipo: novoTipo ?? 'assistente',
      );

      // Impede que o administrador remova o próprio acesso administrativo
      if (actorId != null && actorId == usuarioId) {
        if (!permissoes.funcionarios || (novoTipo != null && novoTipo != 'admin')) {
          return ApiResponse.badRequest(
            'Você não pode remover seu próprio acesso de administrador.',
          );
        }
      }

      final atualizado = await _usuarioService.atualizarPermissoes(
        usuarioId,
        tipo: novoTipo,
        permissoes: permissoes,
      );

      if (atualizado == null) {
        return ApiResponse.notFound('Funcionário não encontrado.');
      }

      return ApiResponse.ok({
        'mensagem': 'Permissões atualizadas com sucesso!',
        'funcionario': atualizado.toJson(),
        'usuario': atualizado.toJson(),
      });
    } catch (e) {
      return ApiResponse.serverError('Erro ao atualizar permissões: $e');
    }
  }

  Future<Response> atualizarPerfil(Request request, String id) async {
    try {
      final usuarioId = int.parse(id);
      final actorId = int.tryParse(request.headers['x-user-id'] ?? '');
      bool isAdmin = false;

      if (actorId != null) {
        final actor = await _usuarioService.buscarPorId(actorId);
        isAdmin = actor != null &&
            (actor.tipo.toLowerCase() == 'admin' || actor.permissoes.funcionarios);
        if (actorId != usuarioId && !isAdmin) {
          return ApiResponse.forbidden(
            'Você só pode editar os dados do seu próprio perfil.',
          );
        }
      }

      final body = await ApiResponse.readJsonBody(request);
      if (body.isEmpty) {
        return ApiResponse.badRequest('O corpo da requisição não pode estar vazio.');
      }

      final nome = (body['nome'] ?? body['name'] ?? '').toString();
      final email = (body['email'] ?? '').toString();
      final telefone = (body['telefone'] ?? body['phone'])?.toString();
      final funcaoNome = isAdmin ? (body['funcao_nome'] ?? body['role'])?.toString() : null;

      final atualizado = await _usuarioService.atualizarPerfil(
        usuarioId,
        nome: nome,
        email: email,
        telefone: telefone,
        funcaoNome: funcaoNome,
      );

      if (atualizado == null) {
        return ApiResponse.notFound('Usuário não encontrado.');
      }

      return ApiResponse.ok({
        'mensagem': 'Perfil atualizado com sucesso!',
        'funcionario': atualizado.toJson(),
        'usuario': atualizado.toJson(),
      });
    } on ArgumentError catch (e) {
      return ApiResponse.badRequest(e.message.toString());
    } catch (e) {
      return ApiResponse.serverError('Erro ao atualizar perfil: $e');
    }
  }
}

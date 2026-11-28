import 'dart:convert';
import '../services/session_storage.dart';
import 'permissao.dart';

export 'cliente.dart';
export 'job_function.dart';
export 'notificacao.dart';
export 'permissao.dart';
export 'task.dart';

enum AvatarChoice {
  person('Usuário Profissional'),
  initials('Iniciais'),
  badge('Crachá Corporativo'),
  admin('Gestor RH');

  const AvatarChoice(this.label);
  final String label;
}

class UserProfile {
  final int? id;
  final String name;
  final String email;
  final String tipo;
  final String role;
  final String department;
  final String phone;
  final String bio;
  final AvatarChoice avatarChoice;
  final UserPermissions permissions;

  const UserProfile({
    this.id,
    required this.name,
    required this.email,
    this.tipo = 'assistente',
    required this.role,
    required this.department,
    required this.phone,
    this.bio = '',
    this.avatarChoice = AvatarChoice.person,
    this.permissions = const UserPermissions(),
  });

  bool get isAdmin => tipo.toLowerCase() == 'admin' || permissions.funcionarios;

  static String roleLabelForTipo(String tipo) {
    switch (tipo.toLowerCase().trim()) {
      case 'admin':
        return 'Administrador do Sistema';
      case 'gestor':
        return 'Gestor de Recursos Humanos';
      case 'analista':
        return 'Analista de Recursos Humanos';
      case 'assistente':
        return 'Assistente de Recursos Humanos';
      case 'auxiliar':
      default:
        return 'Auxiliar de Recursos Humanos';
    }
  }

  static String departmentForTipo(String tipo) {
    switch (tipo.toLowerCase().trim()) {
      case 'admin':
        return 'Folks RH - Diretoria & Tecnologia';
      case 'gestor':
        return 'Folks RH - Gestão & Operações';
      default:
        return 'Folks RH - Recrutamento & Seleção';
    }
  }

  factory UserProfile.fromBackendJson(Map<String, dynamic> json) {
    final tipo = (json['tipo']?.toString().toLowerCase() ?? 'assistente').trim();
    final funcaoNome = json['funcao_nome']?.toString().trim();
    final permMap = json['permissoes'] is Map<String, dynamic>
        ? json['permissoes'] as Map<String, dynamic>
        : <String, dynamic>{};
    final perms = UserPermissions.fromJson(permMap, fallbackTipo: tipo);

    return UserProfile(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? ''),
      name: json['nome']?.toString() ?? 'Funcionário Folks',
      email: json['email']?.toString() ?? '',
      tipo: tipo,
      role: (funcaoNome != null && funcaoNome.isNotEmpty) ? funcaoNome : roleLabelForTipo(tipo),
      department: departmentForTipo(tipo),
      phone: json['telefone']?.toString() ?? '(11) 98765-4321',
      bio: perms.funcionarios
          ? 'Acesso administrativo ao painel da Folks RH, gestão de permissões e configurações.'
          : 'Colaborador ativo no sistema Folks RH.',
      avatarChoice: perms.funcionarios ? AvatarChoice.admin : AvatarChoice.person,
      permissions: perms,
    );
  }

  String get initials {
    final clean = name.split('(').first.trim().replaceAll('-', ' ');
    final parts = clean.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'RH';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : parts[0].length).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Map<String, dynamic> toStorageJson() => {
        'id': id,
        'name': name,
        'email': email,
        'tipo': tipo,
        'role': role,
        'department': department,
        'phone': phone,
        'bio': bio,
        'avatarChoice': avatarChoice.name,
        'permissions': permissions.toJson(),
      };

  factory UserProfile.fromStorageJson(Map<String, dynamic> json) {
    final tipo = (json['tipo']?.toString().toLowerCase() ?? 'assistente').trim();
    final avatarName = json['avatarChoice']?.toString();
    final avatar = AvatarChoice.values.firstWhere(
      (a) => a.name == avatarName,
      orElse: () => AvatarChoice.person,
    );
    final permMap = json['permissions'] is Map<String, dynamic>
        ? json['permissions'] as Map<String, dynamic>
        : <String, dynamic>{};

    return UserProfile(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? ''),
      name: json['name']?.toString() ?? 'Funcionário Folks',
      email: json['email']?.toString() ?? '',
      tipo: tipo,
      role: json['role']?.toString() ?? roleLabelForTipo(tipo),
      department: json['department']?.toString() ?? departmentForTipo(tipo),
      phone: json['phone']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      avatarChoice: avatar,
      permissions: UserPermissions.fromJson(permMap, fallbackTipo: tipo),
    );
  }

  UserProfile copyWith({
    int? id,
    String? name,
    String? email,
    String? tipo,
    String? role,
    String? department,
    String? phone,
    String? bio,
    AvatarChoice? avatarChoice,
    UserPermissions? permissions,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      tipo: tipo ?? this.tipo,
      role: role ?? this.role,
      department: department ?? this.department,
      phone: phone ?? this.phone,
      bio: bio ?? this.bio,
      avatarChoice: avatarChoice ?? this.avatarChoice,
      permissions: permissions ?? this.permissions,
    );
  }
}

/// Sessão do funcionário logado — persistida localmente até logout explícito
class UserSession {
  static const String _storageKey = 'folks_logged_user_v1';
  static UserProfile? _current;

  static UserProfile? get currentOrNull => _current;

  static UserProfile get current {
    if (_current != null) return _current!;
    // Sessão padrão transitória caso ainda não autenticado
    return const UserProfile(
      id: 0,
      name: 'Não conectado',
      email: '',
      tipo: 'assistente',
      role: 'Visitante',
      department: 'Folks RH',
      phone: '',
      permissions: UserPermissions(
        clientes: false,
        tarefas: false,
        notificacoes: false,
        funcionarios: false,
        criarTarefas: false,
        editarTarefas: false,
        excluirTarefas: false,
        alterarStatus: false,
        verDesempenho: false,
      ),
    );
  }

  static set current(UserProfile profile) => setCurrent(profile);

  static bool get isLoggedIn => _current != null;

  static List<UserProfile> allUsers = [];

  /// Restaura a sessão salva no dispositivo ao abrir o app
  static Future<void> restoreSession() async {
    try {
      final raw = await SessionStorage.read(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final profile = UserProfile.fromStorageJson(decoded);
        _current = profile;
        _syncAllUsers(profile);
      }
    } catch (_) {
      // Ignora cache corrompido e mantém deslogado
    }
  }

  static void _syncAllUsers(UserProfile profile) {
    final idx = allUsers.indexWhere(
      (u) =>
          (profile.id != null && u.id == profile.id) ||
          u.email.toLowerCase() == profile.email.toLowerCase(),
    );
    if (idx != -1) {
      allUsers[idx] = profile;
    } else {
      allUsers.add(profile);
    }
  }

  static Future<void> _persistProfile(UserProfile profile) async {
    await SessionStorage.write(_storageKey, jsonEncode(profile.toStorageJson()));
  }

  static void setCurrent(UserProfile profile) {
    _current = profile;
    _syncAllUsers(profile);
    _persistProfile(profile);
  }

  static Future<void> logout() async {
    _current = null;
    await SessionStorage.delete(_storageKey);
  }
}

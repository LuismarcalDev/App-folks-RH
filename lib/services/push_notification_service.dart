import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/user_profile.dart';
import 'notificacao_service.dart';
import 'session_storage.dart';

/// Serviço de notificações nativas Android (barra superior com som e banner)
/// conectado em tempo real à API `/api/notificacoes` via polling leve.
class PushNotificationService {
  static const MethodChannel _channel = MethodChannel('com.folksrh/notifications');

  static Timer? _timer;
  static int? _lastSeenId;
  static int? _trackedUserId;
  static bool _isChecking = false;
  static ValueChanged<int>? _onUnreadCountChanged;

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String _storageKeyForUser(int userId) => 'folks_last_notif_id_$userId';

  /// Solicita permissão no Android 13+ e inicia o monitoramento periódico
  static Future<void> iniciar({
    ValueChanged<int>? onUnreadCountChanged,
  }) async {
    _onUnreadCountChanged = onUnreadCountChanged;
    final user = UserSession.currentOrNull;
    if (user == null || user.id == null || user.id! <= 0) return;
    if (!user.permissions.notificacoes && !user.isAdmin) return;

    if (_isAndroid) {
      try {
        await _channel.invokeMethod('requestPermission');
      } catch (_) {}
    }

    if (_trackedUserId != user.id) {
      _trackedUserId = user.id;
      final saved = await SessionStorage.read(_storageKeyForUser(user.id!));
      _lastSeenId = saved != null ? int.tryParse(saved) : null;
    }

    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => verificarAgora(),
    );

    // Primeira verificação imediata para sincronizar baseline e badge
    await verificarAgora(primeiraCarga: _lastSeenId == null);
  }

  /// Para o monitoramento (ao sair da conta ou destruir tela)
  static void parar() {
    _timer?.cancel();
    _timer = null;
    _onUnreadCountChanged = null;
  }

  /// Verifica na API se há notificações novas e dispara alerta nativo no Android
  static Future<void> verificarAgora({bool primeiraCarga = false}) async {
    if (_isChecking) return;
    final user = UserSession.currentOrNull;
    final userId = user?.id;
    if (user == null || userId == null || userId <= 0) return;
    if (!user.permissions.notificacoes && !user.isAdmin) return;

    _isChecking = true;
    try {
      final lista = await NotificacaoService.listarNotificacoes();
      final naoLidas = lista.where((n) => !n.lida).length;
      _onUnreadCountChanged?.call(naoLidas);

      final comId = lista.where((n) => n.id != null).toList();
      if (comId.isEmpty) {
        if (_lastSeenId == null) {
          _lastSeenId = 0;
          await SessionStorage.write(_storageKeyForUser(userId), '0');
        }
        return;
      }

      final maxId = comId.map((n) => n.id!).reduce((a, b) => a > b ? a : b);

      // Na primeira carga do usuário sem histórico salvo, grava o maior ID atual
      // para evitar disparar alertas antigos acumulados.
      if (primeiraCarga && _lastSeenId == null) {
        _lastSeenId = maxId;
        await SessionStorage.write(_storageKeyForUser(userId), '$maxId');
        return;
      }

      final baseline = _lastSeenId ?? 0;
      final novas = comId
          .where((n) => !n.lida && n.id! > baseline)
          .toList()
        ..sort((a, b) => a.id!.compareTo(b.id!));

      if (novas.isNotEmpty) {
        for (final notif in novas) {
          await exibirNotificacaoLocal(
            id: notif.id!,
            titulo: notif.titulo,
            mensagem: notif.mensagem,
          );
        }
      }

      if (maxId > baseline) {
        _lastSeenId = maxId;
        await SessionStorage.write(_storageKeyForUser(userId), '$maxId');
      }
    } catch (_) {
      // Silencioso em caso de queda momentânea de rede
    } finally {
      _isChecking = false;
    }
  }

  /// Dispara uma notificação nativa na barra do Android
  static Future<void> exibirNotificacaoLocal({
    required int id,
    required String titulo,
    required String mensagem,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('showNotification', {
        'id': id,
        'title': titulo,
        'body': mensagem,
      });
    } catch (_) {}
  }
}

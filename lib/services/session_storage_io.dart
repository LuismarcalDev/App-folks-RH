import 'dart:io';

/// Armazenamento persistente local para Android, iOS e Desktop.
/// No Android, salva no diretório interno `files/` do app (persiste ao fechar
/// o app e sobrevive à limpeza de cache).
class SessionStorage {
  static File _resolveFile(String key) {
    final safeKey = key.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (Platform.isAndroid || Platform.isIOS) {
      // Directory.systemTemp aponta para <app_dir>/cache; usar <app_dir>/files
      final filesDir = Directory('${Directory.systemTemp.parent.path}/files');
      if (!filesDir.existsSync()) {
        filesDir.createSync(recursive: true);
      }
      return File('${filesDir.path}/$safeKey.json');
    }

    final baseDir = Platform.environment['LOCALAPPDATA'] ??
        Platform.environment['HOME'] ??
        Directory.systemTemp.path;
    final appDir = Directory('$baseDir${Platform.pathSeparator}folks_rh');
    if (!appDir.existsSync()) {
      appDir.createSync(recursive: true);
    }
    return File('${appDir.path}${Platform.pathSeparator}$safeKey.json');
  }

  static Future<String?> read(String key) async {
    try {
      final file = _resolveFile(key);
      if (await file.exists()) {
        return await file.readAsString();
      }
    } catch (_) {}
    return null;
  }

  static Future<void> write(String key, String value) async {
    try {
      final file = _resolveFile(key);
      await file.writeAsString(value, flush: true);
    } catch (_) {}
  }

  static Future<void> delete(String key) async {
    try {
      final file = _resolveFile(key);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}

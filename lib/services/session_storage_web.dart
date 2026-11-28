import 'dart:js_interop';

@JS('localStorage.getItem')
external JSString? _lsGetItem(JSString key);

@JS('localStorage.setItem')
external void _lsSetItem(JSString key, JSString value);

@JS('localStorage.removeItem')
external void _lsRemoveItem(JSString key);

/// Armazenamento persistente local para Web (Chrome/Safari) via localStorage.
class SessionStorage {
  static Future<String?> read(String key) async {
    try {
      return _lsGetItem(key.toJS)?.toDart;
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String key, String value) async {
    try {
      _lsSetItem(key.toJS, value.toJS);
    } catch (_) {}
  }

  static Future<void> delete(String key) async {
    try {
      _lsRemoveItem(key.toJS);
    } catch (_) {}
  }
}

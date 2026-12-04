/// Tracks screens that hand control to another activity (camera, document
/// scanner, file picker, share sheet). While one is active, going to the
/// background must not lock the vault.
class LockGuard {
  LockGuard._();

  static int _depth = 0;

  static bool get externalActivityInProgress => _depth > 0;

  static Future<T> runExternal<T>(Future<T> Function() action) async {
    _depth++;
    try {
      return await action();
    } finally {
      _depth--;
    }
  }
}

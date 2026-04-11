import 'package:local_auth/local_auth.dart';

/// Wraps local_auth to provide biometric / device-credential authentication.
///
/// The app calls [authenticate] on launch and after being backgrounded for
/// more than [lockAfterSeconds]. The result is cached so the UI can react
/// without re-prompting mid-session.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  final _auth = LocalAuthentication();

  /// True once the user has authenticated in the current session.
  bool _authenticated = false;
  bool get isAuthenticated => _authenticated;

  /// Wall-clock time of the last successful authentication.
  DateTime? _lastAuthTime;

  /// Seconds of background time before the app re-locks.
  static const lockAfterSeconds = 60;

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Returns true if biometrics or device credentials are enrolled.
  Future<bool> isBiometricAvailable() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final isSupported = await _auth.isDeviceSupported();
      return canCheck && isSupported;
    } catch (_) {
      return false;
    }
  }

  /// Returns the types of biometrics available (e.g. FaceID, fingerprint).
  Future<List<BiometricType>> availableBiometrics() async {
    try {
      return await _auth.getAvailableBiometrics();
    } catch (_) {
      return [];
    }
  }

  /// Prompts the user to authenticate. Returns true on success.
  ///
  /// When [force] is true, re-authenticates even if already authenticated.
  Future<bool> authenticate({bool force = false}) async {
    if (!force && _authenticated) return true;

    final available = await isBiometricAvailable();
    if (!available) {
      // No biometrics enrolled — treat as unlocked (graceful fallback).
      _authenticated = true;
      _lastAuthTime = DateTime.now();
      return true;
    }

    try {
      final success = await _auth.authenticate(
        localizedReason: 'Unlock Expense Tracker',
        options: const AuthenticationOptions(
          biometricOnly: false, // allow PIN/passcode fallback
          stickyAuth: true,
        ),
      );
      if (success) {
        _authenticated = true;
        _lastAuthTime = DateTime.now();
      }
      return success;
    } catch (_) {
      return false;
    }
  }

  /// Call when the app returns to the foreground. Re-locks if idle too long.
  Future<bool> authenticateIfNeeded() async {
    if (!_authenticated) return authenticate();

    final last = _lastAuthTime;
    if (last == null) return authenticate();

    final elapsed = DateTime.now().difference(last).inSeconds;
    if (elapsed >= lockAfterSeconds) {
      _authenticated = false;
      return authenticate();
    }
    return true;
  }

  /// Manually lock the app (e.g. from a settings toggle).
  void lock() {
    _authenticated = false;
    _lastAuthTime = null;
  }
}

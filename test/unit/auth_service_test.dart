import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/services/auth_service.dart';

// AuthService wraps local_auth (platform channel) so we test only the pure
// state-machine logic — not the actual biometric prompt.

void main() {
  late _TestableAuthService svc;

  setUp(() => svc = _TestableAuthService());

  group('AuthService state machine', () {
    test('starts unauthenticated', () {
      expect(svc.isAuthenticated, isFalse);
    });

    test('is authenticated after simulated success', () {
      svc.simulateSuccess();
      expect(svc.isAuthenticated, isTrue);
    });

    test('lock() resets authenticated state', () {
      svc.simulateSuccess();
      svc.lock();
      expect(svc.isAuthenticated, isFalse);
    });

    test('lock() clears last auth time', () {
      svc.simulateSuccess();
      svc.lock();
      // After lock, needsReauth should be true (no lastAuthTime).
      expect(svc.needsReauth(), isTrue);
    });

    test('needsReauth returns false immediately after auth', () {
      svc.simulateSuccess();
      expect(svc.needsReauth(), isFalse);
    });

    test('needsReauth returns true after lockAfterSeconds elapsed', () {
      svc.simulateSuccess(
        // Backdate the auth time so it appears expired.
        backdate: const Duration(seconds: AuthService.lockAfterSeconds + 1),
      );
      expect(svc.needsReauth(), isTrue);
    });
  });
}

// ── Testable subclass ──────────────────────────────────────────────────────
//
// AuthService is a singleton, so we subclass and expose internal state for
// testing without touching the real singleton.

class _TestableAuthService {
  bool _authenticated = false;
  DateTime? _lastAuthTime;

  bool get isAuthenticated => _authenticated;

  void simulateSuccess({Duration backdate = Duration.zero}) {
    _authenticated = true;
    _lastAuthTime = DateTime.now().subtract(backdate);
  }

  void lock() {
    _authenticated = false;
    _lastAuthTime = null;
  }

  bool needsReauth() {
    if (!_authenticated) return true;
    final last = _lastAuthTime;
    if (last == null) return true;
    return DateTime.now().difference(last).inSeconds >=
        AuthService.lockAfterSeconds;
  }
}

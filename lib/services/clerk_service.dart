import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

const _kSessionToken = 'clerk_session_token';
const _kTokenExpiry = 'clerk_token_expiry';

/// Result returned from [ClerkService.signIn] and [ClerkService.signUp].
sealed class ClerkResult {}

class ClerkSuccess extends ClerkResult {
  final String sessionToken;
  ClerkSuccess(this.sessionToken);
}

/// Sign-up created but the user must verify their email with a one-time code.
class ClerkNeedsVerification extends ClerkResult {
  final String signUpId;
  ClerkNeedsVerification(this.signUpId);
}

class ClerkError extends ClerkResult {
  final String message;
  ClerkError(this.message);
}

/// Authenticates users against Clerk's Frontend API.
///
/// Flow (sign-in):   email + password → session JWT
/// Flow (sign-up):   email + password → OTP sent → verify code → session JWT
///
/// The session JWT is stored in [flutter_secure_storage] and attached
/// to every backend request by [ApiClient].
class ClerkService {
  ClerkService._();
  static final instance = ClerkService._();

  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  // ── Sign in ───────────────────────────────────────────────────────────────

  Future<ClerkResult> signIn(String email, String password) async {
    try {
      final resp = await _post('/v1/client/sign_ins', {
        'identifier': email,
        'password': password,
        'strategy': 'password',
      });

      final status = _dig(resp, ['response', 'status']) as String?;
      if (status == 'complete') {
        final jwt = _extractJwt(resp);
        if (jwt != null) {
          await _storeToken(jwt);
          return ClerkSuccess(jwt);
        }
      }

      final errors = _firstError(resp);
      return ClerkError(errors ?? 'Sign in failed. Check your email and password.');
    } catch (e) {
      return ClerkError('Network error. Please try again.');
    }
  }

  // ── Sign up ───────────────────────────────────────────────────────────────

  Future<ClerkResult> signUp(String email, String password) async {
    try {
      final resp = await _post('/v1/client/sign_ups', {
        'email_address': email,
        'password': password,
      });

      final status = _dig(resp, ['response', 'status']) as String?;

      // Already complete (e.g. no email verification required in dev mode).
      if (status == 'complete') {
        final jwt = _extractJwt(resp);
        if (jwt != null) {
          await _storeToken(jwt);
          return ClerkSuccess(jwt);
        }
      }

      // Clerk requires email verification.
      if (status == 'missing_requirements') {
        final id = _dig(resp, ['response', 'id']) as String?;
        if (id != null) {
          // Trigger the email verification code.
          await _post(
            '/v1/client/sign_ups/$id/prepare_verification',
            {'strategy': 'email_code'},
          );
          return ClerkNeedsVerification(id);
        }
      }

      final errors = _firstError(resp);
      return ClerkError(errors ?? 'Sign up failed. Please try again.');
    } catch (e) {
      return ClerkError('Network error. Please try again.');
    }
  }

  /// Verifies the OTP code sent to the user's email during sign-up.
  Future<ClerkResult> verifyEmail(String signUpId, String code) async {
    try {
      final resp = await _post(
        '/v1/client/sign_ups/$signUpId/attempt_verification',
        {'strategy': 'email_code', 'code': code},
      );

      final status = _dig(resp, ['response', 'status']) as String?;
      if (status == 'complete') {
        final jwt = _extractJwt(resp);
        if (jwt != null) {
          await _storeToken(jwt);
          return ClerkSuccess(jwt);
        }
      }

      final errors = _firstError(resp);
      return ClerkError(errors ?? 'Invalid code. Please try again.');
    } catch (e) {
      return ClerkError('Network error. Please try again.');
    }
  }

  // ── Sign out ──────────────────────────────────────────────────────────────

  Future<void> signOut() async {
    await _storage.delete(key: _kSessionToken);
    await _storage.delete(key: _kTokenExpiry);
  }

  // ── Token access ──────────────────────────────────────────────────────────

  /// Returns the stored session token if still valid, null otherwise.
  Future<String?> getAccessToken() async {
    final token = await _storage.read(key: _kSessionToken);
    if (token == null) return null;
    final expiryStr = await _storage.read(key: _kTokenExpiry);
    if (expiryStr != null) {
      final expiry = DateTime.tryParse(expiryStr);
      if (expiry != null && expiry.isBefore(DateTime.now())) {
        // Token expired — clear and force re-login.
        await signOut();
        return null;
      }
    }
    return token;
  }

  Future<bool> get isLoggedIn async =>
      (await getAccessToken()) != null;

  // ── Private helpers ───────────────────────────────────────────────────────

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse('${ClerkConfig.frontendApiUrl}$path');
    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${ClerkConfig.publishableKey}',
      },
      body: jsonEncode(body),
    );
    return jsonDecode(resp.body) as Map<String, dynamic>;
  }

  Future<void> _storeToken(String jwt) async {
    await _storage.write(key: _kSessionToken, value: jwt);
    // Decode expiry from JWT payload (no signature verification needed here).
    final expiry = _expFromJwt(jwt);
    if (expiry != null) {
      await _storage.write(key: _kTokenExpiry, value: expiry.toIso8601String());
    }
  }

  /// Walks the response tree to find the JWT.
  /// Clerk returns it at response.client.sessions[0].last_active_token.jwt
  static String? _extractJwt(Map<String, dynamic> resp) {
    try {
      final sessions = (_dig(resp, ['response', 'client', 'sessions']) as List?)
          ?.cast<Map<String, dynamic>>();
      if (sessions == null || sessions.isEmpty) return null;
      return sessions.first['last_active_token']?['jwt'] as String?;
    } catch (_) {
      return null;
    }
  }

  static dynamic _dig(Map<String, dynamic> map, List<String> keys) {
    dynamic current = map;
    for (final k in keys) {
      if (current is Map<String, dynamic>) {
        current = current[k];
      } else {
        return null;
      }
    }
    return current;
  }

  static String? _firstError(Map<String, dynamic> resp) {
    try {
      final errors = resp['errors'] as List?;
      if (errors != null && errors.isNotEmpty) {
        final e = errors.first as Map<String, dynamic>;
        return e['long_message'] as String? ?? e['message'] as String?;
      }
    } catch (_) {}
    return null;
  }

  static DateTime? _expFromJwt(String jwt) {
    try {
      final parts = jwt.split('.');
      if (parts.length != 3) return null;
      final padded = parts[1].padRight((parts[1].length + 3) ~/ 4 * 4, '=');
      final payload =
          jsonDecode(utf8.decode(base64Url.decode(padded))) as Map<String, dynamic>;
      final exp = payload['exp'] as int?;
      if (exp == null) return null;
      return DateTime.fromMillisecondsSinceEpoch(exp * 1000, isUtc: true);
    } catch (_) {
      return null;
    }
  }
}

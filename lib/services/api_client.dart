import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';
import 'clerk_service.dart';

/// Lightweight HTTP client that attaches the Clerk access token to every
/// request and returns decoded JSON bodies.
///
/// Throws [ApiException] on non-2xx responses.
class ApiClient {
  ApiClient._();
  static final instance = ApiClient._();

  final _client = http.Client();

  // ── Core request helpers ──────────────────────────────────────────────────

  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    var uri = Uri.parse('${ClerkConfig.backendUrl}$path');
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: query);
    }
    final resp = await _client.get(uri, headers: await _headers());
    return _decode(resp);
  }

  Future<dynamic> post(String path, {Object? body}) async {
    final uri = Uri.parse('${ClerkConfig.backendUrl}$path');
    final resp = await _client.post(uri,
        headers: await _headers(), body: body != null ? jsonEncode(body) : null);
    return _decode(resp);
  }

  Future<dynamic> put(String path, {Object? body}) async {
    final uri = Uri.parse('${ClerkConfig.backendUrl}$path');
    final resp = await _client.put(uri,
        headers: await _headers(), body: body != null ? jsonEncode(body) : null);
    return _decode(resp);
  }

  Future<dynamic> delete(String path) async {
    final uri = Uri.parse('${ClerkConfig.backendUrl}$path');
    final resp = await _client.delete(uri, headers: await _headers());
    return _decode(resp);
  }

  // ── Private ───────────────────────────────────────────────────────────────

  Future<Map<String, String>> _headers() async {
    final token = await ClerkService.instance.getAccessToken();
    return {
      HttpHeaders.contentTypeHeader: 'application/json',
      if (token != null) HttpHeaders.authorizationHeader: 'Bearer $token',
    };
  }

  dynamic _decode(http.Response resp) {
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      if (resp.body.isEmpty) return null;
      return jsonDecode(resp.body);
    }
    String? message;
    try {
      final body = jsonDecode(resp.body) as Map<String, dynamic>;
      message = body['error'] as String?;
    } catch (_) {}
    throw ApiException(resp.statusCode, message ?? resp.reasonPhrase ?? 'error');
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  const ApiException(this.statusCode, this.message);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

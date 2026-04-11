import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../database/isar_service.dart';
import '../models/category.dart';
import '../models/expense.dart';
import '../models/tag.dart';
import 'api_client.dart';
import 'clerk_service.dart';

const _kLastSyncedAt = 'last_synced_at';

/// Bidirectional sync between Isar (local) and the Cloudflare Worker (server).
///
/// Strategy:
///   1. Upsert the user profile on first sync.
///   2. Push local-only records (serverId starts with "local_") to the server.
///      Replace the local_ serverId with the server-assigned UUID after push.
///   3. Pull all server changes since [_kLastSyncedAt].
///   4. Merge server records into Isar (upsert by serverId).
///   5. Store the server_time returned by the sync endpoint as the new watermark.
class SyncService {
  SyncService._();
  static final instance = SyncService._();

  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  // ── Public entry point ────────────────────────────────────────────────────

  /// Runs a full sync cycle. Safe to call repeatedly; no-ops when offline.
  /// Returns true if the cycle completed without errors.
  Future<bool> sync() async {
    if (!await ClerkService.instance.isLoggedIn) return false;

    try {
      await _upsertUser();
      await _pushLocalCategories();
      await _pushLocalTags();
      await _pushLocalExpenses();
      await _pullChanges();
      return true;
    } on ApiException {
      return false;
    } catch (_) {
      return false;
    }
  }

  // ── Step 1: ensure user row exists on server ──────────────────────────────

  Future<void> _upsertUser() async {
    await ApiClient.instance.post('/api/users/me', body: {});
  }

  // ── Step 2a: push local categories ───────────────────────────────────────

  Future<void> _pushLocalCategories() async {
    final all = await IsarService.instance.getCategories();
    final local = all.where((c) => c.serverId.startsWith('local_')).toList();
    for (final cat in local) {
      if (cat.softDeleted) continue; // never push tombstones that were never synced
      final resp = await ApiClient.instance.post('/api/categories', body: {
        'name': cat.name,
        'emoji': cat.emoji,
      });
      final data = (resp as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      cat.serverId = data['id'] as String;
      await IsarService.instance.saveCategory(cat);
    }
  }

  // ── Step 2b: push local tags ──────────────────────────────────────────────

  Future<void> _pushLocalTags() async {
    final all = await IsarService.instance.getTags();
    final local = all.where((t) => t.serverId.startsWith('local_')).toList();
    for (final tag in local) {
      if (tag.softDeleted) continue;
      final resp = await ApiClient.instance.post('/api/tags', body: {
        'name': tag.name,
      });
      final data = (resp as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      tag.serverId = data['id'] as String;
      await IsarService.instance.saveTag(tag);
    }
  }

  // ── Step 2c: push local expenses ─────────────────────────────────────────

  Future<void> _pushLocalExpenses() async {
    final all = await IsarService.instance.getExpenses();
    final local = all.where((e) => e.serverId.startsWith('local_')).toList();
    for (final exp in local) {
      if (exp.softDeleted) continue;
      final resp = await ApiClient.instance.post('/api/expenses', body: {
        'amount_cents': exp.amountCents,
        'currency': exp.currency,
        if (exp.categoryServerId != null) 'category_id': exp.categoryServerId,
        'description': exp.description,
        'date': exp.date.toIso8601String().substring(0, 10),
        'tag_ids': exp.tagServerIds,
      });
      final data = (resp as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      exp.serverId = data['id'] as String;
      await IsarService.instance.saveExpense(exp);
    }
  }

  // ── Step 3: pull server changes ───────────────────────────────────────────

  Future<void> _pullChanges() async {
    final lastSynced = await _storage.read(key: _kLastSyncedAt) ?? '1970-01-01T00:00:00Z';
    final resp = await ApiClient.instance.post('/api/sync', body: {
      'last_synced_at': lastSynced,
    });
    final data = (resp as Map<String, dynamic>)['data'] as Map<String, dynamic>;

    await _mergeCategories(data['categories'] as List<dynamic>);
    await _mergeTags(data['tags'] as List<dynamic>);
    await _mergeExpenses(data['expenses'] as List<dynamic>);

    // Store the server's clock as the next watermark.
    final serverTime = data['server_time'] as String;
    await _storage.write(key: _kLastSyncedAt, value: serverTime);
  }

  // ── Merge helpers ─────────────────────────────────────────────────────────

  Future<void> _mergeCategories(List<dynamic> serverList) async {
    final existing = await IsarService.instance.getCategories();
    final byServerId = {for (final c in existing) c.serverId: c};

    for (final raw in serverList) {
      final s = raw as Map<String, dynamic>;
      final serverId = s['id'] as String;
      final serverUpdated = DateTime.parse(s['updated_at'] as String);

      final local = byServerId[serverId];
      if (local != null) {
        // Keep the newer version.
        if (serverUpdated.isAfter(local.updatedAt)) {
          local
            ..name = s['name'] as String
            ..emoji = s['emoji'] as String
            ..softDeleted = (s['soft_deleted'] as bool?) ?? false
            ..updatedAt = serverUpdated;
          await IsarService.instance.saveCategory(local);
        }
      } else {
        final cat = Category()
          ..serverId = serverId
          ..userId = s['user_id'] as String
          ..name = s['name'] as String
          ..emoji = s['emoji'] as String
          ..softDeleted = (s['soft_deleted'] as bool?) ?? false
          ..updatedAt = serverUpdated;
        await IsarService.instance.saveCategory(cat);
      }
    }
  }

  Future<void> _mergeTags(List<dynamic> serverList) async {
    final existing = await IsarService.instance.getTags();
    final byServerId = {for (final t in existing) t.serverId: t};

    for (final raw in serverList) {
      final s = raw as Map<String, dynamic>;
      final serverId = s['id'] as String;
      final serverUpdated = DateTime.parse(s['updated_at'] as String);

      final local = byServerId[serverId];
      if (local != null) {
        if (serverUpdated.isAfter(local.updatedAt)) {
          local
            ..name = s['name'] as String
            ..softDeleted = (s['soft_deleted'] as bool?) ?? false
            ..updatedAt = serverUpdated;
          await IsarService.instance.saveTag(local);
        }
      } else {
        final tag = Tag()
          ..serverId = serverId
          ..userId = s['user_id'] as String
          ..name = s['name'] as String
          ..softDeleted = (s['soft_deleted'] as bool?) ?? false
          ..updatedAt = serverUpdated;
        await IsarService.instance.saveTag(tag);
      }
    }
  }

  Future<void> _mergeExpenses(List<dynamic> serverList) async {
    final existing = await IsarService.instance.getExpenses();
    final byServerId = {for (final e in existing) e.serverId: e};

    for (final raw in serverList) {
      final s = raw as Map<String, dynamic>;
      final serverId = s['id'] as String;
      final serverUpdated = DateTime.parse(s['updated_at'] as String);

      final local = byServerId[serverId];
      if (local != null) {
        if (serverUpdated.isAfter(local.updatedAt)) {
          local
            ..amountCents = s['amount_cents'] as int
            ..currency = s['currency'] as String
            ..categoryServerId = s['category_id'] as String?
            ..description = (s['description'] as String?) ?? ''
            ..date = DateTime.parse(s['date'] as String)
            ..softDeleted = (s['soft_deleted'] as bool?) ?? false
            ..updatedAt = serverUpdated;
          await IsarService.instance.saveExpense(local);
        }
      } else {
        final exp = Expense()
          ..serverId = serverId
          ..userId = s['user_id'] as String
          ..amountCents = s['amount_cents'] as int
          ..currency = s['currency'] as String
          ..categoryServerId = s['category_id'] as String?
          ..description = (s['description'] as String?) ?? ''
          ..date = DateTime.parse(s['date'] as String)
          ..tagServerIds = []
          ..softDeleted = (s['soft_deleted'] as bool?) ?? false
          ..updatedAt = serverUpdated;
        await IsarService.instance.saveExpense(exp);
      }
    }
  }
}

// ── Testable merge logic (pure functions, no Isar) ────────────────────────────

/// Merges a list of [remote] records into [local] by `serverId`.
///
/// Rules:
///   - Remote record not in local → add it.
///   - Both exist → keep whichever has the later [updatedAt].
///   - Local record not in remote → keep as-is (may be un-synced or deleted).
///
/// [T] must expose [serverId] and [updatedAt]; use [getId], [getUpdated],
/// and [applyRemote] to remain generic.
List<T> mergeByServerId<T>({
  required List<T> local,
  required List<Map<String, dynamic>> remote,
  required String Function(T) getId,
  required DateTime Function(T) getUpdated,
  required T Function(Map<String, dynamic>) fromRemote,
  required T Function(T existing, Map<String, dynamic> remote) applyRemote,
}) {
  final byId = {for (final item in local) getId(item): item};
  final result = List<T>.from(local);

  for (final s in remote) {
    final serverId = s['id'] as String;
    final serverUpdated = DateTime.parse(s['updated_at'] as String);
    final existing = byId[serverId];

    if (existing == null) {
      final newItem = fromRemote(s);
      result.add(newItem);
      byId[serverId] = newItem;
    } else if (serverUpdated.isAfter(getUpdated(existing))) {
      final idx = result.indexOf(existing);
      final updated = applyRemote(existing, s);
      result[idx] = updated;
      byId[serverId] = updated;
    }
  }
  return result;
}

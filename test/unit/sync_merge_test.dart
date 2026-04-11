import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/services/sync_service.dart';

// ── Minimal stub for testing ───────────────────────────────────────────────

class _Item {
  final String id;
  final String name;
  final DateTime updatedAt;
  const _Item({required this.id, required this.name, required this.updatedAt});

  _Item copyWith({String? name, DateTime? updatedAt}) => _Item(
        id: id,
        name: name ?? this.name,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}

List<_Item> _merge(List<_Item> local, List<Map<String, dynamic>> remote) {
  return mergeByServerId<_Item>(
    local: local,
    remote: remote,
    getId: (i) => i.id,
    getUpdated: (i) => i.updatedAt,
    fromRemote: (s) => _Item(
      id: s['id'] as String,
      name: s['name'] as String,
      updatedAt: DateTime.parse(s['updated_at'] as String),
    ),
    applyRemote: (existing, s) => existing.copyWith(
      name: s['name'] as String,
      updatedAt: DateTime.parse(s['updated_at'] as String),
    ),
  );
}

final _t0 = DateTime.utc(2024, 1, 1);
final _t1 = DateTime.utc(2024, 1, 2);
final _t2 = DateTime.utc(2024, 1, 3);

void main() {
  group('mergeByServerId', () {
    // ── New remote record ──────────────────────────────────────────────────

    test('adds remote record not present locally', () {
      final result = _merge(
        [],
        [
          {'id': 'a1', 'name': 'Alpha', 'updated_at': _t0.toIso8601String()},
        ],
      );
      expect(result.length, 1);
      expect(result.first.id, 'a1');
      expect(result.first.name, 'Alpha');
    });

    test('adds multiple new remote records', () {
      final result = _merge(
        [],
        [
          {'id': 'a1', 'name': 'Alpha', 'updated_at': _t0.toIso8601String()},
          {'id': 'b2', 'name': 'Beta', 'updated_at': _t0.toIso8601String()},
        ],
      );
      expect(result.length, 2);
    });

    // ── Remote is newer ────────────────────────────────────────────────────

    test('overwrites local record when remote is newer', () {
      final local = [_Item(id: 'a1', name: 'OldName', updatedAt: _t0)];
      final result = _merge(local, [
        {'id': 'a1', 'name': 'NewName', 'updated_at': _t1.toIso8601String()},
      ]);
      expect(result.length, 1);
      expect(result.first.name, 'NewName');
      expect(result.first.updatedAt, _t1);
    });

    // ── Local is newer ─────────────────────────────────────────────────────

    test('keeps local record when local is newer than remote', () {
      final local = [_Item(id: 'a1', name: 'LocalName', updatedAt: _t2)];
      final result = _merge(local, [
        {'id': 'a1', 'name': 'RemoteName', 'updated_at': _t1.toIso8601String()},
      ]);
      expect(result.length, 1);
      expect(result.first.name, 'LocalName');
    });

    // ── Equal timestamps ───────────────────────────────────────────────────

    test('keeps local when timestamps are equal', () {
      final local = [_Item(id: 'a1', name: 'LocalTie', updatedAt: _t1)];
      final result = _merge(local, [
        {'id': 'a1', 'name': 'RemoteTie', 'updated_at': _t1.toIso8601String()},
      ]);
      expect(result.first.name, 'LocalTie');
    });

    // ── Local-only records preserved ───────────────────────────────────────

    test('preserves local-only records not present on server', () {
      final local = [_Item(id: 'local_123', name: 'Unsynced', updatedAt: _t0)];
      final result = _merge(local, []);
      expect(result.length, 1);
      expect(result.first.id, 'local_123');
    });

    // ── Mixed scenario ─────────────────────────────────────────────────────

    test('handles mixed new + update + local-only + equal-timestamp', () {
      final local = [
        _Item(id: 'a1', name: 'A-old', updatedAt: _t0),         // remote newer → update
        _Item(id: 'b2', name: 'B-new', updatedAt: _t2),          // local newer → keep
        _Item(id: 'local_99', name: 'Unsynced', updatedAt: _t0), // not on server → keep
      ];
      final remote = [
        {'id': 'a1', 'name': 'A-updated', 'updated_at': _t1.toIso8601String()},
        {'id': 'b2', 'name': 'B-remote', 'updated_at': _t1.toIso8601String()},
        {'id': 'c3', 'name': 'C-new', 'updated_at': _t0.toIso8601String()},
      ];

      final result = _merge(local, remote);
      final byId = {for (final i in result) i.id: i};

      expect(result.length, 4);
      expect(byId['a1']!.name, 'A-updated'); // updated from remote
      expect(byId['b2']!.name, 'B-new');     // local wins
      expect(byId['local_99']!.name, 'Unsynced'); // preserved
      expect(byId['c3']!.name, 'C-new');     // new from server
    });

    // ── Remote list is empty ───────────────────────────────────────────────

    test('returns local unchanged when remote is empty', () {
      final local = [
        _Item(id: 'a1', name: 'Alpha', updatedAt: _t0),
        _Item(id: 'b2', name: 'Beta', updatedAt: _t1),
      ];
      final result = _merge(local, []);
      expect(result.length, 2);
      expect(result[0].name, 'Alpha');
      expect(result[1].name, 'Beta');
    });

    // ── Both empty ─────────────────────────────────────────────────────────

    test('returns empty list when both local and remote are empty', () {
      final result = _merge([], []);
      expect(result, isEmpty);
    });

    // ── Correct order preservation ─────────────────────────────────────────

    test('new remote records are appended after existing local records', () {
      final local = [_Item(id: 'a1', name: 'Alpha', updatedAt: _t0)];
      final result = _merge(local, [
        {'id': 'b2', 'name': 'Beta', 'updated_at': _t0.toIso8601String()},
      ]);
      expect(result[0].id, 'a1');
      expect(result[1].id, 'b2');
    });

    // ── Large remote batch ─────────────────────────────────────────────────

    test('handles 100 remote records correctly', () {
      final remote = List.generate(
        100,
        (i) => {
          'id': 'srv_$i',
          'name': 'Item $i',
          'updated_at': _t0.toIso8601String(),
        },
      );
      final result = _merge([], remote);
      expect(result.length, 100);
    });

    // ── Duplicate remote IDs (server bug guard) ────────────────────────────

    test('last-write wins when remote contains duplicate ids', () {
      final result = _merge(
        [],
        [
          {'id': 'dup', 'name': 'First', 'updated_at': _t0.toIso8601String()},
          {'id': 'dup', 'name': 'Second', 'updated_at': _t1.toIso8601String()},
        ],
      );
      // First pass adds 'dup'; second pass sees it exists and applies remote
      // (t1 > t0) — result name should be 'Second'.
      final dup = result.where((i) => i.id == 'dup');
      expect(dup.length, 1);
      expect(dup.first.name, 'Second');
    });
  });
}

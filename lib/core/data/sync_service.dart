import 'dart:async';
import 'dart:convert';

import 'package:rakatain/core/data/app_store.dart';
import 'package:rakatain/core/db/local_db.dart';
import 'package:rakatain/core/platform/services.dart';

/// Pushes the outbox and pulls changes when an account is signed in. Rows carry
/// stable ids, so resending is harmless, and the newest `updated_at` wins.
class SyncService {
  SyncService(this._store, this._account);

  final AppStore _store;
  final AccountService _account;
  Future<void>? _current;

  static const _owner = 'sync_owner';
  static const _page = 500;

  void start() {
    unawaited(run());
    _account.changes.listen((status) {
      if (status == AccountStatus.signedIn) unawaited(run());
    });
  }

  /// Callers that arrive while a pass is running share it.
  Future<void> run() => _current ??= _run().whenComplete(() => _current = null);

  Future<void> _run() async {
    if (_account.status != AccountStatus.signedIn) return;
    try {
      await _claimDevice();
      await _push();
      await _pull();
    } on Object {
      // No connection or server trouble: the outbox keeps the changes for later.
    }
  }

  /// A different account signing in must never receive the previous owner's
  /// rows. Data written before any sign-in is adopted by the first account.
  Future<void> _claimDevice() async {
    final user = _account.userId;
    if (user == null) throw StateError('Signed in without a user id');
    final owner = await _store.setting(_owner);
    if (owner == user) return;
    if (owner != null) await _store.resetSyncedData();
    await _store.setSetting(_owner, user);
  }

  Future<void> _push() async {
    while (true) {
      final batch = await _store.pendingOutbox();
      if (batch.isEmpty) return;
      for (final item in batch) {
        final table = item['table_name']! as String;
        if (item['op'] == 'delete') {
          await _account.remove(table, item['row_id']! as String);
        } else {
          await _account.upsert(
            table,
            (jsonDecode(item['payload']! as String) as Map<String, dynamic>).cast<String, Object?>(),
          );
        }
        await _store.clearOutbox(item['id']! as String);
      }
    }
  }

  Future<void> _pull() async {
    for (final table in syncedTables) {
      final key = 'sync_cursor:$table';
      var since = int.tryParse(await _store.setting(key) ?? '') ?? 0;
      while (true) {
        final rows = await _account.rowsSince(table, since);
        for (final row in rows) {
          await _store.applyRemote(table, row);
          final stamp = row['updated_at'];
          if (stamp is int && stamp > since) since = stamp;
        }
        await _store.setSetting(key, '$since');
        if (rows.length < _page) break;
      }
    }
  }
}

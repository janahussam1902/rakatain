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
  bool _running = false;

  static const _cursor = 'sync_cursor';

  void start() {
    unawaited(run());
    _account.changes.listen((status) {
      if (status == AccountStatus.signedIn) unawaited(run());
    });
  }

  Future<void> run() async {
    if (_running || _account.status != AccountStatus.signedIn) return;
    _running = true;
    try {
      await _push();
      await _pull();
    } on Exception {
      // No connection or server trouble: the outbox keeps the changes for later.
    } finally {
      _running = false;
    }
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
    final since = int.tryParse(await _store.setting(_cursor) ?? '') ?? 0;
    var newest = since;
    for (final table in syncedTables) {
      for (final row in await _account.rowsSince(table, since)) {
        await _store.applyRemote(table, row);
        final stamp = row['updated_at']! as int;
        if (stamp > newest) newest = stamp;
      }
    }
    if (newest > since) await _store.setSetting(_cursor, '$newest');
  }
}

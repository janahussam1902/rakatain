import 'dart:async';

import 'package:rakatain/core/platform/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Used when the build carries no backend keys. Reads return nothing and writes
/// report that the service is unavailable, so the device-only features keep going.
class OfflineAccountService implements AccountService {
  @override
  AccountStatus get status => AccountStatus.offline;
  @override
  String? get email => null;
  @override
  Stream<AccountStatus> get changes => const Stream.empty();
  @override
  Future<void> sendEmailCode(String email) async {}
  @override
  Future<bool> verifyEmailCode(String email, String code) async => false;
  @override
  Future<void> signInWithGoogle() async {}
  @override
  Future<void> signInWithApple() async {}
  @override
  Future<void> signOut() async {}
  @override
  Future<void> deleteAccount() async {}
  @override
  Future<void> upsert(String table, Map<String, Object?> row) async {}
  @override
  Future<void> remove(String table, String id) async {}
  @override
  Future<List<Map<String, Object?>>> rowsSince(String table, int updatedAfter) async => const [];
  @override
  Future<List<Map<String, dynamic>>> select(
    String table, {
    Map<String, Object?> where = const {},
    String? order,
    int limit = 50,
  }) async => const [];
  @override
  Future<Map<String, dynamic>?> callFunction(String name, Map<String, Object?> body) async => null;
}

class SupabaseAccountService implements AccountService {
  SupabaseAccountService._();

  static const _redirect = 'com.rakatain.app://login-callback';

  static Future<SupabaseAccountService> connect({required String url, required String anonKey}) async {
    await Supabase.initialize(
      url: url,
      // ignore: deprecated_member_use
      anonKey: anonKey,
      authOptions: const FlutterAuthClientOptions(authFlowType: AuthFlowType.pkce),
    );
    return SupabaseAccountService._();
  }

  SupabaseClient get _client => Supabase.instance.client;

  @override
  AccountStatus get status =>
      _client.auth.currentSession == null ? AccountStatus.signedOut : AccountStatus.signedIn;

  @override
  String? get email => _client.auth.currentUser?.email;

  @override
  Stream<AccountStatus> get changes => _client.auth.onAuthStateChange.map((_) => status);

  @override
  Future<void> sendEmailCode(String email) =>
      _client.auth.signInWithOtp(email: email, emailRedirectTo: _redirect);

  @override
  Future<bool> verifyEmailCode(String email, String code) async {
    try {
      final res = await _client.auth.verifyOTP(email: email, token: code, type: OtpType.email);
      return res.session != null;
    } on AuthException {
      return false;
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    await _client.auth.signInWithOAuth(OAuthProvider.google, redirectTo: _redirect);
  }

  @override
  Future<void> signInWithApple() async {
    await _client.auth.signInWithOAuth(OAuthProvider.apple, redirectTo: _redirect);
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> deleteAccount() async {
    await _client.functions.invoke('delete-account');
    await _client.auth.signOut();
  }

  @override
  Future<void> upsert(String table, Map<String, Object?> row) async {
    await _client.from(table).upsert({
      ...row,
      'user_id': _client.auth.currentUser!.id,
    }, onConflict: 'user_id,id');
  }

  @override
  Future<void> remove(String table, String id) async {
    await _client.from(table).delete().eq('id', id).eq('user_id', _client.auth.currentUser!.id);
  }

  @override
  Future<List<Map<String, Object?>>> rowsSince(String table, int updatedAfter) async {
    final rows = await _client
        .from(table)
        .select()
        .gt('updated_at', updatedAfter)
        .order('updated_at')
        .limit(500);
    return [for (final r in rows) Map<String, Object?>.of(r)..remove('user_id')];
  }

  @override
  Future<List<Map<String, dynamic>>> select(
    String table, {
    Map<String, Object?> where = const {},
    String? order,
    int limit = 50,
  }) async {
    try {
      PostgrestFilterBuilder<PostgrestList> query = _client.from(table).select();
      where.forEach((k, v) => query = query.eq(k, v as Object));
      final rows = order == null ? await query.limit(limit) : await query.order(order).limit(limit);
      return rows;
    } on PostgrestException {
      return const [];
    } on Exception {
      return const [];
    }
  }

  @override
  Future<Map<String, dynamic>?> callFunction(String name, Map<String, Object?> body) async {
    if (status != AccountStatus.signedIn) return null;
    final res = await _client.functions.invoke(name, body: body);
    return res.data is Map<String, dynamic> ? res.data as Map<String, dynamic> : <String, dynamic>{};
  }
}

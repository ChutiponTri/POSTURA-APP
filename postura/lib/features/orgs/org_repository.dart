import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/theme_mode_provider.dart';
import '../auth/auth_controller.dart';

class Membership {
  const Membership({
    required this.orgId,
    required this.orgName,
    required this.role,
    required this.pending,
  });

  final String orgId;
  final String orgName;
  final String role; // member | coach | teacher | admin
  final bool pending; // invitation not accepted yet

  bool get isStaff => !pending && role != 'member';

  factory Membership.fromJson(Map<String, dynamic> j) => Membership(
        orgId: j['org_id'] as String,
        orgName: j['org_name'] as String,
        role: j['role'] as String,
        pending: j['pending'] as bool,
      );

  Map<String, dynamic> toJson() =>
      {'org_id': orgId, 'org_name': orgName, 'role': role, 'pending': pending};
}

class OrgFailure implements Exception {
  const OrgFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Thin wrapper over the org RPCs in supabase/migrations/20261225090000_*.sql.
/// The membership list is cached locally so Settings renders offline and so we
/// only hit the network when Settings is opened or after a change.
class OrgRepository {
  OrgRepository(this._ref);
  final Ref _ref;

  SupabaseClient get _db => Supabase.instance.client;
  String get _cacheKey =>
      'orgs.cache.${_ref.read(authControllerProvider).userId}';

  List<Membership> cached() {
    final raw = _ref.read(sharedPrefsProvider).getString(_cacheKey);
    if (raw == null) return const [];
    return (jsonDecode(raw) as List)
        .map((e) => Membership.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<Membership>> fetch() => _guard(() async {
        final rows = await _db.rpc('my_memberships') as List;
        final list = rows
            .map((e) => Membership.fromJson(e as Map<String, dynamic>))
            .toList();
        await _ref.read(sharedPrefsProvider).setString(
            _cacheKey, jsonEncode([for (final m in list) m.toJson()]));
        return list;
      });

  Future<void> joinWithCode(String code) =>
      _guard(() => _db.rpc('join_organization', params: {'p_code': code}));

  Future<void> acceptInvitation(String orgId) =>
      _guard(() => _db.rpc('accept_invitation', params: {'p_org': orgId}));

  Future<void> leave(String orgId) =>
      _guard(() => _db.rpc('leave_organization', params: {'p_org': orgId}));

  /// Returns the new join code.
  Future<String> create(String name) => _guard(() async {
        final rows =
            await _db.rpc('create_organization', params: {'p_name': name}) as List;
        return (rows.first as Map<String, dynamic>)['join_code'] as String;
      });

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on PostgrestException catch (e) {
      throw OrgFailure(switch (e.message) {
        'invalid code' => "That code doesn't match any organization.",
        'no pending invitation' => 'This invitation is no longer pending.',
        'organization limit reached' => 'You have reached the organization limit.',
        final m when m.startsWith('last admin') =>
          'You are the last admin. Make someone else admin first.',
        final m => m,
      });
    } catch (_) {
      throw const OrgFailure('Could not reach the server. Check your connection.');
    }
  }
}

final orgRepositoryProvider = Provider<OrgRepository>(OrgRepository.new);

/// Memberships for the Settings card: cached value first, then a fresh fetch
/// when online. `ref.invalidate(membershipsProvider)` after any change.
final membershipsProvider = StreamProvider.autoDispose<List<Membership>>((ref) async* {
  final auth = ref.watch(authControllerProvider);
  if (auth.mode == AuthMode.localOnly || auth.userId == null) {
    yield const [];
    return;
  }
  final repo = ref.read(orgRepositoryProvider);
  yield repo.cached();
  if (auth.canSync) {
    try {
      yield await repo.fetch();
    } on OrgFailure {
      // keep cached list
    }
  }
});

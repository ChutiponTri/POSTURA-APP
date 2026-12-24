import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/theme_mode_provider.dart';
import '../auth/auth_controller.dart';
import 'privacy_notice.dart';

/// Whether the current user accepted the current privacy notice version.
///
/// Stored locally per user (works offline); uploaded to `profiles` as soon as
/// a valid session exists — this upsert is also what creates the profile row.
class ConsentController extends Notifier<bool> {
  String get _uid => ref.read(authControllerProvider).userId ?? 'local';
  String get _key => 'consent.$_uid';
  String get _syncedKey => 'consent.$_uid.synced';

  @override
  bool build() {
    final auth = ref.watch(authControllerProvider);
    final prefs = ref.read(sharedPrefsProvider);
    final accepted = prefs.getString(_key) == kPrivacyVersion;
    if (accepted && auth.canSync && prefs.getBool(_syncedKey) != true) {
      Future.microtask(_upload);
    }
    return accepted;
  }

  Future<void> accept() async {
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.setString(_key, kPrivacyVersion);
    await prefs.setString('$_key.at', DateTime.now().toUtc().toIso8601String());
    await prefs.setBool(_syncedKey, false);
    state = true;
    await _upload();
  }

  Future<void> _upload() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.canSync || auth.userId == null) return;
    final prefs = ref.read(sharedPrefsProvider);
    try {
      await Supabase.instance.client.from('profiles').upsert({
        'id': auth.userId,
        'privacy_version': kPrivacyVersion,
        'privacy_accepted_at': prefs.getString('$_key.at'),
      });
      await prefs.setBool(_syncedKey, true);
    } catch (_) {
      // Offline or transient error: retried on the next online transition.
    }
  }
}

final consentProvider = NotifierProvider<ConsentController, bool>(ConsentController.new);

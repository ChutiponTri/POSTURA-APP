import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../core/theme/theme_mode_provider.dart';

/// How the app may currently be used.
enum AuthMode {
  /// Cloud not configured (no env.json) — app works fully, nothing syncs.
  localOnly,

  /// Nobody has signed in on this device yet (or they signed out).
  signedOut,

  /// Valid Supabase session — sync allowed.
  online,

  /// A user signed in before, but there is no valid session right now
  /// (offline, or token expired while offline). App works; data queues in the
  /// outbox and syncs once the session refreshes.
  offline,
}

class AuthState {
  const AuthState(this.mode, {this.userId, this.email});

  final AuthMode mode;
  final String? userId;
  final String? email;

  bool get canUseApp => mode != AuthMode.signedOut;
  bool get canSync => mode == AuthMode.online;

  @override
  bool operator ==(Object other) =>
      other is AuthState &&
      other.mode == mode &&
      other.userId == userId &&
      other.email == email;

  @override
  int get hashCode => Object.hash(mode, userId, email);
}

/// User-facing auth failure.
class AuthFailure implements Exception {
  const AuthFailure(this.message, {this.code});
  final String message;

  /// Supabase error code, e.g. `email_not_confirmed`, `over_email_send_rate_limit`.
  final String? code;
  bool get emailNotConfirmed =>
      code == 'email_not_confirmed' || message.toLowerCase().contains('not confirmed');
  @override
  String toString() => message;
}

enum SignUpResult { signedIn, needsConfirmation }

const _kUserId = 'auth.user_id';
const _kEmail = 'auth.email';

/// Policy (DECISIONS.md D-010): the first sign-in must be online; afterwards
/// the app keeps working offline for the remembered user and syncs later.
class AuthController extends Notifier<AuthState> {
  GoTrueClient get _auth => Supabase.instance.client.auth;

  @override
  AuthState build() {
    if (!Env.cloudEnabled) return const AuthState(AuthMode.localOnly);

    final sub = _auth.onAuthStateChange.listen(
      (data) => _onAuthChange(data.event, data.session),
      // Retryable network errors while refreshing land here: stay offline.
      onError: (Object _) {},
    );
    ref.onDispose(sub.cancel);

    final session = _auth.currentSession;
    if (session != null && !session.isExpired) {
      _remember(session.user);
      return AuthState(AuthMode.online,
          userId: session.user.id, email: session.user.email);
    }
    return _cachedOrSignedOut();
  }

  void _onAuthChange(AuthChangeEvent event, Session? session) {
    switch (event) {
      case AuthChangeEvent.signedOut:
        // Explicit sign-out, or the server rejected the refresh token.
        _forget();
        state = const AuthState(AuthMode.signedOut);
      case _:
        if (session != null && !session.isExpired) {
          _remember(session.user);
          state = AuthState(AuthMode.online,
              userId: session.user.id, email: session.user.email);
        } else if (state.mode == AuthMode.online) {
          state = _cachedOrSignedOut();
        }
    }
  }

  AuthState _cachedOrSignedOut() {
    final prefs = ref.read(sharedPrefsProvider);
    final id = prefs.getString(_kUserId);
    if (id == null) return const AuthState(AuthMode.signedOut);
    return AuthState(AuthMode.offline, userId: id, email: prefs.getString(_kEmail));
  }

  void _remember(User user) {
    final prefs = ref.read(sharedPrefsProvider);
    // TODO(phase 3): if a *different* user signs in, switch to that user's
    // local DB file (postura_<userId>.sqlite) so data never mixes.
    prefs.setString(_kUserId, user.id);
    if (user.email != null) prefs.setString(_kEmail, user.email!);
  }

  void _forget() {
    final prefs = ref.read(sharedPrefsProvider);
    prefs.remove(_kUserId);
    prefs.remove(_kEmail);
  }

  // ---------------------------------------------------------------- actions

  Future<void> signIn(String email, String password) => _guard(() async {
        await _auth.signInWithPassword(email: email.trim(), password: password);
      });

  Future<SignUpResult> signUp(String email, String password) => _guard(() async {
        final res = await _auth.signUp(email: email.trim(), password: password);
        return res.session == null
            ? SignUpResult.needsConfirmation
            : SignUpResult.signedIn;
      });

  /// Re-sends the "Confirm signup" email (built-in mailer is rate-limited).
  Future<void> resendConfirmation(String email) => _guard(() async {
        await _auth.resend(type: OtpType.signup, email: email.trim());
      });

  /// 6-digit code from the "Confirm signup" email. Only works once custom SMTP
  /// is set up and the template includes {{ .Token }}; until then the email has
  /// a link only — clicking it confirms the account, then [signIn] works.
  Future<void> verifySignUpCode(String email, String code) => _guard(() async {
        await _auth.verifyOTP(
            type: OtpType.email, email: email.trim(), token: code.trim());
      });

  Future<void> sendPasswordReset(String email) => _guard(() async {
        await _auth.resetPasswordForEmail(email.trim());
      });

  /// Code from the "Reset password" email (template must include {{ .Token }}).
  Future<void> resetPassword(String email, String code, String newPassword) =>
      _guard(() async {
        await _auth.verifyOTP(
            type: OtpType.recovery, email: email.trim(), token: code.trim());
        await _auth.updateUser(UserAttributes(password: newPassword));
      });

  Future<void> signOut() async {
    // TODO(phase 4): warn if the outbox still holds unsynced rows.
    try {
      await _auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // Offline: still sign out locally.
    }
    _forget();
    state = const AuthState(AuthMode.signedOut);
  }

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on AuthRetryableFetchException {
      throw const AuthFailure(_offlineMsg);
    } on SocketException {
      throw const AuthFailure(_offlineMsg);
    } on AuthException catch (e) {
      throw AuthFailure(_friendly(e), code: e.code);
    } on TimeoutException {
      throw const AuthFailure(_offlineMsg);
    }
  }

  static String _friendly(AuthException e) => switch (e.code) {
        'email_not_confirmed' =>
          'Email not confirmed yet. Open the email from Supabase and click “Confirm email address” first.',
        'over_email_send_rate_limit' =>
          'Too many emails sent. Wait a few minutes and try again.',
        'invalid_credentials' => 'Wrong email or password.',
        'user_already_exists' => 'An account with this email already exists. Sign in instead.',
        _ => e.message,
      };

  static const _offlineMsg =
      'No internet connection. Signing in needs to be online the first time.';
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

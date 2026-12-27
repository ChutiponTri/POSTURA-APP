import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/page_body.dart';
import 'auth_controller.dart';

enum _Step { signIn, signUp, verifySignUp, forgot, resetWithCode }

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  _Step _step = _Step.signIn;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _goto(_Step s, {String? info}) => setState(() {
        _step = s;
        _error = null;
        _info = info;
        _code.clear();
      });

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider.notifier);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      switch (_step) {
        case _Step.signIn:
          try {
            await auth.signIn(_email.text, _password.text);
          } on AuthFailure catch (e) {
            if (!e.emailNotConfirmed) rethrow;
            _goto(_Step.verifySignUp, info: _confirmInfo());
            setState(() => _error = e.message);
          }
        case _Step.signUp:
          final r = await auth.signUp(_email.text, _password.text);
          if (r == SignUpResult.needsConfirmation) {
            _goto(_Step.verifySignUp, info: _confirmInfo());
          }
        case _Step.verifySignUp:
          // Code typed → verify it; otherwise the link was clicked → sign in.
          if (_code.text.trim().isNotEmpty) {
            await auth.verifySignUpCode(_email.text, _code.text);
          } else {
            await auth.signIn(_email.text, _password.text);
          }
        case _Step.forgot:
          await auth.sendPasswordReset(_email.text);
          _goto(_Step.resetWithCode,
              info: 'Enter the code from the email and a new password.');
        case _Step.resetWithCode:
          await auth.resetPassword(_email.text, _code.text, _password.text);
      }
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _confirmInfo() =>
      'We sent a confirmation email to ${_email.text.trim()}. Click '
      '“Confirm email address” in it (the page that opens may not load — that is '
      'fine), then come back and tap Continue.';

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).resendConfirmation(_email.text);
      setState(() => _info = 'Sent again. ${_confirmInfo()}');
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final (title, action) = switch (_step) {
      _Step.signIn => ('Welcome back', 'Sign in'),
      _Step.signUp => ('Create account', 'Sign up'),
      _Step.verifySignUp => ('Confirm your email', 'Continue'),
      _Step.forgot => ('Reset password', 'Send code'),
      _Step.resetWithCode => ('Choose a new password', 'Update password'),
    };
    // verifySignUp keeps the password so "Continue" can sign in after the link.
    final needsPassword = _step == _Step.signIn ||
        _step == _Step.signUp ||
        _step == _Step.verifySignUp ||
        _step == _Step.resetWithCode;
    final needsCode =
        _step == _Step.verifySignUp || _step == _Step.resetWithCode;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.sensors, size: 48, color: scheme.primary),
                      const SizedBox(height: 8),
                      Text('Postura',
                          textAlign: TextAlign.center,
                          style: text.displaySmall?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 24),
                      AppCard(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(title,
                                style: text.headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            if (_info != null) ...[
                              const SizedBox(height: 8),
                              Text(_info!, style: text.bodyMedium),
                            ],
                            const SizedBox(height: 20),
                            TextFormField(
                              controller: _email,
                              enabled: !needsCode,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(Icons.mail_outline),
                              ),
                              validator: (v) =>
                                  (v == null || !v.contains('@'))
                                      ? 'Enter a valid email'
                                      : null,
                            ),
                            if (needsCode) ...[
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _code,
                                keyboardType: TextInputType.number,
                                autofillHints: const [AutofillHints.oneTimeCode],
                                decoration: InputDecoration(
                                  labelText: _step == _Step.verifySignUp
                                      ? 'Code from email (only if it has one)'
                                      : 'Code from email',
                                  prefixIcon: const Icon(Icons.pin_outlined),
                                ),
                                validator: (v) {
                                  final t = v?.trim() ?? '';
                                  if (_step == _Step.verifySignUp && t.isEmpty) return null;
                                  return t.length < 6 ? 'Enter the code' : null;
                                },
                              ),
                            ],
                            if (needsPassword) ...[
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _password,
                                obscureText: _obscure,
                                autofillHints: [
                                  _step == _Step.signIn
                                      ? AutofillHints.password
                                      : AutofillHints.newPassword
                                ],
                                onFieldSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText: _step == _Step.resetWithCode
                                      ? 'New password'
                                      : 'Password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    tooltip: _obscure ? 'Show' : 'Hide',
                                    icon: Icon(_obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined),
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                  ),
                                ),
                                validator: (v) => (v == null || v.length < 8)
                                    ? 'At least 8 characters'
                                    : null,
                              ),
                            ],
                            if (_error != null) ...[
                              const SizedBox(height: 16),
                              Text(_error!,
                                  style: text.bodyMedium
                                      ?.copyWith(color: scheme.error)),
                            ],
                            const SizedBox(height: 24),
                            FilledButton(
                              onPressed: _busy ? null : _submit,
                              style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(52)),
                              child: _busy
                                  ? const SizedBox.square(
                                      dimension: 22,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2.5))
                                  : Text(action),
                            ),
                            const SizedBox(height: 8),
                            ..._links(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'After the first sign-in, Postura keeps working offline '
                        'and syncs when you are back online.',
                        textAlign: TextAlign.center,
                        style: text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _links() => switch (_step) {
        _Step.signIn => [
            TextButton(
                onPressed: () => _goto(_Step.signUp),
                child: const Text('Create an account')),
            TextButton(
                onPressed: () => _goto(_Step.forgot),
                child: const Text('Forgot password?')),
          ],
        _Step.verifySignUp => [
            TextButton(
                onPressed: _busy ? null : _resend,
                child: const Text('Resend email')),
            TextButton(
                onPressed: () => _goto(_Step.signIn),
                child: const Text('Back to sign in')),
          ],
        _ => [
            TextButton(
                onPressed: () => _goto(_Step.signIn),
                child: const Text('Back to sign in')),
          ],
      };
}

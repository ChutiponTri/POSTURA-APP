import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/page_body.dart';
import '../auth/auth_controller.dart';
import 'consent_controller.dart';
import 'privacy_notice.dart';

class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _agree = false;
  bool _age = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.privacy_tip_outlined, size: 44, color: scheme.primary),
                  const SizedBox(height: 8),
                  Text('Your privacy',
                      textAlign: TextAlign.center,
                      style: text.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(kPrivacyIntro,
                      textAlign: TextAlign.center, style: text.bodyLarge),
                  const SizedBox(height: 20),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final s in kPrivacySections) ...[
                          Text(s.title,
                              style: text.titleMedium?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text(s.body, style: text.bodyMedium),
                          const SizedBox(height: 16),
                        ],
                        Text('Version $kPrivacyVersion',
                            style: text.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: _agree,
                    onChanged: (v) => setState(() => _agree = v ?? false),
                    title: const Text(kConsentAgree),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  CheckboxListTile(
                    value: _age,
                    onChanged: (v) => setState(() => _age = v ?? false),
                    title: const Text(kConsentAge),
                    controlAffinity: ListTileControlAffinity.leading,
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52)),
                    onPressed: _agree && _age
                        ? () => ref.read(consentProvider.notifier).accept()
                        : null,
                    child: const Text('Agree and continue'),
                  ),
                  if (auth.mode == AuthMode.online ||
                      auth.mode == AuthMode.offline) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () =>
                          ref.read(authControllerProvider.notifier).signOut(),
                      child: const Text('Not now — sign out'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

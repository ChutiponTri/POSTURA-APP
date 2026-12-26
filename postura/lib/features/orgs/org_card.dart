import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/page_body.dart';
import '../auth/auth_controller.dart';
import '../consent/privacy_notice.dart';
import 'org_repository.dart';

/// Settings card: organizations (classes / teams) the user belongs to.
class OrgCard extends ConsumerWidget {
  const OrgCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth.mode == AuthMode.localOnly) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final list = ref.watch(membershipsProvider).value ?? const <Membership>[];
    final online = auth.canSync;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.groups_outlined, color: scheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text('Class / Organization', style: text.titleMedium)),
          ]),
          const SizedBox(height: 8),
          if (list.isEmpty)
            Text('Not in any organization. Your data is visible only to you.',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          for (final m in list) _MembershipTile(m: m, online: online),
          const SizedBox(height: 8),
          if (!online)
            Text('Connect to the internet to join or manage organizations.',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.qr_code_2),
                label: const Text('Join with code'),
                onPressed: () => _join(context, ref),
              ),
              TextButton.icon(
                icon: const Icon(Icons.add),
                label: const Text('Create'),
                onPressed: () => _create(context, ref),
              ),
            ]),
        ],
      ),
    );
  }

  Future<void> _join(BuildContext context, WidgetRef ref) async {
    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _JoinDialog(),
    );
    if (code == null || !context.mounted) return;
    await _run(context, ref, () => ref.read(orgRepositoryProvider).joinWithCode(code),
        done: 'Joined.');
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Create organization'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name (e.g. Class 6/2)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, ctrl.text.trim()),
              child: const Text('Create')),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty || !context.mounted) return;
    try {
      final code = await ref.read(orgRepositoryProvider).create(name);
      ref.invalidate(membershipsProvider);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Organization created'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Share this join code with your students:'),
            const SizedBox(height: 12),
            SelectableText(code,
                style: Theme.of(c).textTheme.headlineMedium?.copyWith(
                    letterSpacing: 4, fontWeight: FontWeight.w800)),
          ]),
          actions: [
            TextButton(
                onPressed: () => Clipboard.setData(ClipboardData(text: code)),
                child: const Text('Copy')),
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done')),
          ],
        ),
      );
    } on OrgFailure catch (e) {
      if (context.mounted) _snack(context, e.message);
    }
  }
}

class _MembershipTile extends ConsumerWidget {
  const _MembershipTile({required this.m, required this.online});
  final Membership m;
  final bool online;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final repo = ref.read(orgRepositoryProvider);
    final roleLabel = '${m.role[0].toUpperCase()}${m.role.substring(1)}';

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: scheme.primaryContainer,
        child: Icon(m.isStaff ? Icons.school_outlined : Icons.person_outline,
            color: scheme.onPrimaryContainer),
      ),
      title: Text(m.orgName, overflow: TextOverflow.ellipsis),
      subtitle: Text(m.pending ? 'Invitation · $roleLabel' : roleLabel),
      trailing: !online
          ? null
          : m.pending
              ? Wrap(spacing: 4, children: [
                  IconButton(
                    tooltip: 'Decline',
                    icon: const Icon(Icons.close),
                    onPressed: () => _run(context, ref, () => repo.leave(m.orgId),
                        done: 'Invitation declined.'),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Accept',
                    icon: const Icon(Icons.check),
                    onPressed: () async {
                      if (await _confirmShare(context, m.orgName) && context.mounted) {
                        await _run(context, ref, () => repo.acceptInvitation(m.orgId),
                            done: 'Joined ${m.orgName}.');
                      }
                    },
                  ),
                ])
              : IconButton(
                  tooltip: 'Leave',
                  icon: const Icon(Icons.logout),
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: Text('Leave ${m.orgName}?'),
                        content: const Text(
                            'Its teachers, coaches and admins will no longer see your data.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: const Text('Cancel')),
                          FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: const Text('Leave')),
                        ],
                      ),
                    );
                    if (ok == true && context.mounted) {
                      await _run(context, ref, () => repo.leave(m.orgId), done: 'Left.');
                    }
                  },
                ),
    );
  }
}

class _JoinDialog extends StatefulWidget {
  const _JoinDialog();
  @override
  State<_JoinDialog> createState() => _JoinDialogState();
}

class _JoinDialogState extends State<_JoinDialog> {
  final _ctrl = TextEditingController();
  bool _agree = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = _ctrl.text.trim().length == 8;
    return AlertDialog(
      title: const Text('Join with code'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLength: 8,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: '8-character code'),
            onChanged: (_) => setState(() {}),
          ),
          CheckboxListTile(
            value: _agree,
            onChanged: (v) => setState(() => _agree = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(orgShareConsent('this organization'),
                style: Theme.of(context).textTheme.bodySmall),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: valid && _agree ? () => Navigator.pop(context, _ctrl.text.trim()) : null,
          child: const Text('Join'),
        ),
      ],
    );
  }
}

Future<bool> _confirmShare(BuildContext context, String orgName) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Join $orgName?'),
        content: Text(orgShareConsent(orgName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Agree & join')),
        ],
      ),
    ) ??
    false;

Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action,
    {required String done}) async {
  try {
    await action();
    ref.invalidate(membershipsProvider);
    if (context.mounted) _snack(context, done);
  } on OrgFailure catch (e) {
    if (context.mounted) _snack(context, e.message);
  }
}

void _snack(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

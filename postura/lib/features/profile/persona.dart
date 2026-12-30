import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/theme_mode_provider.dart';
import '../../core/widgets/page_body.dart';
import '../auth/auth_controller.dart';

/// SRS "persona": birth year, sex, occupation. Stored on the phone per user; when signed in it goes to
/// `profiles.birth_year`, `profiles.occupation` and `profiles.settings.sex` (no new migration).
@immutable
class Persona {
  const Persona({this.birthYear, this.sex, this.occupation});
  final int? birthYear;
  final String? sex; // 'female' | 'male' | 'other' | 'unspecified'
  final String? occupation;

  bool get isEmpty => birthYear == null && sex == null && (occupation ?? '').isEmpty;

  Map<String, Object?> toJson() => {'birth_year': birthYear, 'sex': sex, 'occupation': occupation};
  static Persona fromJson(Map<String, dynamic> j) => Persona(
        birthYear: j['birth_year'] as int?,
        sex: j['sex'] as String?,
        occupation: j['occupation'] as String?,
      );
}

const sexOptions = {'female': 'Female', 'male': 'Male', 'other': 'Other', 'unspecified': 'Prefer not to say'};

class PersonaController extends Notifier<Persona> {
  String get _key => 'persona.${ref.read(authControllerProvider).userId ?? 'local'}';

  @override
  Persona build() {
    ref.watch(authControllerProvider);
    final raw = ref.read(sharedPrefsProvider).getString(_key);
    if (raw == null) return const Persona();
    try {
      return Persona.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const Persona();
    }
  }

  /// Saves locally; returns an error text if the cloud upload failed (the local copy is kept).
  Future<String?> save(Persona p) async {
    await ref.read(sharedPrefsProvider).setString(_key, jsonEncode(p.toJson()));
    state = p;
    final auth = ref.read(authControllerProvider);
    if (!auth.canSync || auth.userId == null) return null;
    try {
      await Supabase.instance.client.from('profiles').upsert({
        'id': auth.userId,
        'birth_year': p.birthYear,
        'occupation': p.occupation,
        'settings': {'sex': p.sex},
      });
      return null;
    } catch (e) {
      return 'Saved on this phone; cloud upload failed ($e)';
    }
  }
}

final personaProvider = NotifierProvider<PersonaController, Persona>(PersonaController.new);

class PersonaCard extends ConsumerWidget {
  const PersonaCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(personaProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final parts = [
      if (p.birthYear != null) 'Born ${p.birthYear}',
      if (p.sex != null) sexOptions[p.sex] ?? p.sex!,
      if ((p.occupation ?? '').isNotEmpty) p.occupation!,
    ];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.badge_outlined, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text('Profile', style: text.titleMedium)),
        ]),
        const SizedBox(height: 8),
        Text(parts.isEmpty ? 'Add your age, sex and occupation for better coaching' : parts.join(' · '),
            style: text.bodyMedium),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.edit_outlined),
          label: Text(p.isEmpty ? 'Add profile' : 'Edit profile'),
          onPressed: () => showDialog<void>(context: context, builder: (_) => const _PersonaDialog()),
        ),
      ]),
    );
  }
}

class _PersonaDialog extends ConsumerStatefulWidget {
  const _PersonaDialog();

  @override
  ConsumerState<_PersonaDialog> createState() => _PersonaDialogState();
}

class _PersonaDialogState extends ConsumerState<_PersonaDialog> {
  late final Persona _p = ref.read(personaProvider);
  late final _year = TextEditingController(text: _p.birthYear?.toString() ?? '');
  late final _job = TextEditingController(text: _p.occupation ?? '');
  late String? _sex = _p.sex;
  String? _yearError;

  @override
  void dispose() {
    _year.dispose();
    _job.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final y = _year.text.trim();
    final year = y.isEmpty ? null : int.tryParse(y);
    if (y.isNotEmpty && (year == null || year < 1900 || year > DateTime.now().year)) {
      setState(() => _yearError = 'Enter a year between 1900 and ${DateTime.now().year}');
      return;
    }
    final job = _job.text.trim();
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final err = await ref.read(personaProvider.notifier).save(Persona(
          birthYear: year,
          sex: _sex,
          occupation: job.isEmpty ? null : (job.length > 80 ? job.substring(0, 80) : job),
        ));
    nav.pop();
    if (err != null) messenger?.showSnackBar(SnackBar(content: Text(err)));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Profile'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _year,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: 'Birth year', errorText: _yearError),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _sex,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Sex'),
            items: [for (final e in sexOptions.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _sex = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _job,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Occupation (e.g. Office worker)'),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// Build-time configuration, supplied with `--dart-define-from-file=env.json`
/// (env.json is gitignored; see env.example.json).
///
/// Without it the app runs in local-only mode (no auth, no cloud sync), which
/// is handy for BLE/UI work on Linux.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get cloudEnabled =>
      supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
}

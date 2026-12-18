/// Build-time configuration via `--dart-define`:
///   flutter run --dart-define=DATA_MODE=supabase \
///     --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///     --dart-define=SUPABASE_ANON_KEY=eyJ...
///
/// Default `DATA_MODE=demo` runs fully offline with SharedPreferences.
/// Only the public anon key is ever bundled; never a service-role key.
class AppConfig {
  const AppConfig._();

  static const String dataMode = String.fromEnvironment('DATA_MODE', defaultValue: 'demo');
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get wantsSupabase => dataMode.trim().toLowerCase() == 'supabase';

  static bool get hasSupabaseCredentials =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  static bool get useSupabase => wantsSupabase && hasSupabaseCredentials;
}

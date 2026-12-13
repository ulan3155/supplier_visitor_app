/// Application configuration supporting Firebase-first execution and seamless
/// switchover to Supabase Postgres + Supabase Storage via `--dart-define`.
class AppConfig {
  const AppConfig._();

  static const String appName = 'PosGate';
  static const String appSubtitle = 'Keamanan Kunjungan Pos Security';
  static const String defaultCompanyName = 'PT Nusantara Manufaktur';
  static const String defaultSiteLocation = 'Pos Security Gerbang Utama';
  static const int defaultOverstayHours = 4;

  /// Pass `--dart-define=SUPABASE_URL=https://xxx.supabase.co` when ready.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Pass `--dart-define=SUPABASE_ANON_KEY=...` when ready.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  /// Pass `--dart-define=USE_SUPABASE_DB=true` to route visits & visitor cards
  /// to Supabase Postgres instead of Cloud Firestore.
  static const bool useSupabaseDb = bool.fromEnvironment(
    'USE_SUPABASE_DB',
    defaultValue: false,
  );

  /// Private storage bucket name in Supabase Storage for internal evidence photos.
  static const String supabaseEvidenceBucket = 'visit-evidence';

  static bool get hasSupabaseConfig =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  static bool get isSupabaseDbActive => hasSupabaseConfig && useSupabaseDb;
}

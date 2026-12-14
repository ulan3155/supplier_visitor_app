/// Application configuration supporting Firebase-first execution and seamless
/// switchover to Supabase Postgres + Supabase Storage via `--dart-define`.
class AppConfig {
  const AppConfig._();

  static const String appName = 'Visitor Management App';
  static const String appSubtitle = 'Keamanan Kunjungan Pos Security';
  static const String defaultCompanyName = 'PT Nusantara Manufaktur';
  static const String defaultSiteLocation = 'Pos Security Gerbang Utama';
  static const int defaultOverstayHours = 4;

  /// Supabase project URL (override anytime via `--dart-define=SUPABASE_URL=...`).
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ctoabxzcqbcksseqcvas.supabase.co',
  );

  /// Supabase publishable client key (override via `--dart-define=SUPABASE_ANON_KEY=...`).
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_dKl24WtOzUhi0vEWEHaiDg_33zTtbem',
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

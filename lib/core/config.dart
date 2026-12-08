/// Backend address for the app.
///
/// Both values are public by design: the publishable key can only read
/// published catalogue rows (row level security). The secret key never goes
/// in the app; it stays in lib/ledark.ini (git-ignored) and Supabase.
abstract final class Config {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://nkvdcpjhlfbzkxpktjlb.supabase.co',
  );
  static const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_vKXenZo3WgEai39C-PGQdA_f4gTDnvA',
  );

  /// How old the downloaded catalogue may get before the app asks for a fresh one.
  static const catalogMaxAge = Duration(hours: 1);
}

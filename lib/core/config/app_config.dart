/// Configuration globale de l'application (URL et clé publique Supabase).
///
/// Utilise uniquement la clé publique (publishable/anon) et ne contient
/// aucune clé secrète `service_role`.
class AppConfig {
  const AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ypggaiucpwatwglatgkp.supabase.co',
  );

  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_iOFe4pZ-zCXKo8bICC7xmA_ye_0h_wb',
  );
}

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_config.dart';

/// Service de base pour centraliser l'initialisation et l'accès à Supabase.
class SupabaseService {
  const SupabaseService._();

  static bool _initialized = false;

  static bool get isInitialized => _initialized;

  static Future<void> initialize() async {
    if (_initialized) return;
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabasePublishableKey,
    );
    _initialized = true;
  }

  static SupabaseClient get client => Supabase.instance.client;
}

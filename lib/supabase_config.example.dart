import 'package:flutter/foundation.dart';

class SupabaseConfig {
  static const String url = 'COLOQUE_A_URL_DO_SUPABASE_AQUI';
  static const String anonKey = 'COLOQUE_A_ANON_KEY_AQUI';

  static String get authRedirectTo {
    if (kIsWeb) {
      return '${Uri.base.origin}/#/auth-callback';
    }
    return 'dueto://auth-callback';
  }
}
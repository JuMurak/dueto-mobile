import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_gate.dart';
import 'supabase_config.dart';
import 'theme.dart';
import 'ui/common/app_feedback.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );

  runApp(const DuetoApp());
}

class DuetoApp extends StatelessWidget {
  const DuetoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dueto',
      debugShowCheckedModeBanner: false,
      theme: DuetoTheme.build(),
      scaffoldMessengerKey: AppFeedback.messengerKey,
      home: const AuthGate(),
    );
  }
}

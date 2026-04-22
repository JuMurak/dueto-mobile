import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'ui/common/app_feedback.dart';
import 'ui/home_page.dart';
import 'ui/login_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _auth = Supabase.instance.client.auth;
  bool _forcedLogoutForUnconfirmedEmail = false;

  bool _isEmailConfirmed(User user) {
    final confirmedAt = user.toJson()['email_confirmed_at'];
    return confirmedAt != null && confirmedAt.toString().isNotEmpty;
  }

  void _signOutUnconfirmedUser() {
    if (_forcedLogoutForUnconfirmedEmail) return;
    _forcedLogoutForUnconfirmedEmail = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _auth.signOut();
      if (!mounted) return;
      AppFeedback.showSuccess(
        context,
        'Confirme seu e-mail antes de acessar o aplicativo.',
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: _auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = _auth.currentSession;
        final user = _auth.currentUser;

        if (session == null || user == null) {
          _forcedLogoutForUnconfirmedEmail = false;
          return const LoginPage();
        }

        if (!_isEmailConfirmed(user)) {
          _signOutUnconfirmedUser();
          return const LoginPage();
        }

        _forcedLogoutForUnconfirmedEmail = false;
        return const HomePage();
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../supabase_config.dart';
import 'common/app_feedback.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _client = Supabase.instance.client;

  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  bool _isLogin = true;
  bool _loading = false;

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  String? _validateEmail(String email) {
    if (email.isEmpty) return 'Preencha o e-mail.';
    if (!_emailRegex.hasMatch(email)) {
      return 'E-mail inválido. Digite um endereço no formato exemplo@dominio.com.';
    }
    return null;
  }

  String? _validatePassword(String pass) {
    if (pass.isEmpty) return 'Preencha a senha.';
    if (!_isLogin && pass.length < 6) {
      return 'A senha deve ter pelo menos 6 caracteres.';
    }
    return null;
  }

  String _mapAuthError(String message) {
    final m = message.toLowerCase();

    if (m.contains('invalid login credentials')) {
      return 'E-mail ou senha incorretos.';
    }
    if (m.contains('email not confirmed')) {
      return 'Seu e-mail ainda não foi confirmado. Verifique sua caixa de entrada.';
    }
    if (m.contains('user already registered')) {
      return 'Já existe uma conta cadastrada com este e-mail.';
    }
    if (m.contains('password should be at least')) {
      return 'A senha deve ter pelo menos 6 caracteres.';
    }
    if (m.contains('unable to validate email address')) {
      return 'E-mail inválido.';
    }
    if (m.contains('redirect url')) {
      return 'A URL de retorno do Supabase não está configurada corretamente.';
    }
    return message;
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim().toLowerCase();
    final pass = _passCtrl.text;

    final emailError = _validateEmail(email);
    if (emailError != null) {
      await AppFeedback.showError(context, message: emailError);
      return;
    }

    final passError = _validatePassword(pass);
    if (passError != null) {
      await AppFeedback.showError(context, message: passError);
      return;
    }

    setState(() => _loading = true);

    try {
      if (_isLogin) {
        await _client.auth.signInWithPassword(
          email: email,
          password: pass,
        );

        if (!mounted) return;
        AppFeedback.showSuccess(context, 'Login efetuado com sucesso!');
      } else {
        await _client.auth.signUp(
          email: email,
          password: pass,
          emailRedirectTo: SupabaseConfig.authRedirectTo,
        );

        if (!mounted) return;
        AppFeedback.showSuccess(
          context,
          'Conta criada. Verifique seu e-mail para confirmar o cadastro.',
        );
      }
    } on AuthException catch (e) {
      if (!mounted) return;
      await AppFeedback.showError(
        context,
        message: _mapAuthError(e.message),
      );
    } catch (e) {
      if (!mounted) return;
      await AppFeedback.showError(
        context,
        message: 'Erro inesperado ao processar a solicitação: $e',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                children: [
                  Image.asset('assets/logoDueto.png', height: 72),
                  const SizedBox(height: 18),
                  Text(
                    _isLogin ? 'Entrar' : 'Criar conta',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'E-mail'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Senha'),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _loading ? null : _submit,
                      child: Text(
                        _loading
                            ? 'Aguarde...'
                            : (_isLogin ? 'Login' : 'Cadastrar'),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () {
                            setState(() {
                              _isLogin = !_isLogin;
                            });
                          },
                    child: Text(
                      _isLogin
                          ? 'Não tem conta? Criar conta'
                          : 'Já tem conta? Fazer login',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

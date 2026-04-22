import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../common/app_feedback.dart';
import '_supabase_helpers.dart';

class CasalPage extends StatefulWidget {
  const CasalPage({super.key});

  @override
  State<CasalPage> createState() => _CasalPageState();
}

class _CasalPageState extends State<CasalPage> {
  final _client = Supabase.instance.client;

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  Color _statusColor(String status) {
    switch (status) {
      case 'aceito':
        return Colors.green;
      case 'rejeitado':
      case 'cancelado':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'aceito':
        return 'Aceito';
      case 'rejeitado':
        return 'Rejeitado';
      case 'cancelado':
        return 'Cancelado';
      default:
        return 'Pendente';
    }
  }

  Future<List<Map<String, dynamic>>> _loadConvites(String email, String uid) async {
    final result = await _client
        .from('convite')
        .select()
        .or('id_remetente.eq.$uid,id_destinatario.eq.$uid,destinatario_email.eq.$email')
        .order('data_envio', ascending: false);

    return (result as List).cast<Map<String, dynamic>>();
  }

  @override
  Widget build(BuildContext context) {
    final email = (_client.auth.currentUser?.email ?? '').trim().toLowerCase();
    final uid = _client.auth.currentUser!.id;

    return Scaffold(
      appBar: AppBar(title: const Text('Gerenciar Casal')),
      body: FutureBuilder<String?>(
        future: getMyCasalId(),
        builder: (context, snapCasal) {
          if (snapCasal.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapCasal.hasError) {
            return Center(
              child: Text('Erro ao carregar vínculo: ${snapCasal.error}'),
            );
          }

          final casalId = snapCasal.data;

          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Card(
                child: ListTile(
                  title: const Text('Status do vínculo'),
                  subtitle: Text(
                    casalId == null
                        ? 'Sem casal vinculado'
                        : 'Casal vinculado com sucesso',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Enviar convite',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: casalId != null
                            ? null
                            : () async {
                                await _enviarConviteDialog(context);
                                if (mounted) setState(() {});
                              },
                        icon: const Icon(Icons.mail),
                        label: const Text('Enviar convite'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Seu e-mail: $email',
                        style: const TextStyle(fontSize: 12),
                      ),
                      if (casalId != null)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Você já está vinculado(a) a um casal.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Convites',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _loadConvites(email, uid),
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snap.hasError) {
                    return Center(
                      child: Text('Erro ao carregar convites: ${snap.error}'),
                    );
                  }

                  final items = snap.data ?? <Map<String, dynamic>>[];

                  if (items.isEmpty) {
                    return const Text('Nenhum convite encontrado.');
                  }

                  return Column(
                    children: items.map((it) {
                      final status = (it['status'] as String? ?? 'pendente').toLowerCase();
                      final cor = _statusColor(status);
                      final souRemetente = it['id_remetente'] == uid;
                      final souDestinatario = it['id_destinatario'] == uid ||
                          ((it['destinatario_email'] ?? '').toString().trim().toLowerCase() == email);

                      final titulo = souRemetente ? 'Convite enviado' : 'Convite recebido';
                      final subtitulo = souRemetente
                          ? 'Para: ${(it['destinatario_email'] ?? '').toString()}'
                          : 'Recebido para: ${(it['destinatario_email'] ?? '').toString()}';

                      return Card(
                        child: ListTile(
                          title: Text(titulo),
                          subtitle: Text(subtitulo),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: cor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: cor),
                            ),
                            child: Text(
                              _statusLabel(status),
                              style: TextStyle(
                                color: cor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          onTap: status == 'pendente'
                              ? () async {
                                  if (souRemetente) {
                                    final ok = await _confirm(
                                      context,
                                      'Cancelar convite?',
                                      'Deseja cancelar este convite?',
                                    );

                                    if (!ok) return;

                                    try {
                                      await _client
                                          .from('convite')
                                          .update({'status': 'cancelado'})
                                          .eq('id_convite', it['id_convite']);

                                      if (!mounted) return;
                                      AppFeedback.showSuccess(context, 'Convite cancelado.');
                                      setState(() {});
                                    } catch (e) {
                                      if (!mounted) return;
                                      await AppFeedback.showError(
                                        context,
                                        message: 'Erro ao cancelar convite: $e',
                                      );
                                    }
                                  } else if (souDestinatario) {
                                    await _responderConviteDialog(context, it);
                                    if (mounted) setState(() {});
                                  }
                                }
                              : null,
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _enviarConviteDialog(BuildContext context) async {
    final emailCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Enviar convite'),
        content: TextField(
          controller: emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'E-mail do parceiro(a)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final destinatarioEmail = emailCtrl.text.trim().toLowerCase();
    final meuEmail = (_client.auth.currentUser?.email ?? '').trim().toLowerCase();

    if (destinatarioEmail.isEmpty) {
      await AppFeedback.showError(context, message: 'Digite um e-mail válido.');
      return;
    }

    if (!_emailRegex.hasMatch(destinatarioEmail)) {
      await AppFeedback.showError(
        context,
        message: 'Digite um e-mail no formato exemplo@dominio.com.',
      );
      return;
    }

    if (destinatarioEmail == meuEmail) {
      await AppFeedback.showError(
        context,
        message: 'Você não pode convidar a si mesmo.',
      );
      return;
    }

    try {
      await _client.rpc(
        'create_convite',
        params: {'p_destinatario_email': destinatarioEmail},
      );

      if (!context.mounted) return;
      AppFeedback.showSuccess(context, 'Convite registrado com sucesso.');
    } on PostgrestException catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(
        context,
        message: e.message,
      );
    } catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(
        context,
        message: 'Erro ao registrar convite: $e',
      );
    }
  }

  Future<void> _responderConviteDialog(
    BuildContext context,
    Map<String, dynamic> convite,
  ) async {
    final acao = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Responder convite'),
        content: const Text('Deseja aceitar ou rejeitar este convite?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('rejeitar'),
            child: const Text('Rejeitar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop('aceitar'),
            child: const Text('Aceitar'),
          ),
        ],
      ),
    );

    if (acao == null) return;

    try {
      if (acao == 'rejeitar') {
        await _client
            .from('convite')
            .update({'status': 'rejeitado'})
            .eq('id_convite', convite['id_convite']);

        if (!context.mounted) return;
        AppFeedback.showSuccess(context, 'Convite rejeitado.');
        return;
      }

      await _client.rpc(
        'accept_convite',
        params: {'p_id_convite': convite['id_convite']},
      );

      if (!context.mounted) return;
      AppFeedback.showSuccess(context, 'Convite aceito com sucesso.');
    } on PostgrestException catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(context, message: e.message);
    } catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(
        context,
        message: 'Erro ao responder convite: $e',
      );
    }
  }

  Future<bool> _confirm(BuildContext context, String titulo, String texto) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Não'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sim'),
          ),
        ],
      ),
    );

    return ok == true;
  }
}

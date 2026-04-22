import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../common/app_feedback.dart';
import '_supabase_helpers.dart';

class TarefasPage extends StatefulWidget {
  const TarefasPage({super.key});

  @override
  State<TarefasPage> createState() => _TarefasPageState();
}

class _TarefasPageState extends State<TarefasPage> {
  final _client = Supabase.instance.client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tarefas')),
      body: FutureBuilder<String?>(
        future: getMyCasalId(),
        builder: (context, snapCasal) {
          final casalId = snapCasal.data;

          if (snapCasal.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (casalId == null) {
            return const Center(
              child: Text('Vincule um casal para usar Tarefas.'),
            );
          }

          return FutureBuilder<List<Map<String, dynamic>>>(
            future: _client
                .from('tarefa')
                .select()
                .eq('id_casal', casalId)
                .order('data', ascending: false),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snap.hasError) {
                return Center(
                  child: Text('Erro ao carregar tarefas: ${snap.error}'),
                );
              }

              final items = (snap.data ?? []).cast<Map<String, dynamic>>();

              final pendentes = items
                  .where(
                    (e) => (e['status'] as String).toLowerCase() != 'concluida',
                  )
                  .toList();

              final concluidas = items
                  .where(
                    (e) => (e['status'] as String).toLowerCase() == 'concluida',
                  )
                  .toList();

              if (items.isEmpty) {
                return const Center(child: Text('Nenhuma tarefa cadastrada.'));
              }

              return ListView(
                children: [
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Pendentes',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  ...pendentes.map((it) => _tile(context, casalId, it)),
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Concluídas',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  ...concluidas.map((it) => _tile(context, casalId, it)),
                ],
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final casalId = await getMyCasalId();

          if (casalId == null) {
            if (!context.mounted) return;
            await AppFeedback.showError(
              context,
              message: 'Vincule um casal antes de usar Tarefas.',
            );
            return;
          }

          await _addOrEdit(context, casalId);

          if (mounted) setState(() {});
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    String casalId,
    Map<String, dynamic> it,
  ) {
    final status = (it['status'] as String).toLowerCase();
    final done = status == 'concluida';

    return Card(
      child: ListTile(
        leading: Icon(
          done ? Icons.check_circle : Icons.radio_button_unchecked,
        ),
        title: Text((it['titulo'] ?? '').toString()),
        subtitle: Text(done ? 'Concluída' : 'Pendente'),
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'toggle') {
              await _toggleStatus(context, it, done);
            } else if (v == 'edit') {
              await _addOrEdit(context, casalId, item: it);
              if (mounted) setState(() {});
            } else if (v == 'del') {
              final ok = await _confirm(context);

              if (!ok) return;

              try {
                await _client
                    .from('tarefa')
                    .delete()
                    .eq('id_tarefa', it['id_tarefa']);

                if (!context.mounted) return;
                AppFeedback.showSuccess(context, 'Tarefa excluída.');

                setState(() {});
              } catch (e) {
                if (!context.mounted) return;
                await AppFeedback.showError(
                  context,
                  message: 'Erro ao excluir tarefa: $e',
                );
              }
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'toggle',
              child: Text(done ? 'Marcar pendente' : 'Marcar concluída'),
            ),
            const PopupMenuItem(value: 'edit', child: Text('Editar')),
            const PopupMenuItem(value: 'del', child: Text('Excluir')),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleStatus(
    BuildContext context,
    Map<String, dynamic> it,
    bool done,
  ) async {
    try {
      await _client.from('tarefa').update({
        'status': done ? 'pendente' : 'concluida',
      }).eq('id_tarefa', it['id_tarefa']);

      if (!context.mounted) return;
      AppFeedback.showSuccess(
        context,
        done
            ? 'Tarefa marcada como pendente.'
            : 'Tarefa marcada como concluída.',
      );

      setState(() {});
    } catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(
        context,
        message: 'Erro ao atualizar tarefa: $e',
      );
    }
  }

  Future<void> _addOrEdit(
    BuildContext context,
    String casalId, {
    Map<String, dynamic>? item,
  }) async {
    final tituloCtrl = TextEditingController(text: item?['titulo'] ?? '');
    String status = (item?['status'] ?? 'pendente').toString();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocalState) => AlertDialog(
          title: Text(item == null ? 'Nova Tarefa' : 'Editar Tarefa'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tituloCtrl,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: status,
                items: const [
                  DropdownMenuItem(
                    value: 'pendente',
                    child: Text('Pendente'),
                  ),
                  DropdownMenuItem(
                    value: 'concluida',
                    child: Text('Concluída'),
                  ),
                ],
                onChanged: (v) {
                  setLocalState(() => status = v ?? 'pendente');
                },
                decoration: const InputDecoration(labelText: 'Status'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;

    final titulo = tituloCtrl.text.trim();

    if (titulo.isEmpty) {
      await AppFeedback.showError(
        context,
        message: 'Informe o título da tarefa.',
      );
      return;
    }

    final uid = _client.auth.currentUser!.id;

    try {
      if (item == null) {
        await _client.from('tarefa').insert({
          'id_casal': casalId,
          'criado_por': uid,
          'titulo': titulo,
          'status': 'pendente',
          'data': utcNowIso(),
        });

        if (!context.mounted) return;
        AppFeedback.showSuccess(context, 'Tarefa cadastrada com sucesso.');
      } else {
        await _client.from('tarefa').update({
          'titulo': titulo,
          'status': status,
        }).eq('id_tarefa', item['id_tarefa']);

        if (!context.mounted) return;
        AppFeedback.showSuccess(context, 'Tarefa atualizada com sucesso.');
      }
    } catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(
        context,
        message: 'Erro ao salvar tarefa: $e',
      );
    }
  }

  Future<bool> _confirm(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar exclusão'),
        content: const Text('Deseja realmente excluir esta tarefa?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Não'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sim'),
          ),
        ],
      ),
    );

    return ok == true;
  }
}
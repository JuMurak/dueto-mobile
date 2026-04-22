import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../common/app_feedback.dart';
import '_supabase_helpers.dart';

class EventosPage extends StatefulWidget {
  const EventosPage({super.key});

  @override
  State<EventosPage> createState() => _EventosPageState();
}

class _EventosPageState extends State<EventosPage> {
  final _client = Supabase.instance.client;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Eventos')),
      body: FutureBuilder<String?>(
        future: getMyCasalId(),
        builder: (context, snapCasal) {
          final casalId = snapCasal.data;
          if (snapCasal.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (casalId == null) {
            return const Center(child: Text('Vincule um casal para usar Eventos.'));
          }

          return FutureBuilder<List<Map<String, dynamic>>>(
            future: _client
                .from('evento')
                .select()
                .eq('id_casal', casalId)
                .order('data', ascending: true),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snap.hasError) {
                return Center(
                  child: Text('Erro ao carregar eventos: ${snap.error}'),
                );
              }

              final items = (snap.data ?? []).cast<Map<String, dynamic>>();
              if (items.isEmpty) {
                return const Center(child: Text('Nenhum evento cadastrado.'));
              }

              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final it = items[i];
                  final data = DateTime.tryParse((it['data'] ?? '').toString());

                  return Card(
                    child: ListTile(
                      title: Text(it['titulo']),
                      subtitle: Text(
                        '${data != null ? '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year}' : 'Sem data'}\n'
                        '${(it['descricao'] ?? '').toString()}',
                      ),
                      isThreeLine: true,
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'edit') {
                            await _addOrEdit(context, casalId, item: it);
                            setState(() {});
                          } else if (v == 'del') {
                            final ok = await _confirm(context);
                            if (ok) {
                              try {
                                await _client
                                    .from('evento')
                                    .delete()
                                    .eq('id_evento', it['id_evento']);

                                if (!context.mounted) return;
                                AppFeedback.showSuccess(
                                  context,
                                  'Evento excluído.',
                                );
                                setState(() {});
                              } catch (e) {
                                if (!context.mounted) return;
                                await AppFeedback.showError(
                                  context,
                                  message: 'Erro ao excluir evento: $e',
                                );
                              }
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Editar')),
                          PopupMenuItem(value: 'del', child: Text('Excluir')),
                        ],
                      ),
                    ),
                  );
                },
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
              message: 'Vincule um casal antes.',
            );
            return;
          }
          await _addOrEdit(context, casalId);
          setState(() {});
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _addOrEdit(
    BuildContext context,
    String casalId, {
    Map<String, dynamic>? item,
  }) async {
    final tituloCtrl = TextEditingController(text: item?['titulo'] ?? '');
    final descCtrl = TextEditingController(text: item?['descricao'] ?? '');

    DateTime dataSelecionada = item?['data'] != null
        ? DateTime.parse(item!['data'])
        : DateTime.now();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocalState) => AlertDialog(
          title: Text(item == null ? 'Novo Evento' : 'Editar Evento'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tituloCtrl,
                decoration: const InputDecoration(labelText: 'Título'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                decoration:
                    const InputDecoration(labelText: 'Descrição (opcional)'),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Data do evento'),
                subtitle: Text(
                  '${dataSelecionada.day.toString().padLeft(2, '0')}/'
                  '${dataSelecionada.month.toString().padLeft(2, '0')}/'
                  '${dataSelecionada.year}',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final escolhida = await showDatePicker(
                    context: context,
                    initialDate: dataSelecionada,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (escolhida != null) {
                    setLocalState(() => dataSelecionada = escolhida);
                  }
                },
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

    if (tituloCtrl.text.trim().isEmpty) {
      await AppFeedback.showError(
        context,
        message: 'Informe o título do evento.',
      );
      return;
    }

    final uid = _client.auth.currentUser!.id;

    try {
      if (item == null) {
        await _client.from('evento').insert({
          'id_casal': casalId,
          'criado_por': uid,
          'titulo': tituloCtrl.text.trim(),
          'descricao': descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
          'data': dataSelecionada.toUtc().toIso8601String(),
        });
      } else {
        await _client.from('evento').update({
          'titulo': tituloCtrl.text.trim(),
          'descricao': descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
          'data': dataSelecionada.toUtc().toIso8601String(),
        }).eq('id_evento', item['id_evento']);
      }

      if (!context.mounted) return;
      AppFeedback.showSuccess(
        context,
        item == null ? 'Evento salvo.' : 'Evento atualizado.',
      );
    } catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(
        context,
        message: 'Erro ao salvar evento: $e',
      );
    }
  }

  Future<bool> _confirm(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar exclusão'),
        content: const Text('Deseja realmente excluir?'),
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
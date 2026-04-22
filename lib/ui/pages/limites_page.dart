import 'package:flutter/material.dart';

import '../common/app_feedback.dart';
import '_supabase_helpers.dart';

class LimitesPage extends StatefulWidget {
  const LimitesPage({super.key});

  @override
  State<LimitesPage> createState() => _LimitesPageState();
}

class _LimitesPageState extends State<LimitesPage> {
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: getMyCasalId(),
      builder: (context, casalSnap) {
        if (casalSnap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final casalId = casalSnap.data;
        if (casalId == null) {
          return const Center(child: Text('Vincule um casal para usar Limites.'));
        }
        return FutureBuilder<DashboardData>(
          future: loadDashboardData(casalId),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(child: Text('Erro ao carregar limites: ${snap.error}'));
            }
            final data = snap.data!;
            final gastosMes = totalsByCategoryForMonth(data.gastos, DateTime.now());
            final limites = data.limites;
            return Column(
              children: [
                Expanded(
                  child: limites.isEmpty
                      ? const Center(child: Text('Nenhum limite cadastrado.'))
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemBuilder: (context, i) {
                            final it = limites[i];
                            final categoria = (it['categoria'] ?? '').toString();
                            final limite = asDouble(it['valor_limite']);
                            final gasto = gastosMes[categoria] ?? 0;
                            final excedeu = gasto > limite;
                            final diferenca = excedeu ? gasto - limite : limite - gasto;
                            final percent = limite <= 0 ? 0.0 : (gasto / limite).toDouble();
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${kCategoriaEmoji[categoria] ?? '•'} $categoria',
                                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () async {
                                            await _addOrEdit(context, casalId, item: it);
                                            if (mounted) setState(() {});
                                          },
                                          icon: const Icon(Icons.edit_outlined),
                                        ),
                                        IconButton(
                                          onPressed: () async {
                                            final ok = await _confirm(context);
                                            if (!ok) return;
                                            try {
                                              await supabase.from('limite_categoria').delete().eq('id_limite', it['id_limite']);
                                              if (!context.mounted) return;
                                              AppFeedback.showSuccess(context, 'Limite excluído.');
                                              setState(() {});
                                            } catch (e) {
                                              if (!context.mounted) return;
                                              await AppFeedback.showError(context, message: 'Erro ao excluir limite: $e');
                                            }
                                          },
                                          icon: const Icon(Icons.delete_outline),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text('Gasto atual: ${brl(gasto)}'),
                                    Text('Limite: ${brl(limite)}'),
                                    const SizedBox(height: 10),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        minHeight: 10,
                                        value: clamp01(percent),
                                        backgroundColor: const Color(0xFFE5E7EB),
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          excedeu ? Colors.red : const Color(0xFF111827),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      excedeu ? 'Excedeu ${brl(diferenca)}' : 'Restam ${brl(diferenca)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: excedeu ? Colors.red : Colors.green,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text('${(percent * 100).toStringAsFixed(0)}% do limite utilizado'),
                                  ],
                                ),
                              ),
                            );
                          },
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemCount: limites.length,
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await _addOrEdit(context, casalId);
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Novo Limite'),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _addOrEdit(BuildContext context, String casalId, {Map<String, dynamic>? item}) async {
    String categoria = (item?['categoria'] ?? kCategoriasFinanceiras.first).toString();
    final valorCtrl = TextEditingController(text: item?['valor_limite']?.toString() ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(item == null ? 'Novo Limite' : 'Editar Limite'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: categoria,
                items: kCategoriasFinanceiras.map((c) => DropdownMenuItem(value: c, child: Text('${kCategoriaEmoji[c] ?? '•'} $c'))).toList(),
                onChanged: (v) => setLocal(() => categoria = v ?? kCategoriasFinanceiras.first),
                decoration: const InputDecoration(labelText: 'Categoria'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: valorCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Valor limite'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final valor = double.tryParse(valorCtrl.text.replaceAll(',', '.'));
    if (valor == null || valor <= 0) {
      await AppFeedback.showError(context, message: 'Informe um valor limite maior que zero.');
      return;
    }

    try {
      if (item == null) {
        await supabase.from('limite_categoria').insert({'id_casal': casalId, 'categoria': categoria, 'valor_limite': valor});
        if (!context.mounted) return;
        AppFeedback.showSuccess(context, 'Limite cadastrado com sucesso.');
      } else {
        await supabase.from('limite_categoria').update({'categoria': categoria, 'valor_limite': valor}).eq('id_limite', item['id_limite']);
        if (!context.mounted) return;
        AppFeedback.showSuccess(context, 'Limite atualizado com sucesso.');
      }
    } catch (e) {
      if (!context.mounted) return;
      final lower = e.toString().toLowerCase();
      await AppFeedback.showError(
        context,
        message: lower.contains('duplicate') || lower.contains('unique')
            ? 'Já existe um limite cadastrado para essa categoria.'
            : 'Erro ao salvar limite: $e',
      );
    }
  }

  Future<bool> _confirm(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar exclusão'),
        content: const Text('Deseja realmente excluir este limite?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Não')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sim')),
        ],
      ),
    );
    return ok == true;
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../common/app_feedback.dart';
import '_supabase_helpers.dart';
import 'dashboard_page.dart' show MonthlyLineChart;
import 'limites_page.dart';

class GastosPage extends StatefulWidget {
  const GastosPage({super.key});

  @override
  State<GastosPage> createState() => _GastosPageState();
}

class _GastosPageState extends State<GastosPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Gastos')),
      body: Column(
        children: [
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Visão Geral')),
                ButtonSegment(value: 1, label: Text('Lista de Gastos')),
                ButtonSegment(value: 2, label: Text('Limites')),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: switch (_tab) {
              0 => _OverviewTab(onChanged: () => setState(() {})),
              1 => _ListTab(onChanged: () => setState(() {})),
              _ => const LimitesPage(),
            },
          ),
        ],
      ),
      floatingActionButton: _tab == 2
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 88),
              child: FloatingActionButton.extended(
                onPressed: () async {
                  await _showAddOrEdit(context);
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.add),
                label: const Text('Novo Gasto'),
              ),
            ),
    );
  }

  Future<void> _showAddOrEdit(BuildContext context, {Map<String, dynamic>? item}) async {
    final casalId = await getMyCasalId();
    if (casalId == null) {
      if (!context.mounted) return;
      await AppFeedback.showError(context, message: 'Vincule um casal antes de usar Gastos.');
      return;
    }

    final tituloCtrl = TextEditingController(text: item?['descricao']?.toString() ?? '');
    final valorCtrl = TextEditingController(text: item?['valor']?.toString() ?? '');
    String categoria = (item?['categoria'] ?? kCategoriasFinanceiras.first).toString();
    DateTime dataSelecionada = item?['data'] != null ? DateTime.parse(item!['data']).toLocal() : DateTime.now();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(item == null ? 'Novo Gasto' : 'Editar Gasto'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: tituloCtrl,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: categoria,
                  items: kCategoriasFinanceiras
                      .map((c) => DropdownMenuItem(value: c, child: Text('${kCategoriaEmoji[c] ?? '•'} $c')))
                      .toList(),
                  onChanged: (v) => setLocal(() => categoria = v ?? kCategoriasFinanceiras.first),
                  decoration: const InputDecoration(labelText: 'Categoria'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: valorCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Valor'),
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Data'),
                  subtitle: Text('${dataSelecionada.day.toString().padLeft(2, '0')}/${dataSelecionada.month.toString().padLeft(2, '0')}/${dataSelecionada.year}'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final escolhida = await showDatePicker(
                      context: context,
                      initialDate: dataSelecionada,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (escolhida != null) setLocal(() => dataSelecionada = escolhida);
                  },
                ),
              ],
            ),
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
    if (tituloCtrl.text.trim().isEmpty) {
      await AppFeedback.showError(context, message: 'Informe uma descrição para o gasto.');
      return;
    }
    if (valor == null || valor <= 0) {
      await AppFeedback.showError(context, message: 'Informe um valor maior que zero.');
      return;
    }

    try {
      final payload = {
        'id_casal': casalId,
        'criado_por': supabase.auth.currentUser!.id,
        'tipo': 'despesa',
        'categoria': categoria,
        'valor': valor,
        'data': dataSelecionada.toUtc().toIso8601String(),
        'descricao': tituloCtrl.text.trim(),
      };
      if (item == null) {
        await supabase.from('registro_financeiro').insert(payload);
      } else {
        await supabase.from('registro_financeiro').update(payload).eq('id_registro', item['id_registro']);
      }
      if (!context.mounted) return;
      AppFeedback.showSuccess(context, item == null ? 'Gasto salvo.' : 'Gasto atualizado.');
    } catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(context, message: 'Erro ao salvar gasto: $e');
    }
  }
}

class _OverviewTab extends StatelessWidget {
  final VoidCallback onChanged;
  const _OverviewTab({required this.onChanged});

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
          return const Center(child: Text('Sem casal vinculado.'));
        }
        return FutureBuilder<List<Map<String, dynamic>>>(
          future: supabase.from('registro_financeiro').select().eq('id_casal', casalId).eq('tipo', 'despesa').order('data'),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(child: Text('Erro ao carregar gastos: ${snap.error}'));
            }
            final rows = List<Map<String, dynamic>>.from(snap.data ?? []);
            final now = DateTime.now();
            final mesAtual = monthTotal(rows, now);
            final mesAnterior = monthTotal(rows, DateTime(now.year, now.month - 1, 1));
            final totalAno = yearTotal(rows, now.year);
            final mediaMensal = totalAno / now.month;
            final byCategory = totalsByCategoryForMonth(rows, now);
            final currentSeries = monthlyTotals(rows, now.year);
            final previousSeries = monthlyTotals(rows, now.year - 1);
            return RefreshIndicator(
              onRefresh: () async => onChanged(),
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _MetricCard(title: 'Mês Atual', value: brl(mesAtual), subtitle: 'Total gasto neste mês', icon: Icons.attach_money),
                      _MetricCard(title: 'Mês Anterior', value: brl(mesAnterior), subtitle: 'Para comparação', icon: Icons.calendar_month),
                      _MetricCard(title: 'Total do Ano', value: brl(totalAno), subtitle: 'Gastos acumulados', icon: Icons.trending_up),
                      _MetricCard(title: 'Média Mensal', value: brl(mediaMensal), subtitle: 'Baseado no ano atual', icon: Icons.auto_graph),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: math.max(320.0, MediaQuery.of(context).size.width - 36).toDouble(),
                        child: _ChartShell(
                          title: 'Gastos Mensais - Comparativo Anual',
                          child: SizedBox(
                            height: 280,
                            child: currentSeries.every((v) => v == 0) && previousSeries.every((v) => v == 0)
                                ? const Center(child: Text('Nenhum gasto encontrado para exibir.'))
                                : MonthlyLineChart(currentYear: currentSeries, previousYear: previousSeries),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: math.max(320.0, MediaQuery.of(context).size.width - 36).toDouble(),
                        child: _ChartShell(
                          title: 'Gastos por Categoria (Mês Atual)',
                          child: SizedBox(
                            height: 320,
                            child: byCategory.isEmpty
                                ? const Center(child: Text('Nenhum gasto encontrado neste mês'))
                                : CategoryPieChart(data: byCategory),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _ListTab extends StatefulWidget {
  final VoidCallback onChanged;
  const _ListTab({required this.onChanged});

  @override
  State<_ListTab> createState() => _ListTabState();
}

class _ListTabState extends State<_ListTab> {
  String _search = '';
  String _categoria = 'Todas categorias';
  String _mesFiltro = 'Todos';

  List<String> get _monthOptions {
    const meses = ['Todos', 'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', 'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'];
    return meses;
  }

  Future<void> _editar(BuildContext context, Map<String, dynamic> item) async {
    final state = context.findAncestorStateOfType<_GastosPageState>();
    await state?._showAddOrEdit(context, item: item);
    setState(() {});
    widget.onChanged();
  }

  Future<void> _excluir(BuildContext context, String idRegistro) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirmar exclusão'),
        content: const Text('Deseja realmente excluir este gasto?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Não')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sim')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supabase.from('registro_financeiro').delete().eq('id_registro', idRegistro);
      if (!context.mounted) return;
      AppFeedback.showSuccess(context, 'Gasto excluído.');
      setState(() {});
      widget.onChanged();
    } catch (e) {
      if (!context.mounted) return;
      await AppFeedback.showError(context, message: 'Erro ao excluir gasto: $e');
    }
  }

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
          return const Center(child: Text('Sem casal vinculado.'));
        }
        return FutureBuilder<List<Map<String, dynamic>>>(
          future: supabase.from('registro_financeiro').select().eq('id_casal', casalId).eq('tipo', 'despesa').order('data', ascending: false),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(child: Text('Erro ao carregar gastos: ${snap.error}'));
            }
            final rows = List<Map<String, dynamic>>.from(snap.data ?? []);
            final filtered = rows.where((row) {
              final descricao = (row['descricao'] ?? '').toString().toLowerCase();
              final categoria = (row['categoria'] ?? '').toString();
              final data = parseDate(row['data']);
              final okSearch = _search.isEmpty || descricao.contains(_search.toLowerCase());
              final okCategoria = _categoria == 'Todas categorias' || categoria == _categoria;
              final okMes = _mesFiltro == 'Todos' || (data != null && data.month == _monthOptions.indexOf(_mesFiltro));
              return okSearch && okCategoria && okMes;
            }).toList();
            return ListView(
              padding: const EdgeInsets.all(12),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 260,
                      child: TextField(
                        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Filtrar pela descrição...'),
                        onChanged: (v) => setState(() => _search = v),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String>(
                        initialValue: _categoria,
                        items: ['Todas categorias', ...kCategoriasFinanceiras]
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (v) => setState(() => _categoria = v ?? 'Todas categorias'),
                        decoration: const InputDecoration(labelText: 'Categoria'),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: DropdownButtonFormField<String>(
                        initialValue: _mesFiltro,
                        items: _monthOptions.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                        onChanged: (v) => setState(() => _mesFiltro = v ?? 'Todos'),
                        decoration: const InputDecoration(labelText: 'Mês'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (filtered.isEmpty)
                  const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Nenhum gasto encontrado.')))
                else
                  ...filtered.map((it) {
                    final valor = asDouble(it['valor']);
                    final data = parseDate(it['data']);
                    return Card(
                      child: ListTile(
                        leading: Text(kCategoriaEmoji[(it['categoria'] ?? '').toString()] ?? '💸', style: const TextStyle(fontSize: 22)),
                        title: Text((it['descricao'] ?? '').toString()),
                        subtitle: Text('${it['categoria']} • ${data == null ? '-' : '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}/${data.year}'}'),
                        trailing: SizedBox(
                          width: 120,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(brl(valor), style: const TextStyle(fontWeight: FontWeight.w700)),
                              PopupMenuButton<String>(
                                onSelected: (v) async {
                                  if (v == 'edit') await _editar(context, it);
                                  if (v == 'del') await _excluir(context, it['id_registro'].toString());
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'edit', child: Text('Editar')),
                                  PopupMenuItem(value: 'del', child: Text('Excluir')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  const _MetricCard({required this.title, required this.value, required this.subtitle, required this.icon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(subtitle),
          ]),
        ),
      ),
    );
  }
}

class _ChartShell extends StatelessWidget {
  final String title;
  final Widget child;
  const _ChartShell({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          child,
        ]),
      ),
    );
  }
}

class CategoryPieChart extends StatelessWidget {
  final Map<String, double> data;
  const CategoryPieChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final entries = data.entries.toList();
    final total = entries.fold<double>(0, (sum, e) => sum + e.value);
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: CustomPaint(
            size: const Size.square(220),
            painter: _PiePainter(
              slices: [
                for (int i = 0; i < entries.length; i++)
                  PieSlice(label: entries[i].key, value: entries[i].value, colorIndex: normalizedPaletteIndex(i)),
              ],
            ),
          ),
        ),
        Expanded(
          flex: 2,
          child: ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemBuilder: (context, i) {
              final entry = entries[i];
              final pct = total == 0 ? 0 : (entry.value / total) * 100;
              final color = Color(kChartPalette[normalizedPaletteIndex(i)]);
              return Row(
                children: [
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(entry.key)),
                  Text('${pct.toStringAsFixed(0)}%'),
                ],
              );
            },
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemCount: entries.length,
          ),
        ),
      ],
    );
  }
}

class _PiePainter extends CustomPainter {
  final List<PieSlice> slices;
  _PiePainter({required this.slices});

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) return;
    final rect = Rect.fromCircle(center: Offset(size.width / 2, size.height / 2), radius: math.min(size.width, size.height) / 2 - 8);
    double start = -math.pi / 2;
    for (final slice in slices) {
      final paint = Paint()..style = PaintingStyle.fill..color = Color(kChartPalette[slice.colorIndex]);
      final sweep = (slice.value / total) * math.pi * 2;
      canvas.drawArc(rect, start, sweep.toDouble(), true, paint);
      start += sweep;
    }
    final hole = Paint()..color = Colors.white;
    canvas.drawCircle(rect.center, rect.width * 0.22, hole);
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) => oldDelegate.slices != slices;
}

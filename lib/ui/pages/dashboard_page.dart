import 'dart:math' as math;

import 'package:flutter/material.dart';

import '_supabase_helpers.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: FutureBuilder<String?>(
        future: getMyCasalId(),
        builder: (context, casalSnap) {
          if (casalSnap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final casalId = casalSnap.data;
          if (casalId == null) {
            return const Center(child: Text('Vincule um casal para visualizar o dashboard.'));
          }
          return FutureBuilder<DashboardData>(
            future: loadDashboardData(casalId),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(child: Text('Erro ao carregar dashboard: ${snap.error}'));
              }
              final data = snap.data!;
              final now = DateTime.now();
              final gastosMes = monthTotal(data.gastos, now);
              final pendentes = data.tarefas.where((t) => (t['status'] ?? '').toString().toLowerCase() != 'concluida').length;
              final proximosEventos = data.eventos.where((e) {
                final d = parseDate(e['data']);
                return d != null && !d.isBefore(DateTime(now.year, now.month, now.day));
              }).length;
              final currentYear = monthlyTotals(data.gastos, now.year);
              final previousYear = monthlyTotals(data.gastos, now.year - 1);
              return RefreshIndicator(
                onRefresh: () async => setState(() {}),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'Aqui está um resumo do que você tem para hoje.',
                      style: TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _SummaryCard(
                          title: 'Tarefas',
                          value: '$pendentes',
                          subtitle: pendentes == 0 ? 'Nenhuma tarefa pendente' : '$pendentes pendente(s)',
                          icon: Icons.check_box_outlined,
                        ),
                        _SummaryCard(
                          title: 'Próximos Eventos',
                          value: '$proximosEventos',
                          subtitle: proximosEventos == 0 ? 'Nenhum evento próximo' : '$proximosEventos evento(s)',
                          icon: Icons.event_outlined,
                        ),
                        _SummaryCard(
                          title: 'Gastos do Mês',
                          value: brl(gastosMes),
                          subtitle: 'Total gasto este mês',
                          icon: Icons.attach_money,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _ChartCard(
                      title: 'Gastos Mensais - Comparativo Anual',
                      child: SizedBox(
                        height: 280,
                        child: currentYear.every((v) => v == 0) && previousYear.every((v) => v == 0)
                            ? const Center(child: Text('Nenhum gasto encontrado para exibir.'))
                            : MonthlyLineChart(currentYear: currentYear, previousYear: previousYear),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon),
              const SizedBox(height: 12),
              Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(subtitle),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _ChartCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF7C3AED))),
            const SizedBox(height: 16),
            child,
          ],
        ),
      ),
    );
  }
}

class MonthlyLineChart extends StatelessWidget {
  final List<double> currentYear;
  final List<double> previousYear;

  const MonthlyLineChart({super.key, required this.currentYear, required this.previousYear});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          size: Size(constraints.maxWidth, constraints.maxHeight),
          painter: _MonthlyLinePainter(currentYear: currentYear, previousYear: previousYear),
        );
      },
    );
  }
}

class _MonthlyLinePainter extends CustomPainter {
  final List<double> currentYear;
  final List<double> previousYear;

  _MonthlyLinePainter({required this.currentYear, required this.previousYear});

  @override
  void paint(Canvas canvas, Size size) {
    const months = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];
    const leftPad = 42.0;
    const rightPad = 16.0;
    const topPad = 12.0;
    const bottomPad = 36.0;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;
    final maxY = math.max(1.0, [...currentYear, ...previousYear].fold<double>(0, math.max)).toDouble();

    final axisPaint = Paint()..color = const Color(0xFFE5E7EB)..strokeWidth = 1;
    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (int i = 0; i < 4; i++) {
      final yValue = maxY * (1 - i / 3);
      final y = topPad + chartH * i / 3;
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + chartW, y), axisPaint);
      textPainter.text = TextSpan(text: brl(yValue).replaceAll(',00', ''), style: const TextStyle(fontSize: 10, color: Colors.black54));
      textPainter.layout();
      textPainter.paint(canvas, Offset(0, y - 6));
    }

    void drawSeries(List<double> values, Color color) {
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      final dotPaint = Paint()..color = color;
      final path = Path();
      for (int i = 0; i < values.length; i++) {
        final x = leftPad + (i * chartW / 11);
        final y = topPad + chartH - ((values[i] / maxY) * chartH);
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
      for (int i = 0; i < values.length; i++) {
        final x = leftPad + (i * chartW / 11);
        final y = topPad + chartH - ((values[i] / maxY) * chartH);
        canvas.drawCircle(Offset(x, y), 3, dotPaint);
      }
    }

    drawSeries(currentYear, const Color(0xFF8B5CF6));
    drawSeries(previousYear, const Color(0xFFEC4899));

    for (int i = 0; i < months.length; i++) {
      final x = leftPad + (i * chartW / 11);
      textPainter.text = TextSpan(text: months[i], style: const TextStyle(fontSize: 10, color: Colors.black54));
      textPainter.layout();
      textPainter.paint(canvas, Offset(x - textPainter.width / 2, size.height - 20));
    }

    _legend(canvas, Offset(50, size.height - 6), const Color(0xFF8B5CF6), '${DateTime.now().year}');
    _legend(canvas, Offset(130, size.height - 6), const Color(0xFFEC4899), '${DateTime.now().year - 1}');
  }

  void _legend(Canvas canvas, Offset offset, Color color, String label) {
    final paint = Paint()..color = color;
    canvas.drawCircle(offset, 5, paint);
    final tp = TextPainter(
      text: TextSpan(text: label, style: const TextStyle(fontSize: 11, color: Colors.black54)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(offset.dx + 10, offset.dy - 6));
  }

  @override
  bool shouldRepaint(covariant _MonthlyLinePainter oldDelegate) =>
      oldDelegate.currentYear != currentYear || oldDelegate.previousYear != previousYear;
}

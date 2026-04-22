import 'dart:math' as math;

import 'package:supabase_flutter/supabase_flutter.dart';

final supabase = Supabase.instance.client;

const List<String> kCategoriasFinanceiras = [
  'Alimentação',
  'Educação',
  'Filhos',
  'Lazer',
  'Moradia',
  'Outros',
  'Pets',
  'Roupas',
  'Saúde',
  'Transporte',
];

const Map<String, String> kCategoriaEmoji = {
  'Alimentação': '🍽️',
  'Educação': '📚',
  'Filhos': '👶',
  'Lazer': '🎮',
  'Moradia': '🏠',
  'Outros': '📦',
  'Pets': '🐕',
  'Roupas': '👗',
  'Saúde': '🩺',
  'Transporte': '🚗',
};

String utcNowIso() => DateTime.now().toUtc().toIso8601String();

String brl(num value) {
  final fixed = value.toStringAsFixed(2);
  final parts = fixed.split('.');
  final inteiro = parts[0];
  final decimal = parts[1];
  final sb = StringBuffer();
  for (int i = 0; i < inteiro.length; i++) {
    final reversedIndex = inteiro.length - i;
    sb.write(inteiro[i]);
    if (reversedIndex > 1 && reversedIndex % 3 == 1) {
      sb.write('.');
    }
  }
  return 'R\$ ${sb.toString()},$decimal';
}

DateTime startOfMonth(DateTime d) => DateTime(d.year, d.month, 1);
DateTime endOfMonth(DateTime d) => DateTime(d.year, d.month + 1, 1);

Future<String?> getMyCasalId() async {
  final result = await supabase.rpc('get_my_casal_id');
  if (result == null) return null;
  return result.toString();
}

DateTime? parseDate(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString())?.toLocal();
}

double asDouble(dynamic value) {
  if (value == null) return 0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().replaceAll(',', '.')) ?? 0;
}

bool isSameMonth(DateTime? a, DateTime b) =>
    a != null && a.year == b.year && a.month == b.month;

List<double> monthlyTotals(
  List<Map<String, dynamic>> rows,
  int year,
) {
  final totals = List<double>.filled(12, 0);
  for (final row in rows) {
    final data = parseDate(row['data']);
    if (data == null || data.year != year) continue;
    totals[data.month - 1] += asDouble(row['valor']);
  }
  return totals;
}

Map<String, double> totalsByCategoryForMonth(
  List<Map<String, dynamic>> rows,
  DateTime month,
) {
  final map = <String, double>{};
  for (final row in rows) {
    final data = parseDate(row['data']);
    if (!isSameMonth(data, month)) continue;
    final categoria = (row['categoria'] ?? 'Outros').toString();
    map[categoria] = (map[categoria] ?? 0) + asDouble(row['valor']);
  }
  final entries = map.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return {for (final e in entries) e.key: e.value};
}

double monthTotal(List<Map<String, dynamic>> rows, DateTime month) {
  return rows.fold<double>(0, (sum, row) {
    final data = parseDate(row['data']);
    if (!isSameMonth(data, month)) return sum;
    return sum + asDouble(row['valor']);
  });
}

double yearTotal(List<Map<String, dynamic>> rows, int year) {
  return rows.fold<double>(0, (sum, row) {
    final data = parseDate(row['data']);
    if (data == null || data.year != year) return sum;
    return sum + asDouble(row['valor']);
  });
}

class DashboardData {
  final List<Map<String, dynamic>> gastos;
  final List<Map<String, dynamic>> tarefas;
  final List<Map<String, dynamic>> eventos;
  final List<Map<String, dynamic>> limites;

  const DashboardData({
    required this.gastos,
    required this.tarefas,
    required this.eventos,
    required this.limites,
  });
}

Future<DashboardData> loadDashboardData(String casalId) async {
  final results = await Future.wait([
    supabase
        .from('registro_financeiro')
        .select()
        .eq('id_casal', casalId)
        .eq('tipo', 'despesa')
        .order('data'),
    supabase.from('tarefa').select().eq('id_casal', casalId).order('data'),
    supabase.from('evento').select().eq('id_casal', casalId).order('data'),
    supabase.from('limite_categoria').select().eq('id_casal', casalId),
  ]);

  return DashboardData(
    gastos: List<Map<String, dynamic>>.from(results[0] as List),
    tarefas: List<Map<String, dynamic>>.from(results[1] as List),
    eventos: List<Map<String, dynamic>>.from(results[2] as List),
    limites: List<Map<String, dynamic>>.from(results[3] as List),
  );
}

class PieSlice {
  final String label;
  final double value;
  final int colorIndex;

  const PieSlice({
    required this.label,
    required this.value,
    required this.colorIndex,
  });
}

const List<int> kChartPalette = [
  0xFF8B5CF6,
  0xFFF97316,
  0xFF10B981,
  0xFFEC4899,
  0xFF3B82F6,
  0xFFEAB308,
  0xFF6366F1,
  0xFF14B8A6,
  0xFFEF4444,
  0xFF84CC16,
];

int normalizedPaletteIndex(int index) => index % kChartPalette.length;

double clamp01(num value) => math.max(0.0, math.min(1.0, value.toDouble())).toDouble();

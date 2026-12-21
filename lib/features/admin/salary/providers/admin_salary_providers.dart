import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repository/admin_salary_repository.dart';

final adminSalaryRepositoryProvider = Provider<AdminSalaryRepository>((ref) {
  return AdminSalaryRepository();
});

/// Payroll month being viewed (first day of the month).
final adminSalaryMonthProvider = StateProvider.autoDispose<DateTime>((ref) {
  final n = DateTime.now();
  return DateTime(n.year, n.month);
});

final adminSalaryRowsProvider =
    FutureProvider.autoDispose<List<SalaryRow>>((ref) {
  final m = ref.watch(adminSalaryMonthProvider);
  return ref.watch(adminSalaryRepositoryProvider).fetchMonth(m.month, m.year);
});

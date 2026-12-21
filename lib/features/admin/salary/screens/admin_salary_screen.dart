import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/friendly_error.dart';
import '../../../../shared/models/teacher_salary_model.dart';
import '../../../../shared/widgets/offline_banner.dart';
import '../providers/admin_salary_providers.dart';
import '../repository/admin_salary_repository.dart';

/// Admin payroll: one month at a time. "Generate" creates a record for every
/// active teacher (days present come from GPS attendance); the admin can fix
/// working/present days and mark each teacher paid.
class AdminSalaryScreen extends ConsumerStatefulWidget {
  const AdminSalaryScreen({super.key});

  @override
  ConsumerState<AdminSalaryScreen> createState() => _AdminSalaryScreenState();
}

class _AdminSalaryScreenState extends ConsumerState<AdminSalaryScreen> {
  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  bool _busy = false;

  String _money(num v) => '₹${v.toStringAsFixed(v % 1 == 0 ? 0 : 2)}';

  String _rate(num v) => '₹${v.toStringAsFixed(2)}';

  void _shiftMonth(int delta) {
    final m = ref.read(adminSalaryMonthProvider);
    ref.read(adminSalaryMonthProvider.notifier).state =
        DateTime(m.year, m.month + delta);
  }

  Future<void> _run(Future<String> Function() action) async {
    if (!guardOnline(context, ref)) return;
    setState(() => _busy = true);
    try {
      final msg = await action();
      ref.invalidate(adminSalaryRowsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _generate() async {
    final m = ref.read(adminSalaryMonthProvider);
    await _run(() async {
      final n =
          await ref.read(adminSalaryRepositoryProvider).generate(m.month, m.year);
      return n == 0
          ? 'Payroll is up to date for ${_months[m.month - 1]} ${m.year}'
          : 'Created $n salary record(s) for ${_months[m.month - 1]} ${m.year}';
    });
  }

  Future<void> _editDays(TeacherSalaryModel s) async {
    final working = TextEditingController(text: '${s.workingDays}');
    final present = TextEditingController(text: '${s.presentDays}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit days'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: working,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Working days'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: present,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Days present'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.maroon,
              foregroundColor: AppColors.parchment,
        minimumSize: const Size(0, 44),
            ),
            onPressed: () {
              final w = int.tryParse(working.text.trim());
              final p = int.tryParse(present.text.trim());
              if (w == null || p == null || w < 1 || w > 31 || p < 0 || p > w) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Working days 1-31; present days cannot exceed it'),
                  ),
                );
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await ref.read(adminSalaryRepositoryProvider).setDays(
            id: s.id,
            workingDays: int.parse(working.text.trim()),
            presentDays: int.parse(present.text.trim()),
          );
      return 'Days updated';
    });
  }

  Future<void> _markPaid(SalaryRow row) async {
    final s = row.salary!;
    var method = 'cash';
    final notes = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Pay ${row.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Amount: ${_money(s.earnedSalary)} '
                '(${s.presentDays}/${s.workingDays} days)',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(labelText: 'Payment method'),
                items: AppConstants.paymentMethods.entries
                    .map(
                      (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
                onChanged: (v) => setLocal(() => method = v ?? method),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notes,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.maroon,
                foregroundColor: AppColors.parchment,
        minimumSize: const Size(0, 44),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Mark paid'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await ref.read(adminSalaryRepositoryProvider).markPaid(
            id: s.id,
            method: method,
            date: DateTime.now(),
            notes: notes.text,
          );
      return 'Marked paid: ${row.name}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final month = ref.watch(adminSalaryMonthProvider);
    final rows = ref.watch(adminSalaryRowsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Salary'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(adminSalaryRowsProvider),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _generate,
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.playlist_add_check_rounded),
        label: const Text('Generate payroll'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => _shiftMonth(-1),
                ),
                Text(
                  '${_months[month.month - 1]} ${month.year}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                IconButton(
                  tooltip: 'Next month',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => _shiftMonth(1),
                ),
              ],
            ),
          ),
          Expanded(
            child: rows.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Could not load payroll: ${friendlyError(e)}'),
                ),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return const Center(child: Text('No active teachers yet.'));
                }
                final generated = list.where((r) => r.salary != null);
                final payable =
                    generated.fold<double>(0, (a, r) => a + r.salary!.earnedSalary);
                final paid = generated
                    .where((r) => r.salary!.isPaid)
                    .fold<double>(0, (a, r) => a + r.salary!.earnedSalary);
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _Stat('Payable', _money(payable)),
                            _Stat('Paid', _money(paid)),
                            _Stat('Pending', _money(payable - paid)),
                          ],
                        ),
                      ),
                    ),
                    for (final r in list) _teacherCard(r),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _teacherCard(SalaryRow r) {
    final s = r.salary;
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${r.name}  (${r.teacherCode})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (s != null)
                  Chip(
                    label: Text(
                      s.isPaid ? 'PAID' : 'PENDING',
                      style: TextStyle(
                        color: s.isPaid ? Colors.green.shade800 : Colors.orange.shade900,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: (s.isPaid ? Colors.green : Colors.orange)
                        .withValues(alpha: 0.15),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Monthly salary: ${_money(r.monthlySalary)}'),
            if (s == null)
              Text(
                'Not generated yet - ${r.presentDays} day(s) present so far',
                style: const TextStyle(color: AppColors.lightOutline),
              )
            else ...[
              Text(
                '${_money(s.monthlySalary)} ÷ ${s.workingDays} working days '
                '= ${_rate(s.dailySalary)} per day',
              ),
              Text(
                '${_rate(s.dailySalary)} × ${s.presentDays} ${s.presentDays == 1 ? 'day' : 'days'} present',
              ),
              Text(
                'Earned: ${_money(s.earnedSalary)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (s.isPaid)
                Text(
                  'Paid on ${s.paymentDate ?? '-'} by '
                  '${AppConstants.paymentMethods[s.paymentMethod] ?? s.paymentMethod ?? '-'}',
                ),
              if (!s.isPaid)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: _busy ? null : () => _editDays(s),
                      icon: const Icon(Icons.edit_calendar_rounded),
                      label: const Text('Edit days'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.maroon,
                        foregroundColor: AppColors.parchment,
        minimumSize: const Size(0, 44),
                      ),
                      onPressed: _busy ? null : () => _markPaid(r),
                      child: const Text('Mark paid'),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

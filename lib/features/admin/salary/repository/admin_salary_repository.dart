import 'package:flutter/material.dart' show DateUtils;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../shared/models/teacher_salary_model.dart';

/// One teacher's line on the monthly payroll sheet.
class SalaryRow {
  const SalaryRow({
    required this.teacherUuid,
    required this.teacherCode,
    required this.name,
    required this.monthlySalary,
    required this.presentDays,
    required this.salary,
  });

  final String teacherUuid;
  final String teacherCode;
  final String name;
  final double monthlySalary;

  /// Days marked present in the month (from `teacher_attendance`).
  final int presentDays;

  /// The saved payroll record, or null if not generated yet.
  final TeacherSalaryModel? salary;
}

/// Admin-only payroll access to `teacher_salary` (RLS: admin all).
class AdminSalaryRepository {
  AdminSalaryRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Days in the month excluding Sundays (the institute's default).
  static int defaultWorkingDays(int month, int year) {
    final days = DateUtils.getDaysInMonth(year, month);
    var n = 0;
    for (var d = 1; d <= days; d++) {
      if (DateTime(year, month, d).weekday != DateTime.sunday) n++;
    }
    return n;
  }

  Future<List<SalaryRow>> fetchMonth(int month, int year) async {
    final teachers = await _client
        .from('teacher_profiles')
        .select('id, teacher_id, full_name, monthly_salary, is_active')
        .eq('is_active', true)
        .order('teacher_id');
    final records = await _client
        .from('teacher_salary')
        .select()
        .eq('month', month)
        .eq('year', year);
    final first = DateTime(year, month, 1);
    final last = DateTime(year, month, DateUtils.getDaysInMonth(year, month));
    final att = await _client
        .from('teacher_attendance')
        .select('teacher_id')
        .eq('status', 'present')
        .gte('date', _d(first))
        .lte('date', _d(last));

    final present = <String, int>{};
    for (final a in att as List) {
      final id = a['teacher_id'] as String;
      present[id] = (present[id] ?? 0) + 1;
    }
    final byTeacher = {
      for (final r in records as List)
        r['teacher_id'] as String: TeacherSalaryModel.fromJson(r),
    };

    return (teachers as List).map((t) {
      final id = t['id'] as String;
      return SalaryRow(
        teacherUuid: id,
        teacherCode: t['teacher_id'] as String? ?? '',
        name: t['full_name'] as String? ?? '',
        monthlySalary: (t['monthly_salary'] as num?)?.toDouble() ?? 0,
        presentDays: present[id] ?? 0,
        salary: byTeacher[id],
      );
    }).toList();
  }

  /// Creates a record for every active teacher that has none this month and
  /// refreshes the present-day count of records that are still pending.
  /// Returns how many records were created.
  Future<int> generate(int month, int year) async {
    final rows = await fetchMonth(month, year);
    final working = defaultWorkingDays(month, year);
    var created = 0;
    for (final r in rows) {
      final s = r.salary;
      if (s == null) {
        await _client.from('teacher_salary').insert({
          'teacher_id': r.teacherUuid,
          'month': month,
          'year': year,
          'monthly_salary': r.monthlySalary,
          'working_days': working,
          'present_days': r.presentDays.clamp(0, working),
        });
        created++;
      } else if (!s.isPaid && s.presentDays != r.presentDays) {
        await _client.from('teacher_salary').update({
          'present_days': r.presentDays.clamp(0, s.workingDays),
        }).eq('id', s.id);
      }
    }
    return created;
  }

  Future<void> setDays({
    required String id,
    required int workingDays,
    required int presentDays,
  }) async {
    await _client.from('teacher_salary').update({
      'working_days': workingDays,
      'present_days': presentDays,
    }).eq('id', id);
  }

  Future<void> markPaid({
    required String id,
    required String method,
    required DateTime date,
    String? notes,
  }) async {
    await _client.from('teacher_salary').update({
      'status': 'paid',
      'payment_date': _d(date),
      'payment_method': method,
      'notes': (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
    }).eq('id', id);
  }

  static String _d(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

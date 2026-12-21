import 'package:flutter_test/flutter_test.dart';
import 'package:vidyavardhini_classes/features/admin/salary/repository/admin_salary_repository.dart';

void main() {
  test('default working days exclude Sundays', () {
    // December 2026: 31 days, Sundays on 6, 13, 20, 27 -> 27 working days.
    expect(AdminSalaryRepository.defaultWorkingDays(12, 2026), 27);
    // February 2026: 28 days, 4 Sundays -> 24.
    expect(AdminSalaryRepository.defaultWorkingDays(2, 2026), 24);
  });
}

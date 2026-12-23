import 'package:flutter_test/flutter_test.dart';
import 'package:vidyavardhini_classes/features/student/homework/widgets/homework_submit_section.dart';
import 'package:vidyavardhini_classes/shared/models/content_model.dart';

void main() {
  group('HomeworkSubmissionModel.fromJson', () {
    test('reads the row and its files from the submissions bucket', () {
      final s = HomeworkSubmissionModel.fromJson({
        'id': 'sub-1',
        'homework_id': 'hw-1',
        'student_id': 'stu-1',
        'note': 'Page 2 is the diagram',
        'submitted_at': '2026-12-23T06:30:00+00:00',
        'is_late': true,
        'homework_submission_files': [
          {
            'id': 'f-1',
            'file_url': 'stu-1/123_page1.jpg',
            'file_type': 'image',
            'file_name': 'page1.jpg',
            'file_size': 2048,
          },
        ],
      });

      expect(s.homeworkId, 'hw-1');
      expect(s.studentId, 'stu-1');
      expect(s.note, 'Page 2 is the diagram');
      expect(s.isLate, isTrue);
      expect(s.files, hasLength(1));
      expect(s.files.first.bucket, AttachmentModel.submissionBucket);
      expect(s.files.first.fileUrl, 'stu-1/123_page1.jpg');
    });

    test('missing optional fields fall back safely', () {
      final s = HomeworkSubmissionModel.fromJson({'id': 'sub-2'});
      expect(s.isLate, isFalse);
      expect(s.note, isNull);
      expect(s.files, isEmpty);
    });
  });

  test('SubmissionStatusRow.isDone means an upload exists', () {
    const notDone = SubmissionStatusRow(studentId: 's', name: 'A');
    final done = SubmissionStatusRow(
      studentId: 's',
      name: 'A',
      submission: HomeworkSubmissionModel.fromJson({'id': 'x'}),
    );
    expect(notDone.isDone, isFalse);
    expect(done.isDone, isTrue);
  });

  test('todayIstString is a YYYY-MM-DD date comparable with due dates', () {
    final today = todayIstString();
    expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(today), isTrue);
    expect('2000-01-01'.compareTo(today) < 0, isTrue);
  });
}

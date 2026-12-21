-- 027: (a) a teacher may publish homework/classwork only for a class AND
-- subject the admin assigned; (b) audit triggers for attendance, timetable,
-- announcements and teacher class assignments. Safe to re-run.

-- ── a. subject must match an assignment (case/space-insensitive) ──
DROP POLICY IF EXISTS "homework: teacher own" ON public.homework;
CREATE POLICY "homework: teacher own" ON public.homework FOR ALL
  USING (auth.uid() = teacher_id)
  WITH CHECK (
    auth.uid() = teacher_id
    AND EXISTS (
      SELECT 1 FROM public.teacher_assignments ta
      WHERE ta.teacher_id = auth.uid()
        AND ta.academic_year_id = homework.academic_year_id
        AND ta.board = homework.board AND ta.standard = homework.standard
        AND lower(btrim(ta.subject)) = lower(btrim(homework.subject))
    )
  );

DROP POLICY IF EXISTS "classwork: teacher own" ON public.classwork;
CREATE POLICY "classwork: teacher own" ON public.classwork FOR ALL
  USING (auth.uid() = teacher_id)
  WITH CHECK (
    auth.uid() = teacher_id
    AND EXISTS (
      SELECT 1 FROM public.teacher_assignments ta
      WHERE ta.teacher_id = auth.uid()
        AND ta.academic_year_id = classwork.academic_year_id
        AND ta.board = classwork.board AND ta.standard = classwork.standard
        AND lower(btrim(ta.subject)) = lower(btrim(classwork.subject))
    )
  );

-- ── b. more audit triggers (private.audit_row from 018) ──────────
DO $$
DECLARE
  spec TEXT[];
  specs TEXT[][] := ARRAY[
    ['audit_student_attendance_mark', 'student_attendance', 'INSERT',                      'student_attendance_marked'],
    ['audit_teacher_attendance_mark', 'teacher_attendance', 'INSERT OR UPDATE',            'teacher_attendance'],
    ['audit_announcements',           'announcements',      'INSERT OR UPDATE OR DELETE',  'announcement'],
    ['audit_timetable_slots',         'timetable_slots',    'INSERT OR UPDATE OR DELETE',  'timetable'],
    ['audit_teacher_assignments',     'teacher_assignments','INSERT OR DELETE',            'class_assignment']
  ];
BEGIN
  FOREACH spec SLICE 1 IN ARRAY specs LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS %I ON public.%I', spec[1], spec[2]);
    EXECUTE format(
      'CREATE TRIGGER %I AFTER %s ON public.%I FOR EACH ROW EXECUTE FUNCTION private.audit_row(%L)',
      spec[1], spec[3], spec[2], spec[4]);
  END LOOP;
END $$;

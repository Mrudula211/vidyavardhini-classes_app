-- 029: a teacher can correct TODAY's attendance for their own classes.
--
-- Mark Attendance saves with an upsert on (student_id, date). When a row for
-- that student and day already exists, Postgres turns the insert into an
-- UPDATE, and teachers only had an INSERT policy (migration 018), so
-- re-submitting failed with "new row violates row-level security policy
-- (USING expression)". The app also deletes the old absence reason before
-- writing the new one, and teachers had no DELETE policy on absence_reasons,
-- so a changed reason was silently kept next to the new one.
--
-- Scope, same as the insert rule: the student is enrolled in a class
-- (board + standard) assigned to this teacher in the current academic year.
-- Only today's rows (India time) can be changed; older corrections stay
-- admin-only. The existing audit trigger records every correction.
-- Safe to re-run.

CREATE OR REPLACE FUNCTION public.today_ist()
RETURNS date
LANGUAGE sql
STABLE
SET search_path = ''
AS $$ SELECT (now() AT TIME ZONE 'Asia/Kolkata')::date $$;

REVOKE ALL ON FUNCTION public.today_ist() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.today_ist() TO authenticated;

-- True when the calling teacher is assigned to the student's class this year.
CREATE OR REPLACE FUNCTION public.teacher_teaches_student(p_student_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.student_enrollments se
    JOIN public.academic_years ay
      ON ay.id = se.academic_year_id AND ay.is_current
    JOIN public.teacher_assignments ta
      ON ta.academic_year_id = se.academic_year_id
     AND ta.board = se.board
     AND ta.standard = se.standard
    WHERE se.student_id = p_student_id
      AND ta.teacher_id = auth.uid()
  )
$$;

REVOKE ALL ON FUNCTION public.teacher_teaches_student(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.teacher_teaches_student(uuid) TO authenticated;

-- ── student_attendance: teacher may update today's rows of their classes ──
DROP POLICY IF EXISTS "student_attendance: teacher correct today" ON public.student_attendance;
CREATE POLICY "student_attendance: teacher correct today" ON public.student_attendance
  FOR UPDATE TO authenticated
  USING (
    public.is_active_user()
    AND date = public.today_ist()
    AND public.teacher_teaches_student(student_id)
  )
  WITH CHECK (
    public.is_active_user()
    AND marked_by = auth.uid()
    AND date = public.today_ist()
    AND public.teacher_teaches_student(student_id)
  );

-- ── absence_reasons: teacher may delete the reason on today's rows ──
DROP POLICY IF EXISTS "absence_reasons: teacher delete today" ON public.absence_reasons;
CREATE POLICY "absence_reasons: teacher delete today" ON public.absence_reasons
  FOR DELETE TO authenticated
  USING (
    public.is_active_user()
    AND EXISTS (
      SELECT 1 FROM public.student_attendance sa
      WHERE sa.id = absence_reasons.attendance_id
        AND sa.date = public.today_ist()
        AND public.teacher_teaches_student(sa.student_id)
    )
  );

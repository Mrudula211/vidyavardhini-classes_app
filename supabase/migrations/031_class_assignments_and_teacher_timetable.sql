-- 031: a teacher is assigned a whole CLASS (board + standard, all subjects)
-- for the academic year, and assigned teachers can edit their classes'
-- weekly timetable. The admin keeps full access to every class.
--
--   • teacher_assignments: one row per (teacher, year, board, standard).
--     The old per-subject rows are merged into one row per class and the
--     subject column is no longer used (kept nullable; promote_students in
--     migration 010 still copies it, which is harmless).
--   • homework / classwork: a teacher may publish any subject for a class
--     assigned to them (027's subject match is removed).
--   • timetable_slots: a teacher may add / change / delete slots of a class
--     assigned to them in the current year; the slot's teacher must be
--     empty or a teacher assigned to that class. Admin policy unchanged.
--   • teacher_assignments: a teacher can also see who else is assigned to
--     their classes (needed for the timetable "teacher" dropdown).
-- Safe to re-run.

-- ── 1. one row per class ──────────────────────────────────────
ALTER TABLE public.teacher_assignments ALTER COLUMN subject DROP NOT NULL;

DO $$
DECLARE c record;
BEGIN
  FOR c IN
    SELECT conname FROM pg_constraint
    WHERE conrelid = 'public.teacher_assignments'::regclass AND contype = 'u'
      AND conname <> 'teacher_assignments_class_unique'
  LOOP
    EXECUTE format('ALTER TABLE public.teacher_assignments DROP CONSTRAINT %I', c.conname);
  END LOOP;
END $$;

-- Keep the oldest row of each (teacher, year, board, standard).
DELETE FROM public.teacher_assignments a
USING public.teacher_assignments b
WHERE a.teacher_id = b.teacher_id
  AND a.academic_year_id = b.academic_year_id
  AND a.board = b.board
  AND a.standard = b.standard
  AND (a.created_at, a.id) > (b.created_at, b.id);

UPDATE public.teacher_assignments SET subject = NULL WHERE subject IS NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'teacher_assignments_class_unique'
  ) THEN
    ALTER TABLE public.teacher_assignments
      ADD CONSTRAINT teacher_assignments_class_unique
      UNIQUE (teacher_id, academic_year_id, board, standard);
  END IF;
END $$;

-- ── 2. helpers (SECURITY DEFINER: read assignments without RLS recursion) ──
-- True when the calling teacher is assigned this class in the current year.
CREATE OR REPLACE FUNCTION public.teaches_class(p_board public.board_type, p_standard public.standard_type)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.teacher_assignments ta
    JOIN public.academic_years ay ON ay.id = ta.academic_year_id AND ay.is_current
    WHERE ta.teacher_id = auth.uid()
      AND ta.board = p_board
      AND ta.standard = p_standard
  )
$$;
REVOKE ALL ON FUNCTION public.teaches_class(public.board_type, public.standard_type) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.teaches_class(public.board_type, public.standard_type) TO authenticated;

-- True when p_teacher is assigned this class in the current year.
CREATE OR REPLACE FUNCTION public.class_has_teacher(
  p_board public.board_type, p_standard public.standard_type, p_teacher uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.teacher_assignments ta
    JOIN public.academic_years ay ON ay.id = ta.academic_year_id AND ay.is_current
    WHERE ta.teacher_id = p_teacher
      AND ta.board = p_board
      AND ta.standard = p_standard
  )
$$;
REVOKE ALL ON FUNCTION public.class_has_teacher(public.board_type, public.standard_type, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.class_has_teacher(public.board_type, public.standard_type, uuid) TO authenticated;

-- ── 3. teachers see who else teaches their classes ────────────
DROP POLICY IF EXISTS "teacher_assignments: teacher read same class" ON public.teacher_assignments;
CREATE POLICY "teacher_assignments: teacher read same class" ON public.teacher_assignments
  FOR SELECT TO authenticated
  USING (public.teaches_class(board, standard));

-- ── 4. homework / classwork: any subject of an assigned class ──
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
    )
  );

-- ── 5. timetable: assigned teachers edit their classes ────────
DROP POLICY IF EXISTS "timetable_slots: teacher edit own classes" ON public.timetable_slots;
CREATE POLICY "timetable_slots: teacher edit own classes" ON public.timetable_slots
  FOR ALL TO authenticated
  USING (public.teaches_class(board, standard))
  WITH CHECK (
    public.teaches_class(board, standard)
    AND EXISTS (
      SELECT 1 FROM public.academic_years ay
      WHERE ay.id = academic_year_id AND ay.is_current
    )
    AND (teacher_id IS NULL OR public.class_has_teacher(board, standard, teacher_id))
  );

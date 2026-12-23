-- 030: students upload their homework; done/late is detected automatically.
--
--   • homework_submissions        one row per (homework, student). Creating it
--                                 IS "homework done" - no teacher action.
--                                 is_late is set by a trigger when the upload
--                                 comes after the due date (India time).
--   • homework_submission_files   the uploaded photos / PDFs.
--   • bucket homework-submissions <student_uid>/<timestamp>_<name>, private.
--   • queue_homework_reminders()  pg_cron, daily:
--       17:00 IST  "due today"  to students who have not uploaded yet
--       09:00 IST  "overdue"    for homework that was due yesterday
--     Each student gets each message once per homework (checked in
--     notifications.data), so re-runs never send duplicates.
--
-- Who sees what: a student only their own submissions; a teacher the
-- submissions for their own homework; the admin everything.
-- Needs migration 029 (public.today_ist). Safe to re-run.

-- ── tables ─────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.homework_submissions (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  homework_id  UUID NOT NULL REFERENCES public.homework(id) ON DELETE CASCADE,
  student_id   UUID NOT NULL REFERENCES public.student_profiles(id) ON DELETE CASCADE,
  note         TEXT,
  submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  is_late      BOOLEAN NOT NULL DEFAULT false,
  UNIQUE (homework_id, student_id)
);
CREATE INDEX IF NOT EXISTS homework_submissions_student_idx
  ON public.homework_submissions (student_id);

CREATE TABLE IF NOT EXISTS public.homework_submission_files (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id UUID NOT NULL REFERENCES public.homework_submissions(id) ON DELETE CASCADE,
  file_url      TEXT NOT NULL,
  file_type     file_type NOT NULL,
  file_name     VARCHAR(255) NOT NULL,
  file_size     INTEGER,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS homework_submission_files_sub_idx
  ON public.homework_submission_files (submission_id);

ALTER TABLE public.homework_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.homework_submission_files ENABLE ROW LEVEL SECURITY;

-- ── helpers ────────────────────────────────────────────────
-- True when the calling student is active and in the homework's class.
CREATE OR REPLACE FUNCTION public.student_in_homework_class(p_homework_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.homework h
    JOIN public.academic_years ay ON ay.id = h.academic_year_id AND ay.is_current
    JOIN public.student_profiles sp
      ON sp.id = auth.uid()
     AND sp.status = 'active'
     AND sp.board = h.board
     AND sp.standard = h.standard
    WHERE h.id = p_homework_id AND h.is_active
  )
$$;
REVOKE ALL ON FUNCTION public.student_in_homework_class(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.student_in_homework_class(uuid) TO authenticated;

-- True when the calling teacher owns the homework.
CREATE OR REPLACE FUNCTION public.teacher_owns_homework(p_homework_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.homework h
    WHERE h.id = p_homework_id AND h.teacher_id = auth.uid()
  )
$$;
REVOKE ALL ON FUNCTION public.teacher_owns_homework(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.teacher_owns_homework(uuid) TO authenticated;

-- Server sets the time and the late flag; the app cannot fake either.
CREATE OR REPLACE FUNCTION private.set_submission_late()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  NEW.submitted_at := now();
  NEW.is_late := public.today_ist() > (
    SELECT h.due_date FROM public.homework h WHERE h.id = NEW.homework_id
  );
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION private.set_submission_late() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS homework_submissions_set_late ON public.homework_submissions;
CREATE TRIGGER homework_submissions_set_late
  BEFORE INSERT ON public.homework_submissions
  FOR EACH ROW EXECUTE FUNCTION private.set_submission_late();

-- ── RLS: homework_submissions ──────────────────────────────
DROP POLICY IF EXISTS "homework_submissions: student insert own" ON public.homework_submissions;
CREATE POLICY "homework_submissions: student insert own" ON public.homework_submissions
  FOR INSERT TO authenticated
  WITH CHECK (student_id = auth.uid() AND public.student_in_homework_class(homework_id));

DROP POLICY IF EXISTS "homework_submissions: student read own" ON public.homework_submissions;
CREATE POLICY "homework_submissions: student read own" ON public.homework_submissions
  FOR SELECT TO authenticated
  USING (student_id = auth.uid());

-- A student may take back a submission (to upload again) until the due date.
DROP POLICY IF EXISTS "homework_submissions: student undo before due" ON public.homework_submissions;
CREATE POLICY "homework_submissions: student undo before due" ON public.homework_submissions
  FOR DELETE TO authenticated
  USING (
    student_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.homework h
      WHERE h.id = homework_id AND public.today_ist() <= h.due_date
    )
  );

DROP POLICY IF EXISTS "homework_submissions: teacher read own homework" ON public.homework_submissions;
CREATE POLICY "homework_submissions: teacher read own homework" ON public.homework_submissions
  FOR SELECT TO authenticated
  USING (public.teacher_owns_homework(homework_id));

DROP POLICY IF EXISTS "homework_submissions: admin all" ON public.homework_submissions;
CREATE POLICY "homework_submissions: admin all" ON public.homework_submissions
  FOR ALL TO authenticated
  USING (public.is_admin()) WITH CHECK (public.is_admin());

-- ── RLS: homework_submission_files ─────────────────────────
DROP POLICY IF EXISTS "homework_submission_files: student insert own" ON public.homework_submission_files;
CREATE POLICY "homework_submission_files: student insert own" ON public.homework_submission_files
  FOR INSERT TO authenticated
  WITH CHECK (
    EXISTS (SELECT 1 FROM public.homework_submissions s
            WHERE s.id = submission_id AND s.student_id = auth.uid())
    AND split_part(file_url, '/', 1) = auth.uid()::text
  );

DROP POLICY IF EXISTS "homework_submission_files: read with submission" ON public.homework_submission_files;
CREATE POLICY "homework_submission_files: read with submission" ON public.homework_submission_files
  FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.homework_submissions s
      WHERE s.id = submission_id
        AND (s.student_id = auth.uid() OR public.teacher_owns_homework(s.homework_id))
    )
  );

DROP POLICY IF EXISTS "homework_submission_files: admin all" ON public.homework_submission_files;
CREATE POLICY "homework_submission_files: admin all" ON public.homework_submission_files
  FOR ALL TO authenticated
  USING (public.is_admin()) WITH CHECK (public.is_admin());

-- Same "live users only" guard every other table has (migration 021).
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['homework_submissions', 'homework_submission_files'] LOOP
    EXECUTE format('DROP POLICY IF EXISTS "live users only" ON public.%I', t);
    EXECUTE format(
      'CREATE POLICY "live users only" ON public.%I AS RESTRICTIVE FOR ALL TO authenticated '
      'USING ((SELECT public.is_admin()) OR (SELECT public.is_active_user())) '
      'WITH CHECK ((SELECT public.is_admin()) OR (SELECT public.is_active_user()))', t);
  END LOOP;
END $$;

-- ── storage bucket ─────────────────────────────────────────
INSERT INTO storage.buckets (id, name, public, file_size_limit)
VALUES ('homework-submissions', 'homework-submissions', false, 20971520)
ON CONFLICT (id) DO UPDATE SET public = false, file_size_limit = EXCLUDED.file_size_limit;

-- Path convention: <student_uid>/<timestamp>_<filename>
DROP POLICY IF EXISTS "submissions: student upload own" ON storage.objects;
CREATE POLICY "submissions: student upload own" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'homework-submissions'
    AND (storage.foldername(name))[1] = auth.uid()::text
    AND EXISTS (SELECT 1 FROM public.users WHERE id = auth.uid() AND role = 'student')
  );

DROP POLICY IF EXISTS "submissions: student delete own" ON storage.objects;
CREATE POLICY "submissions: student delete own" ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'homework-submissions'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- Read follows the file rows' own RLS (student owner, teacher of the homework,
-- admin), plus the student's own folder.
DROP POLICY IF EXISTS "submissions: read via row" ON storage.objects;
CREATE POLICY "submissions: read via row" ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id = 'homework-submissions'
    AND (
      (storage.foldername(name))[1] = auth.uid()::text
      OR EXISTS (SELECT 1 FROM public.homework_submission_files f
                 WHERE f.file_url = storage.objects.name)
    )
  );

-- ── automatic reminders ────────────────────────────────────
-- p_kind 'due_today': homework due today, not uploaded yet.
-- p_kind 'overdue'  : homework that was due yesterday, still not uploaded.
-- Returns the number of notifications queued.
CREATE OR REPLACE FUNCTION public.queue_homework_reminders(p_kind text)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_day   date;
  v_count integer := 0;
BEGIN
  IF p_kind = 'due_today' THEN
    v_day := public.today_ist();
  ELSIF p_kind = 'overdue' THEN
    v_day := public.today_ist() - 1;
  ELSE
    RAISE EXCEPTION 'unknown reminder kind %', p_kind;
  END IF;

  INSERT INTO notifications (user_id, title, body, type, data)
  SELECT
    sp.id,
    CASE p_kind WHEN 'due_today' THEN 'Homework due today' ELSE 'Homework overdue' END,
    CASE p_kind
      WHEN 'due_today' THEN h.subject || ': "' || h.title
        || '" is due today. Upload it in the app to mark it done.'
      ELSE 'You did not upload ' || h.subject || ': "' || h.title || '" by '
        || to_char(h.due_date, 'DD Mon') || '. Upload it now.'
    END,
    'homework_' || p_kind,
    jsonb_build_object('homework_id', h.id, 'kind', p_kind)
  FROM homework h
  JOIN academic_years ay ON ay.id = h.academic_year_id AND ay.is_current
  JOIN student_profiles sp
    ON sp.board = h.board AND sp.standard = h.standard AND sp.status = 'active'
  WHERE h.is_active
    AND h.due_date = v_day
    AND NOT EXISTS (
      SELECT 1 FROM homework_submissions s
      WHERE s.homework_id = h.id AND s.student_id = sp.id
    )
    AND NOT EXISTS (
      SELECT 1 FROM notifications n
      WHERE n.user_id = sp.id
        AND n.type = 'homework_' || p_kind
        AND n.data ->> 'homework_id' = h.id::text
    );

  GET DIAGNOSTICS v_count = ROW_COUNT;
  RETURN v_count;
END;
$$;
REVOKE ALL ON FUNCTION public.queue_homework_reminders(text) FROM PUBLIC, anon, authenticated;

-- pg_cron runs in UTC (IST = UTC+05:30). cron.schedule upserts by job name.
-- 11:30 UTC = 17:00 IST
SELECT cron.schedule('homework-due-today', '30 11 * * *',
  $$SELECT public.queue_homework_reminders('due_today')$$);
-- 03:30 UTC = 09:00 IST
SELECT cron.schedule('homework-overdue', '30 3 * * *',
  $$SELECT public.queue_homework_reminders('overdue')$$);

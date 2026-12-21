-- 028: a teacher in a chat can see the STUDENT'S NAME (nothing else).
--
-- student_profiles is private. A teacher who is not assigned to a student's
-- class (but was asked a doubt by that student) saw "Student" instead of the
-- name. This adds a name-only mirror, readable only by: the student
-- themself, the admin, and a teacher who shares a chat room with them.
-- Safe to re-run.

CREATE TABLE IF NOT EXISTS public.student_directory (
  id         UUID PRIMARY KEY REFERENCES public.student_profiles(id) ON DELETE CASCADE,
  student_id VARCHAR(10) NOT NULL,
  full_name  VARCHAR(100) NOT NULL
);

ALTER TABLE public.student_directory ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "student_directory: scoped read" ON public.student_directory;
CREATE POLICY "student_directory: scoped read" ON public.student_directory
  FOR SELECT TO authenticated
  USING (
    id = auth.uid()
    OR public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.chat_rooms cr
      WHERE cr.student_id = student_directory.id AND cr.teacher_id = auth.uid()
    )
  );
-- No write policies: only the sync trigger below writes here.

INSERT INTO public.student_directory (id, student_id, full_name)
SELECT id, student_id, full_name FROM public.student_profiles
ON CONFLICT (id) DO UPDATE
  SET student_id = EXCLUDED.student_id, full_name = EXCLUDED.full_name;

CREATE OR REPLACE FUNCTION public.sync_student_directory()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.student_directory (id, student_id, full_name)
  VALUES (NEW.id, NEW.student_id, NEW.full_name)
  ON CONFLICT (id) DO UPDATE
    SET student_id = EXCLUDED.student_id, full_name = EXCLUDED.full_name;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS sync_student_directory ON public.student_profiles;
CREATE TRIGGER sync_student_directory
  AFTER INSERT OR UPDATE ON public.student_profiles
  FOR EACH ROW EXECUTE FUNCTION public.sync_student_directory();

-- Second foreign key so PostgREST can embed the directory from chat_rooms.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'chat_rooms_student_directory_fk') THEN
    ALTER TABLE public.chat_rooms
      ADD CONSTRAINT chat_rooms_student_directory_fk
      FOREIGN KEY (student_id) REFERENCES public.student_directory(id);
  END IF;
END $$;

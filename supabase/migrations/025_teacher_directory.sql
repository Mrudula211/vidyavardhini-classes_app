-- 025: let students (and everyone signed in) see teacher NAMES only.
--
-- teacher_profiles stays private (salary, email, date of birth). This adds
-- a small mirror table with just id / teacher_id / full_name / is_active,
-- kept in sync by a trigger, and points the foreign keys of the tables the
-- app joins to for a teacher name (homework, classwork, timetable_slots,
-- chat_rooms) at it so those joins work for students too.

CREATE TABLE IF NOT EXISTS public.teacher_directory (
  id         UUID PRIMARY KEY REFERENCES public.teacher_profiles(id) ON DELETE CASCADE,
  teacher_id VARCHAR(10) NOT NULL,
  full_name  VARCHAR(100) NOT NULL,
  is_active  BOOLEAN NOT NULL DEFAULT true
);

ALTER TABLE public.teacher_directory ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "teacher_directory: signed-in read" ON public.teacher_directory;
CREATE POLICY "teacher_directory: signed-in read" ON public.teacher_directory
  FOR SELECT TO authenticated USING (true);
-- No INSERT/UPDATE/DELETE policies: only the sync trigger below writes here.

INSERT INTO public.teacher_directory (id, teacher_id, full_name, is_active)
SELECT id, teacher_id, full_name, is_active FROM public.teacher_profiles
ON CONFLICT (id) DO UPDATE
  SET teacher_id = EXCLUDED.teacher_id,
      full_name  = EXCLUDED.full_name,
      is_active  = EXCLUDED.is_active;

CREATE OR REPLACE FUNCTION public.sync_teacher_directory()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.teacher_directory (id, teacher_id, full_name, is_active)
  VALUES (NEW.id, NEW.teacher_id, NEW.full_name, NEW.is_active)
  ON CONFLICT (id) DO UPDATE
    SET teacher_id = EXCLUDED.teacher_id,
        full_name  = EXCLUDED.full_name,
        is_active  = EXCLUDED.is_active;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS sync_teacher_directory ON public.teacher_profiles;
CREATE TRIGGER sync_teacher_directory
  AFTER INSERT OR UPDATE ON public.teacher_profiles
  FOR EACH ROW EXECUTE FUNCTION public.sync_teacher_directory();

-- Second foreign key on each table so PostgREST can embed the directory.
DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['homework', 'classwork', 'timetable_slots', 'chat_rooms'] LOOP
    IF to_regclass('public.' || t) IS NOT NULL
       AND NOT EXISTS (
         SELECT 1 FROM pg_constraint
         WHERE conname = t || '_teacher_directory_fk'
       ) THEN
      EXECUTE format(
        'ALTER TABLE public.%I ADD CONSTRAINT %I FOREIGN KEY (teacher_id) REFERENCES public.teacher_directory(id)',
        t, t || '_teacher_directory_fk');
    END IF;
  END LOOP;
END $$;

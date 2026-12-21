-- 026: let a student start a chat with a teacher.
--
-- The "student create" policy checked public.users for an active teacher,
-- but a student cannot read other people's users rows (RLS), so the check
-- always failed and no chat room could be created. Check the name-only
-- teacher_directory (readable by everyone signed in) instead.

DROP POLICY IF EXISTS "chat_rooms: student create" ON public.chat_rooms;
CREATE POLICY "chat_rooms: student create" ON public.chat_rooms FOR INSERT
  WITH CHECK (
    auth.uid() = student_id
    AND EXISTS (
      SELECT 1 FROM public.teacher_directory d
      WHERE d.id = chat_rooms.teacher_id AND d.is_active
    )
  );

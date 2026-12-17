-- 🔑 كود الموظف لتسجيل البنود — شغّل الملف ده مرة واحدة في Supabase > SQL Editor
-- بيضيف خانتين في جدول البنود: مين سجل البند، ومين آخر واحد عدّله. مش بيغير أي بيانات قديمة.
ALTER TABLE public.entries ADD COLUMN IF NOT EXISTS recorded_by TEXT;
ALTER TABLE public.entries ADD COLUMN IF NOT EXISTS edited_by TEXT;
CREATE INDEX IF NOT EXISTS entries_recorded_by_idx ON public.entries (recorded_by);

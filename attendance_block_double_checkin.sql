-- ══════════════════════════════════════════════════════════════
--  منع تسجيل "حضور" مرتين لنفس الموظف وهو لسه ما سجّلش انصراف
--  صيدلية العصافرة — شغّله مرة واحدة في Supabase → SQL Editor
--  (حماية على مستوى قاعدة البيانات نفسها: حتى لو جهازين ضغطوا في نفس الثانية)
-- ══════════════════════════════════════════════════════════════

-- تحويل date + time (نص) لتوقيت، ويرجّع NULL لو القيمة مش سليمة بدل ما يوقف الإدخال
CREATE OR REPLACE FUNCTION att_dt(d TEXT, t TEXT)
RETURNS TIMESTAMP
LANGUAGE plpgsql IMMUTABLE
AS $$
BEGIN
  RETURN (d || ' ' || t)::timestamp;
EXCEPTION WHEN others THEN
  RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION attendance_block_double_checkin()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  new_dt  TIMESTAMP;
  open_in RECORD;
BEGIN
  IF NEW.type IS DISTINCT FROM 'حضور' THEN
    RETURN NEW;
  END IF;

  new_dt := att_dt(NEW.date, NEW.time);
  IF new_dt IS NULL THEN
    RETURN NEW;
  END IF;

  -- قفل لكل موظف: أي إدخالين متزامنين لنفس الاسم يتنفذوا واحد ورا التاني
  PERFORM pg_advisory_xact_lock(hashtext('attendance:' || coalesce(NEW.name, '')));

  -- فيه حضور لنفس الموظف خلال آخر 16 ساعة ومفيش بعده انصراف؟
  SELECT a.date, a.time INTO open_in
  FROM attendance a
  WHERE a.name = NEW.name
    AND a.type = 'حضور'
    AND a.id <> NEW.id
    AND att_dt(a.date, a.time) BETWEEN new_dt - INTERVAL '16 hours' AND new_dt
    AND NOT EXISTS (
      SELECT 1 FROM attendance o
      WHERE o.name = a.name
        AND o.type = 'انصراف'
        AND att_dt(o.date, o.time) >= att_dt(a.date, a.time)
        AND att_dt(o.date, o.time) <= new_dt
    )
  ORDER BY att_dt(a.date, a.time) DESC
  LIMIT 1;

  IF FOUND THEN
    RAISE EXCEPTION '"%" مسجّل حضور بالفعل الساعة % (%) — سجّل انصراف الأول', NEW.name, open_in.time, open_in.date
      USING ERRCODE = 'P0001';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_attendance_block_double_checkin ON attendance;
CREATE TRIGGER trg_attendance_block_double_checkin
  BEFORE INSERT ON attendance
  FOR EACH ROW
  EXECUTE FUNCTION attendance_block_double_checkin();

-- ✅ انتهى

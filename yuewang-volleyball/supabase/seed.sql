-- =====================================================================
-- 示範資料：場地、未來三週的零打場次、一筆包場、一筆維修封鎖
--
-- 執行方式：先執行 migrations/ 裡的檔案，再到 SQL Editor 貼上這份 → Run
-- 日期以「執行當天」為基準自動產生，重新執行前請先清空 sessions 與 rentals。
-- =====================================================================

insert into public.courts (id, name, description, sort_order) values
  (1, 'A 場', '主場地，木質地板，觀眾席旁', 1),
  (2, 'B 場', '標準場地，適合新手場與一般場', 2),
  (3, 'C 場', '靠窗場地，平日白天自然光', 3);

-- 零打場次（台北時間）
--   一、三、五 19:00–22:00：A 場一般場、B 場新手場
--   二、四     19:00–22:00：A 場一般場
--   六、日     14:00–17:00：A 場一般場、B 場新手場
--   六         09:00–12:00：C 場新手場
-- 每場男女各 9 人、滿 12 人成團、每人 NT$250
with days as (
  select d::date as day, extract(isodow from d)::int as dow
  from generate_series(
    date_trunc('week', now() at time zone 'Asia/Taipei'),
    date_trunc('week', now() at time zone 'Asia/Taipei') + interval '20 days',
    interval '1 day'
  ) as d
),
plan (court_id, level, dows, start_hour, end_hour) as (
  values
    (1::smallint, 'general',  array[1,2,3,4,5], 19, 22),
    (2::smallint, 'beginner', array[1,3,5],     19, 22),
    (1::smallint, 'general',  array[6,7],       14, 17),
    (2::smallint, 'beginner', array[6,7],       14, 17),
    (3::smallint, 'beginner', array[6],          9, 12)
),
slots as (
  select
    p.court_id,
    p.level,
    (d.day + make_interval(hours => p.start_hour)) at time zone 'Asia/Taipei' as starts_at,
    (d.day + make_interval(hours => p.end_hour))   at time zone 'Asia/Taipei' as ends_at
  from days d
  join plan p on d.dow = any (p.dows)
)
insert into public.sessions (court_id, starts_at, ends_at, level, price, male_cap, female_cap, min_players, opens_at)
select court_id, starts_at, ends_at, level, 250, 9, 9, 12, public.default_opens_at(starts_at)
from slots
order by starts_at, court_id;

-- 下週三 C 場 08:00–12:00 地板保養（封鎖）
insert into public.rentals (court_id, starts_at, ends_at, kind, note)
select 3,
  (date_trunc('week', now() at time zone 'Asia/Taipei') + interval '9 days 8 hours')  at time zone 'Asia/Taipei',
  (date_trunc('week', now() at time zone 'Asia/Taipei') + interval '9 days 12 hours') at time zone 'Asia/Taipei',
  'block', '地板保養';

-- 下週六 C 場 18:00–21:00 公司包場（球館人員代為登記，沒有綁定會員）
insert into public.rentals (court_id, starts_at, ends_at, kind, price, paid, note)
select 3,
  (date_trunc('week', now() at time zone 'Asia/Taipei') + interval '12 days 18 hours') at time zone 'Asia/Taipei',
  (date_trunc('week', now() at time zone 'Asia/Taipei') + interval '12 days 21 hours') at time zone 'Asia/Taipei',
  'rental', 2700, true, '公司包場（示範資料）';

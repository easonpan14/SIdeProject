-- 階段 1 測試：資料表、防止時段重疊、權限規則（RLS）
-- 常見錯誤碼：23P01 時段重疊、42501 沒有權限、23514 資料格式不符、23505 重複資料
-- @test seed counts => ok [{"courts":3,"rentals":2}]
select (select count(*)::int from courts) courts, (select count(*)::int from rentals) rentals;
-- @test sessions seeded (3 weeks) => ok
select count(*)::int n from sessions having count(*) = 3 * (5+3+2+2+1);
-- @test profiles auto-created => ok [{"n":3}]
select count(*)::int n from profiles;
-- @test default_opens_at Mon 2026-12-14 19:00 -> Fri 12-04 08:00 => ok [{"v":"2026-12-04 08:00:00"}]
select (default_opens_at('2026-12-14 19:00+08') at time zone 'Asia/Taipei')::text v;
-- @test overlap rental vs session rejected => error:23P01
insert into rentals (court_id, starts_at, ends_at) select court_id, starts_at + interval '1 hour', ends_at + interval '1 hour' from sessions order by id limit 1;
-- @test adjacent rental allowed => ok
insert into rentals (court_id, starts_at, ends_at) select court_id, ends_at, ends_at + interval '1 hour' from sessions order by id limit 1;
-- @test overlapping session vs block rejected => error:23P01
insert into sessions (court_id, starts_at, ends_at, level, price, male_cap, female_cap, min_players, opens_at)
select 3, starts_at, ends_at, 'general', 250, 9, 9, 12, starts_at - interval '7 days' from rentals where kind = 'block';
-- @test cancelled session frees slot => ok
update sessions set status = 'cancelled' where id = (select min(id) from sessions);
insert into rentals (court_id, starts_at, ends_at) select court_id, starts_at, ends_at from sessions where id = (select min(id) from sessions);
-- @test moving session into busy slot rejected => error:23P01
update sessions set starts_at = s2.starts_at, ends_at = s2.ends_at
from (select starts_at, ends_at from sessions where court_id = 1 order by id offset 1 limit 1) s2
where id = (select min(id) from sessions where court_id = 1);
-- @test anon get_sessions shows counts => ok "male_confirmed":2
set local role anon; select male_confirmed, female_confirmed, waitlist_count from get_sessions(now() - interval '7 days', now() + interval '21 days') where male_confirmed > 0;
-- @test anon get_sessions range > 31 days returns nothing => ok
set local role anon; select count(*) n from get_sessions(now(), now() + interval '60 days') having count(*) = 0;
-- @test anon get_court_occupancy kinds => ok
set local role anon; select kind, count(*) from get_court_occupancy(now() - interval '7 days', now() + interval '21 days') group by kind having count(*) > 0;
-- @test anon reads courts and sessions => ok
set local role anon; select count(*) from courts; select count(*) from sessions;
-- @test anon cannot read profiles => error:42501
set local role anon; select * from profiles;
-- @test anon cannot read signups => error:42501
set local role anon; select * from signups;
-- @test anon cannot read court_occupancy => error:42501
set local role anon; select * from court_occupancy;
-- @test anon cannot call is_staff => error:42501
set local role anon; select is_staff();
-- @test user A sees only own profile => ok [{"n":1}]
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); select count(*)::int n from profiles;
-- @test user A sees only own signup => ok [{"n":1}]
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); select count(*)::int n from signups;
-- @test user A cannot see court_occupancy table => error:42501
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); select * from court_occupancy;
-- @test user A updates own phone => ok [{"phone":"0912345678"}]
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); update profiles set phone = '0912345678', display_name = '小安' where id = auth.uid() returning phone;
-- @test invalid phone rejected => error:23514
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); update profiles set phone = '12345' where id = auth.uid();
-- @test user A cannot make self staff => error:42501
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); update profiles set role = 'staff' where id = auth.uid();
-- @test user A cannot clear own ban => error:42501
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); update profiles set banned_until = null where id = auth.uid();
-- @test user A update of B profile affects 0 rows => ok []
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); update profiles set phone = '0900000000' where id = '00000000-0000-0000-0000-00000000000b' returning id;
-- @test user A cannot insert signup directly => error:42501
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); insert into signups (session_id, user_id, male_count, status) select min(id), auth.uid(), 1, 'confirmed' from sessions;
-- @test user A cannot mark attendance => ok []
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); update signups set attendance = 'present' returning id;
-- @test user A cannot create session => error:42501
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); insert into sessions (court_id, starts_at, ends_at, level, price, male_cap, female_cap, min_players, opens_at) values (3, '2030-01-01 10:00+08', '2030-01-01 12:00+08', 'general', 250, 9, 9, 12, '2029-12-20');
-- @test user A cannot create rental directly => error:42501
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); insert into rentals (court_id, starts_at, ends_at, user_id) values (3, '2030-01-01 10:00+08', '2030-01-01 12:00+08', auth.uid());
-- @test user A sees no rentals (none own) => ok [{"n":0}]
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); select count(*)::int n from rentals;
-- @test user A delete session affects 0 rows => ok []
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000000a',true); delete from sessions returning id;
-- @test staff sees all profiles => ok [{"n":3}]
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000005f',true); select count(*)::int n from profiles;
-- @test staff sees all signups and rentals => ok [{"s":2,"r":2}]
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000005f',true); select (select count(*)::int from signups) s, (select count(*)::int from rentals) r;
-- @test staff creates session (identity ok) => ok
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000005f',true); insert into sessions (court_id, starts_at, ends_at, level, price, male_cap, female_cap, min_players, opens_at) values (3, '2030-01-01 10:00+08', '2030-01-01 12:00+08', 'general', 250, 9, 9, 12, '2029-12-20') returning id;
-- @test staff creates block rental => ok
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000005f',true); insert into rentals (court_id, starts_at, ends_at, kind, note) values (2, '2030-01-01 10:00+08', '2030-01-01 12:00+08', 'block', 'test') returning id;
-- @test staff marks attendance => ok
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000005f',true); update signups set attendance = 'present' where status = 'confirmed' returning id;
-- @test staff cannot change signup status directly => error:42501
set local role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-00000000005f',true); update signups set status = 'cancelled';
-- @test signup party > 6 rejected => error:23514
insert into signups (session_id, user_id, male_count, female_count, status) select max(id), '00000000-0000-0000-0000-00000000000a', 4, 3, 'confirmed' from sessions;
-- @test duplicate active signup rejected => error:23505
insert into signups (session_id, user_id, male_count, status) select min(id), '00000000-0000-0000-0000-00000000000a', 1, 'waitlisted' from sessions;

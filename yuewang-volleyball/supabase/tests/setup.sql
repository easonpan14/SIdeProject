-- 測試用帳號：一般會員 A、B，球館人員 staff；A 有一筆已預約，B 有一筆候補
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@test'),
  ('00000000-0000-0000-0000-00000000000b', 'b@test'),
  ('00000000-0000-0000-0000-00000000005f', 'staff@test');
update public.profiles set role = 'staff' where id = '00000000-0000-0000-0000-00000000005f';
insert into public.signups (session_id, user_id, male_count, female_count, status)
  select min(id), '00000000-0000-0000-0000-00000000000a', 2, 1, 'confirmed' from public.sessions;
insert into public.signups (session_id, user_id, male_count, female_count, status)
  select min(id), '00000000-0000-0000-0000-00000000000b', 1, 0, 'waitlisted' from public.sessions;

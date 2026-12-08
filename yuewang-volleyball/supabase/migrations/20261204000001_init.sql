-- =====================================================================
-- 躍網排球館 預約系統：資料庫結構（階段 1）
--
-- 執行方式：Supabase 後台 → SQL Editor → 貼上整份 → Run
-- 這份檔案只能在「全新的專案」執行一次；之後的修改會放在新的 migration 檔。
--
-- 內容：
--   1. 資料表：場地、會員資料、零打場次、零打報名、包場／封鎖時段
--   2. 場地佔用表：零打、包場、維修時段放在同一張表，由資料庫保證「同一面場地的時段不會重疊」
--   3. 權限規則（Row Level Security）：誰可以讀、誰可以改
--   4. 公開查詢函式：讓未登入的訪客看空位，但看不到任何人的個資
--
-- 時間一律存成 timestamptz（含時區），顯示時換成台北時間。
-- =====================================================================

-- btree_gist：讓「場地相同 而且 時間重疊」可以寫成一條排除約束（EXCLUDE）
create extension if not exists btree_gist with schema extensions;

-- ---------------------------------------------------------------------
-- 場地
-- ---------------------------------------------------------------------
create table public.courts (
  id          smallint primary key,
  name        text not null,                 -- 例如「A 場」
  description text,
  sort_order  smallint not null default 0,
  is_active   boolean not null default true  -- 停用的場地不會出現在預約畫面
);

comment on table public.courts is '場地。目前 3 面室內排球場。';

-- ---------------------------------------------------------------------
-- 會員資料：每個登入的使用者一筆，id 和 Supabase 的 auth.users 相同
-- ---------------------------------------------------------------------
create table public.profiles (
  id            uuid primary key references auth.users (id) on delete cascade,
  display_name  text check (char_length(display_name) between 1 and 20),
  phone         text check (phone ~ '^09[0-9]{8}$'),   -- 台灣手機號碼，例如 0912345678
  role          text not null default 'customer' check (role in ('customer', 'staff')),
  banned_until  timestamptz,                            -- 缺席停權到什麼時候；null 表示沒有停權
  no_show_count integer not null default 0 check (no_show_count >= 0),
  created_at    timestamptz not null default now()
);

comment on table public.profiles is '會員資料。role = staff 是球館人員。暱稱與電話在第一次報名前必填。';

-- ---------------------------------------------------------------------
-- 零打場次
-- ---------------------------------------------------------------------
create table public.sessions (
  id          bigint generated always as identity primary key,
  court_id    smallint not null references public.courts (id),
  starts_at   timestamptz not null,
  ends_at     timestamptz not null,
  level       text not null check (level in ('beginner', 'general')),  -- 新手場／一般場
  price       integer not null check (price >= 0),                     -- 每人費用（新台幣）
  male_cap    smallint not null check (male_cap >= 0),                 -- 男生名額
  female_cap  smallint not null check (female_cap >= 0),               -- 女生名額
  min_players smallint not null check (min_players >= 1),              -- 成團門檻
  opens_at    timestamptz not null,                                    -- 開放報名的時間
  status      text not null default 'scheduled' check (status in ('scheduled', 'cancelled')),
  cancel_reason text,
  note        text,
  created_at  timestamptz not null default now(),
  check (ends_at > starts_at),
  check (opens_at < starts_at),
  check (min_players <= male_cap + female_cap)
);

create index sessions_starts_at_idx on public.sessions (starts_at);

comment on table public.sessions is '零打場次。每場有男女名額與成團門檻。';

-- ---------------------------------------------------------------------
-- 零打報名：一筆報名可以帶朋友（填男生、女生各幾人）
-- 名額不足時整筆進候補（all-or-nothing），有人取消時依報名順序遞補
-- ---------------------------------------------------------------------
create table public.signups (
  id           bigint generated always as identity primary key,
  session_id   bigint not null references public.sessions (id) on delete cascade,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  male_count   smallint not null default 0 check (male_count >= 0),
  female_count smallint not null default 0 check (female_count >= 0),
  status       text not null check (status in ('confirmed', 'waitlisted', 'cancelled')),
  attendance   text check (attendance in ('present', 'no_show')),  -- 球館人員在現場標記
  created_at   timestamptz not null default now(),                 -- 候補遞補的排序依據
  cancelled_at timestamptz,
  check (male_count + female_count between 1 and 6)
);

-- 同一個人在同一場只能有一筆「有效」報名（取消後可以重新報名）
create unique index signups_one_active_per_user
  on public.signups (session_id, user_id)
  where status <> 'cancelled';

create index signups_user_idx on public.signups (user_id);
create index signups_session_status_idx on public.signups (session_id, status, created_at);

comment on table public.signups is '零打報名。status：confirmed 已預約、waitlisted 候補中、cancelled 已取消。';

-- ---------------------------------------------------------------------
-- 包場與封鎖時段
-- ---------------------------------------------------------------------
create table public.rentals (
  id            bigint generated always as identity primary key,
  court_id      smallint not null references public.courts (id),
  starts_at     timestamptz not null,
  ends_at       timestamptz not null,
  kind          text not null default 'rental' check (kind in ('rental', 'block')),  -- 包場／封鎖（維修、活動）
  user_id       uuid references public.profiles (id) on delete set null,             -- 顧客自己預約的包場才有
  price         integer check (price >= 0),
  status        text not null default 'confirmed' check (status in ('confirmed', 'cancelled')),
  paid          boolean not null default false,
  note          text,
  created_at    timestamptz not null default now(),
  cancelled_at  timestamptz,
  check (ends_at > starts_at)
);

create index rentals_user_idx on public.rentals (user_id);
create index rentals_starts_at_idx on public.rentals (starts_at);

comment on table public.rentals is '包場（kind = rental）與球館封鎖的時段（kind = block）。';

-- ---------------------------------------------------------------------
-- 場地佔用：防止同一面場地的時段重疊
--
-- 零打場次與包場放在不同的表，但佔用的是同一批場地。
-- 這張表由觸發器（trigger）自動維護，每個有效的零打場次或包場對應一筆。
-- 排除約束（EXCLUDE）保證：同一面場地（court_id 相同）的時間區間（during）不會重疊。
-- 兩個人同時按下預約，資料庫只會讓其中一筆成功，另一筆會收到錯誤 23P01。
-- ---------------------------------------------------------------------
create table public.court_occupancy (
  court_id   smallint not null references public.courts (id),
  during     tstzrange not null,
  session_id bigint unique references public.sessions (id) on delete cascade,
  rental_id  bigint unique references public.rentals (id) on delete cascade,
  check (num_nonnulls(session_id, rental_id) = 1),
  constraint court_occupancy_no_overlap
    exclude using gist (court_id with =, during with &&)
);

comment on table public.court_occupancy is '自動維護，請勿手動修改。用來保證同一面場地的時段不重疊。';

-- 零打場次新增或修改時，同步更新佔用表；取消的場次不佔用場地
create function public.sync_session_occupancy()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.court_occupancy where session_id = new.id;
  if new.status = 'scheduled' then
    insert into public.court_occupancy (court_id, during, session_id)
    values (new.court_id, tstzrange(new.starts_at, new.ends_at, '[)'), new.id);
  end if;
  return new;
end;
$$;

create trigger sessions_sync_occupancy
  after insert or update of court_id, starts_at, ends_at, status on public.sessions
  for each row execute function public.sync_session_occupancy();

-- 包場新增或修改時，同步更新佔用表；取消的包場不佔用場地
create function public.sync_rental_occupancy()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.court_occupancy where rental_id = new.id;
  if new.status = 'confirmed' then
    insert into public.court_occupancy (court_id, during, rental_id)
    values (new.court_id, tstzrange(new.starts_at, new.ends_at, '[)'), new.id);
  end if;
  return new;
end;
$$;

create trigger rentals_sync_occupancy
  after insert or update of court_id, starts_at, ends_at, status on public.rentals
  for each row execute function public.sync_rental_occupancy();

-- ---------------------------------------------------------------------
-- 新使用者第一次登入時，自動建立一筆會員資料
-- ---------------------------------------------------------------------
create function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id) values (new.id);
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------
-- 小工具
-- ---------------------------------------------------------------------

-- 目前登入的人是不是球館人員
-- security definer：函式以建立者的權限執行，才能讀 profiles 而不會被 RLS 擋住（避免無限遞迴）
create function public.is_staff()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select role = 'staff' from public.profiles where id = auth.uid()),
    false
  );
$$;

-- 預設開放報名時間：場次所在週的「前一週的前一週」星期五 08:00（台北時間）
-- 例如 12/15（一）那週的場次，在 12/5（五）08:00 開放
create function public.default_opens_at(p_starts_at timestamptz)
returns timestamptz
language sql
immutable
set search_path = ''
as $$
  select (date_trunc('week', p_starts_at at time zone 'Asia/Taipei')
          - interval '10 days' + interval '8 hours') at time zone 'Asia/Taipei';
$$;

-- ---------------------------------------------------------------------
-- 公開查詢：未登入也能呼叫，只回傳名額數字，不回傳任何人的資料
-- ---------------------------------------------------------------------

-- 一段期間內的零打場次與剩餘名額
create function public.get_sessions(p_from timestamptz, p_to timestamptz)
returns table (
  id              bigint,
  court_id        smallint,
  court_name      text,
  starts_at       timestamptz,
  ends_at         timestamptz,
  level           text,
  price           integer,
  male_cap        smallint,
  female_cap      smallint,
  min_players     smallint,
  opens_at        timestamptz,
  status          text,
  male_confirmed  integer,
  female_confirmed integer,
  waitlist_count  integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    s.id, s.court_id, c.name, s.starts_at, s.ends_at, s.level, s.price,
    s.male_cap, s.female_cap, s.min_players, s.opens_at, s.status,
    coalesce(sum(g.male_count)   filter (where g.status = 'confirmed'), 0)::integer,
    coalesce(sum(g.female_count) filter (where g.status = 'confirmed'), 0)::integer,
    count(g.id) filter (where g.status = 'waitlisted')::integer
  from public.sessions s
  join public.courts c on c.id = s.court_id
  left join public.signups g on g.session_id = s.id
  where s.starts_at >= p_from and s.starts_at < p_to
    and p_to - p_from <= interval '31 days'      -- 一次最多查一個月，避免被拿來大量撈資料
  group by s.id, c.name
  order by s.starts_at, s.court_id;
$$;

-- 一段期間內各場地被佔用的時段（給包場空位表用），只說「被佔用」與類型，不說是誰
create function public.get_court_occupancy(p_from timestamptz, p_to timestamptz)
returns table (
  court_id  smallint,
  starts_at timestamptz,
  ends_at   timestamptz,
  kind      text      -- session 零打／rental 包場／block 封鎖
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    o.court_id,
    lower(o.during),
    upper(o.during),
    case
      when o.session_id is not null then 'session'
      else (select r.kind from public.rentals r where r.id = o.rental_id)
    end
  from public.court_occupancy o
  where o.during && tstzrange(p_from, p_to, '[)')
    and p_to - p_from <= interval '31 days'
  order by o.court_id, lower(o.during);
$$;

-- =====================================================================
-- 權限
--
-- Supabase 的前端用兩種身分連資料庫：
--   anon          未登入的訪客
--   authenticated 已登入的使用者
-- 先把所有權限收回，再一項一項開放需要的，避免不小心公開不該公開的資料。
-- =====================================================================

revoke all on all tables in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;

-- 之後新增的資料表與函式也預設不開放，要用時再明確 grant
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;

-- 公開資料：場地、零打場次（場次本身沒有個資）
grant select on public.courts   to anon, authenticated;
grant select on public.sessions to anon, authenticated;

-- 登入後：只能讀資料表，實際能讀到哪些列由下面的 RLS 決定
grant select on public.profiles, public.signups, public.rentals to authenticated;

-- 會員只能改自己的暱稱和電話（不能改 role、停權狀態）
grant update (display_name, phone) on public.profiles to authenticated;

-- 球館人員要能新增、修改場次與包場（RLS 再限制只有 staff 能用）
grant insert, update, delete on public.sessions to authenticated;
grant insert, update, delete on public.rentals  to authenticated;
grant update (attendance) on public.signups to authenticated;

-- 可以呼叫的函式
grant execute on function public.get_sessions(timestamptz, timestamptz)        to anon, authenticated;
grant execute on function public.get_court_occupancy(timestamptz, timestamptz) to anon, authenticated;
grant execute on function public.is_staff()                                    to authenticated;
grant execute on function public.default_opens_at(timestamptz)                 to authenticated;

-- ---------------------------------------------------------------------
-- Row Level Security：每一列資料誰能看、誰能改
-- 開啟 RLS 後，沒有寫 policy 的操作一律拒絕
-- ---------------------------------------------------------------------
alter table public.courts          enable row level security;
alter table public.profiles        enable row level security;
alter table public.sessions        enable row level security;
alter table public.signups         enable row level security;
alter table public.rentals         enable row level security;
alter table public.court_occupancy enable row level security;  -- 沒有 policy：只能透過函式讀

-- 場地：所有人可讀
create policy "courts: anyone can read"
  on public.courts for select
  to anon, authenticated
  using (true);

-- 會員資料：自己的，或球館人員
create policy "profiles: read own or staff"
  on public.profiles for select
  to authenticated
  using (id = (select auth.uid()) or (select public.is_staff()));

create policy "profiles: update own"
  on public.profiles for update
  to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- 零打場次：所有人可讀；只有球館人員能新增、修改、刪除
create policy "sessions: anyone can read"
  on public.sessions for select
  to anon, authenticated
  using (true);

create policy "sessions: staff insert"
  on public.sessions for insert
  to authenticated
  with check ((select public.is_staff()));

create policy "sessions: staff update"
  on public.sessions for update
  to authenticated
  using ((select public.is_staff()))
  with check ((select public.is_staff()));

create policy "sessions: staff delete"
  on public.sessions for delete
  to authenticated
  using ((select public.is_staff()));

-- 零打報名：自己的，或球館人員。
-- 報名、取消要透過之後的函式（階段 4），不開放直接新增
create policy "signups: read own or staff"
  on public.signups for select
  to authenticated
  using (user_id = (select auth.uid()) or (select public.is_staff()));

create policy "signups: staff mark attendance"
  on public.signups for update
  to authenticated
  using ((select public.is_staff()))
  with check ((select public.is_staff()));

-- 包場：自己的，或球館人員。顧客預約包場要透過之後的函式（階段 5）
create policy "rentals: read own or staff"
  on public.rentals for select
  to authenticated
  using (user_id = (select auth.uid()) or (select public.is_staff()));

create policy "rentals: staff insert"
  on public.rentals for insert
  to authenticated
  with check ((select public.is_staff()));

create policy "rentals: staff update"
  on public.rentals for update
  to authenticated
  using ((select public.is_staff()))
  with check ((select public.is_staff()));

create policy "rentals: staff delete"
  on public.rentals for delete
  to authenticated
  using ((select public.is_staff()));

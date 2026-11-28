-- Valley personal library: highlights, saved verses (bookmarks), notes and prayers.
-- Owner: W1-9 (library lane). Paste into Supabase Dashboard -> SQL Editor -> Run,
-- or `supabase db push` if you use the CLI.
--
-- What this file creates:
--   * four tables in the public schema: highlights, bookmarks, notes, prayers
--   * three indexes for the app's list queries
--   * row level security on all four tables, each with one "demo all" policy
--   * grants for the anon and authenticated API roles
--   * full replica identity on highlights and prayers, and both tables added to the
--     supabase_realtime publication, so the app hears changes live
--
-- It is idempotent: every statement checks before it creates, so running it twice is safe and
-- changes nothing the second time. It inserts no rows.
--
-- No agent has run this file. A person (Evan) runs it by hand. Until then the app keeps the
-- library on the phone and shows "Saved on this phone".
--
-- ACCESS IS DEMO-ONLY. Any client holding the anon key can read and write every row in these
-- tables, for every member. member_id is a demo persona id, not an account, and is not checked.
-- With real accounts, replace each "demo all" policy with policies that compare member_id to
-- auth.uid() (and, for group prayers, check group membership).

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------- tables

-- One highlight per verse key. color is lowercase hex without '#', e.g. 'ffec5b'.
create table if not exists public.highlights (
  member_id  uuid        not null,
  version_id int         not null,
  usfm       text        not null,
  color      text        not null check (color ~ '^[0-9a-f]{6}$'),
  updated_at timestamptz not null default now(),
  primary key (member_id, version_id, usfm)
);

-- One saved verse per verse key.
create table if not exists public.bookmarks (
  member_id  uuid        not null,
  version_id int         not null,
  usfm       text        not null,
  created_at timestamptz not null default now(),
  primary key (member_id, version_id, usfm)
);

-- Any number of notes per verse.
create table if not exists public.notes (
  id         uuid        primary key default gen_random_uuid(),
  member_id  uuid        not null,
  version_id int         not null,
  usfm       text        not null,
  body       text        not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Prayers. A private prayer has no group and is never translated. A group prayer belongs to a
-- group and carries machine translations keyed by language code.
create table if not exists public.prayers (
  id           uuid        primary key default gen_random_uuid(),
  member_id    uuid        not null,
  group_id     uuid        null references public.groups(id) on delete cascade,
  verse_ref    text        null,
  lang         text        not null check (lang in ('en', 'zh-Hans', 'ms', 'ta')),
  text         text        not null check (char_length(text) between 1 and 2000),
  translations jsonb       not null default '{}'::jsonb,
  visibility   text        not null default 'private' check (visibility in ('private', 'group')),
  answered     boolean     not null default false,
  created_at   timestamptz not null default now(),
  check (visibility = 'private' or group_id is not null)
);

-- ---------------------------------------------------------------- indexes

create index if not exists notes_member_updated_idx   on public.notes   (member_id, updated_at desc);
create index if not exists prayers_group_created_idx  on public.prayers (group_id, created_at desc);
create index if not exists prayers_member_created_idx on public.prayers (member_id, created_at desc);

-- ---------------------------------------------------------------- RLS (open for demo ONLY)

alter table public.highlights enable row level security;
alter table public.bookmarks  enable row level security;
alter table public.notes      enable row level security;
alter table public.prayers    enable row level security;

drop policy if exists "demo all" on public.highlights;
create policy "demo all" on public.highlights for all to anon, authenticated using (true) with check (true);

drop policy if exists "demo all" on public.bookmarks;
create policy "demo all" on public.bookmarks  for all to anon, authenticated using (true) with check (true);

drop policy if exists "demo all" on public.notes;
create policy "demo all" on public.notes      for all to anon, authenticated using (true) with check (true);

drop policy if exists "demo all" on public.prayers;
create policy "demo all" on public.prayers    for all to anon, authenticated using (true) with check (true);

-- Newer Supabase projects don't auto-grant the API roles access to new public tables.
-- Without these, every app request (and every realtime event) fails with 42501.
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.highlights, public.bookmarks, public.notes, public.prayers
  to anon, authenticated;

-- ---------------------------------------------------------------- realtime

-- Full row images so UPDATE events carry every column. With RLS on, DELETE events still carry
-- only the primary key: highlights (member_id, version_id, usfm) can be checked by member in the
-- app; prayers (id only) are forwarded unfiltered and the app ignores ids it does not hold.
alter table public.highlights replica identity full;
alter table public.prayers    replica identity full;

do $$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'highlights') then
    alter publication supabase_realtime add table public.highlights;
  end if;
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'prayers') then
    alter publication supabase_realtime add table public.prayers;
  end if;
end $$;

-- ---------------------------------------------------------------- reset (commented out; destroys every library row)
-- drop table if exists public.prayers;
-- drop table if exists public.notes;
-- drop table if exists public.bookmarks;
-- drop table if exists public.highlights;

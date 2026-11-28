-- BridgeWord (Valley) — hackathon schema, realtime, and demo seed.
-- Owner: Kynaston. Paste into Supabase Dashboard → SQL Editor → Run,
-- or `supabase db push` if you use the CLI.

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------- tables

create table if not exists public.groups (
  id                uuid primary key default gen_random_uuid(),
  canonical_plan_id text not null,
  name              text not null
);

create table if not exists public.members (
  id           uuid primary key default gen_random_uuid(),
  group_id     uuid not null references public.groups(id) on delete cascade,
  name         text not null,
  primary_lang text not null check (primary_lang in ('en','zh-Hans','ms','ta')),
  heart_lang   text          check (heart_lang   in ('en','zh-Hans','ms','ta'))
);

create table if not exists public.progress (
  member_id    uuid not null references public.members(id) on delete cascade,
  day          int  not null check (day between 1 and 365),
  completed_at timestamptz not null default now(),
  read_lang    text not null,
  primary key (member_id, day)          -- lets the app upsert a check-in
);

create table if not exists public.comments (
  id           uuid primary key default gen_random_uuid(),
  group_id     uuid not null references public.groups(id) on delete cascade,
  day          int  not null,
  verse_ref    text,
  author_id    uuid not null references public.members(id) on delete cascade,
  lang         text not null,
  text         text not null,
  translations jsonb not null default '{}'::jsonb,
  created_at   timestamptz not null default now()
);

create index if not exists comments_group_day_idx on public.comments (group_id, day, created_at);

-- ---------------------------------------------------------------- RLS (open for demo ONLY)

alter table public.groups   enable row level security;
alter table public.members  enable row level security;
alter table public.progress enable row level security;
alter table public.comments enable row level security;

drop policy if exists "demo all" on public.groups;
drop policy if exists "demo all" on public.members;
drop policy if exists "demo all" on public.progress;
drop policy if exists "demo all" on public.comments;

create policy "demo all" on public.groups   for all to anon, authenticated using (true) with check (true);
create policy "demo all" on public.members  for all to anon, authenticated using (true) with check (true);
create policy "demo all" on public.progress for all to anon, authenticated using (true) with check (true);
create policy "demo all" on public.comments for all to anon, authenticated using (true) with check (true);

-- ---------------------------------------------------------------- realtime

-- Full row images so UPDATE events (re-checking a day) carry every column.
alter table public.progress replica identity full;
alter table public.comments replica identity full;

do $$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and tablename = 'progress') then
    alter publication supabase_realtime add table public.progress;
  end if;
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and tablename = 'comments') then
    alter publication supabase_realtime add table public.comments;
  end if;
end $$;

-- ---------------------------------------------------------------- seed (IDs match SeedIDs in CanonicalPlan.swift)

insert into public.groups (id, canonical_plan_id, name) values
  ('11111111-1111-1111-1111-111111111111', 'i-have-a-new-name-7d', 'Tan Family Cell Group')
on conflict (id) do nothing;

insert into public.members (id, group_id, name, primary_lang, heart_lang) values
  ('aaaaaaaa-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'Sarah', 'en',      null),
  ('aaaaaaaa-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 'Wei',   'en',      'zh-Hans'),
  ('aaaaaaaa-0000-0000-0000-000000000003', '11111111-1111-1111-1111-111111111111', 'Ah Ma', 'zh-Hans', null)
on conflict (id) do nothing;

insert into public.comments (id, group_id, day, verse_ref, author_id, lang, text, translations, created_at) values
  ('cccccccc-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 1, 'ROM 8:28',
   'aaaaaaaa-0000-0000-0000-000000000001', 'en',
   'Needed this today. Work has been a lot, but He is working all things together.',
   '{"zh-Hans": "今天正需要这句话。工作很忙，但祂正在使万事互相效力。"}'::jsonb,
   now() - interval '1 hour'),
  ('cccccccc-0000-0000-0000-000000000002', '11111111-1111-1111-1111-111111111111', 1, 'ROM 8:28',
   'aaaaaaaa-0000-0000-0000-000000000002', 'zh-Hans',
   '祂早就认识我们，这让我很安心。',
   '{"en": "He knew us long before — that gives me real peace."}'::jsonb,
   now() - interval '30 minutes')
on conflict (id) do nothing;

-- ---------------------------------------------------------------- demo reset (run before each rehearsal)
-- delete from public.progress where member_id in (select id from public.members where group_id = '11111111-1111-1111-1111-111111111111');
-- delete from public.comments where group_id = '11111111-1111-1111-1111-111111111111'
--   and id not in ('cccccccc-0000-0000-0000-000000000001','cccccccc-0000-0000-0000-000000000002');

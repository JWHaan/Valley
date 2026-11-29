-- Groups and friends: anyone can start a group to read a Bible plan with friends.
--
-- Before this, a member belonged to exactly one group (members.group_id). Now membership lives
-- in group_members, so one person can read in several groups. members.group_id stays as the
-- person's first ("home") group for older builds, and is nullable for friends who have none.
--
-- The app reads a group's people through the group_roster view (members joined to
-- group_members), which keeps the old row shape, with group_id taken from the membership.

-- 1. People: a country (ISO 3166-1 alpha-2, e.g. 'MY'), and no longer tied to one group.
alter table public.members alter column group_id drop not null;
alter table public.members add column if not exists country text
  check (country is null or country ~ '^[A-Z]{2}$');

-- 2. Groups: who started it, and when.
alter table public.groups add column if not exists created_by uuid
  references public.members(id) on delete set null;
alter table public.groups add column if not exists created_at timestamptz not null default now();

-- 3. Membership.
create table if not exists public.group_members (
  group_id  uuid not null references public.groups(id)  on delete cascade,
  member_id uuid not null references public.members(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (group_id, member_id)
);
create index if not exists group_members_member_idx on public.group_members (member_id);

insert into public.group_members (group_id, member_id)
select group_id, id from public.members where group_id is not null
on conflict do nothing;

-- 4. A group's people, in the shape the app already decodes (GroupMember).
create or replace view public.group_roster
with (security_invoker = true) as
select m.id, gm.group_id, m.name, m.primary_lang, m.heart_lang, m.country, gm.joined_at
from public.group_members gm
join public.members m on m.id = gm.member_id;

-- 5. Same demo-open access as every other table (no auth in the hackathon build).
alter table public.group_members enable row level security;
drop policy if exists "demo all" on public.group_members;
create policy "demo all" on public.group_members for all to anon, authenticated using (true) with check (true);
grant select, insert, update, delete on public.group_members to anon, authenticated;
grant select on public.group_roster to anon, authenticated;

-- Live: a friend's phone hears about a group it was just added to.
alter table public.group_members replica identity full;
do $$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and tablename = 'group_members') then
    alter publication supabase_realtime add table public.group_members;
  end if;
end $$;

-- 6. Seed: the Tan family are in Singapore; eight friends from around the region.
update public.members set country = 'SG'
where id in ('11111111-1111-1111-1111-111111111111',
             '22222222-2222-2222-2222-222222222222',
             '33333333-3333-3333-3333-333333333333')
  and country is null;

insert into public.members (id, group_id, name, primary_lang, heart_lang, country) values
  ('f1000000-0000-0000-0000-000000000001', null, 'Aisyah',  'ms',      null,      'MY'),
  ('f1000000-0000-0000-0000-000000000002', null, 'Priya',   'ta',      'en',      'IN'),
  ('f1000000-0000-0000-0000-000000000003', null, 'Joshua',  'en',      null,      'PH'),
  ('f1000000-0000-0000-0000-000000000004', null, 'Li Na',   'zh-Hans', null,      'CN'),
  ('f1000000-0000-0000-0000-000000000005', null, 'Kavitha', 'ta',      null,      'LK'),
  ('f1000000-0000-0000-0000-000000000006', null, 'Daniel',  'en',      'zh-Hans', 'MY'),
  ('f1000000-0000-0000-0000-000000000007', null, 'Hannah',  'en',      null,      'AU'),
  ('f1000000-0000-0000-0000-000000000008', null, 'Nurul',   'ms',      'en',      'BN')
on conflict (id) do nothing;

-- A second group already under way, so switching groups has somewhere to go.
insert into public.groups (id, canonical_plan_id, name, created_by) values
  ('00000000-0000-0000-0000-0000000000a2', 'meet-jesus-30d', 'Friends Across Borders',
   '22222222-2222-2222-2222-222222222222')
on conflict (id) do nothing;

insert into public.group_members (group_id, member_id) values
  ('00000000-0000-0000-0000-0000000000a2', '22222222-2222-2222-2222-222222222222'),
  ('00000000-0000-0000-0000-0000000000a2', '11111111-1111-1111-1111-111111111111'),
  ('00000000-0000-0000-0000-0000000000a2', 'f1000000-0000-0000-0000-000000000001'),
  ('00000000-0000-0000-0000-0000000000a2', 'f1000000-0000-0000-0000-000000000002'),
  ('00000000-0000-0000-0000-0000000000a2', 'f1000000-0000-0000-0000-000000000003')
on conflict do nothing;

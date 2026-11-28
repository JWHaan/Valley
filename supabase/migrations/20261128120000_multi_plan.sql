-- BridgeWord (Valley): let one group read several plans ("I Have a New Name", "Meet Jesus", ...).
-- Progress and comments become per-plan. Run AFTER 20261128000000_bridgeword.sql.
-- Safe to re-run. Existing rows are assigned to the original plan.

alter table public.progress add column if not exists plan_id text not null default 'i-have-a-new-name-7d';
alter table public.comments add column if not exists plan_id text not null default 'i-have-a-new-name-7d';

-- Check-ins are now unique per (member, plan, day). The app upserts on this key.
alter table public.progress drop constraint if exists progress_pkey;
alter table public.progress add primary key (member_id, plan_id, day);

drop index if exists comments_group_day_idx;
create index if not exists comments_group_plan_day_idx on public.comments (group_id, plan_id, day, created_at);

-- Optional: a demo reflection on Day 1 of "Meet Jesus" so Group Talk isn't empty.
insert into public.comments (id, group_id, plan_id, day, verse_ref, author_id, lang, text, translations, created_at) values
  ('cccccccc-0000-0000-0000-000000000101', '00000000-0000-0000-0000-0000000000a1', 'meet-jesus-30d', 1, 'MRK 10:14',
   '33333333-3333-3333-3333-333333333333', 'zh-Hans',
   '耶稣把孩子抱在怀里。就像我抱孙子一样，祂也这样抱着我们。',
   '{"en": "Jesus took the children in His arms. The way I hold my grandchildren, He holds us."}'::jsonb,
   now() - interval '20 minutes')
on conflict (id) do nothing;

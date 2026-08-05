-- AdminGuide social autopilot schema (mirrors SafeCycle/Purrly/Nello blueprint)
create table if not exists public.content_backlog (
  post_id text primary key,
  day_index integer,
  source_order integer,
  platform text not null,
  format text,
  theme text,
  hook text,
  caption text,
  media jsonb default '[]'::jsonb,
  created_at timestamptz default now(),
  creative_ref text
);

create table if not exists public.social_schedule (
  post_id text primary key,
  day_index integer,
  platform text not null,
  format text,
  theme text,
  hook text,
  caption text,
  media jsonb default '[]'::jsonb,
  local_time text,
  slot_key text,
  scheduled_at timestamptz not null,
  status text not null default 'queued',
  creative_type text,
  submission_id text,
  published_at timestamptz,
  error text,
  rationale text,
  summary text,
  updated_at timestamptz default now(),
  creative_ref text
);

create table if not exists public.slot_performance (
  slot_key text primary key,
  score numeric not null default 50,
  samples integer default 0,
  note text,
  updated_at timestamptz default now()
);

create table if not exists public.creatives (
  post_id text primary key,
  platform text,
  theme text,
  hook text,
  scene_prompt text,
  packshot_url text,
  image_url text,
  video_url text,
  job_id text,
  status text default 'ready',
  created_at timestamptz default now()
);

create table if not exists public.post_metrics (
  post_id text primary key,
  platform text,
  format text,
  theme text,
  hook text,
  slot_key text,
  creative_type text,
  published_at timestamptz,
  age_hours numeric,
  native_id text,
  permalink text,
  views bigint default 0,
  reach bigint default 0,
  likes bigint default 0,
  comments bigint default 0,
  saves bigint default 0,
  shares bigint default 0,
  interactions bigint default 0,
  engagement_rate numeric default 0,
  views_per_hour numeric default 0,
  measured_at timestamptz default now()
);

create table if not exists public.diag_reports (
  id bigint generated always as identity primary key,
  created_at timestamptz default now(),
  label text,
  report text
);

create or replace view public.v_creative_todo as
select post_id, platform, format, theme, hook, media, day_index, source_order
from (
  select distinct on (coalesce(b.creative_ref, b.post_id))
    coalesce(b.creative_ref, b.post_id) as post_id,
    b.platform, b.format, b.theme, b.hook, b.media, b.day_index, b.source_order
  from public.content_backlog b
  where not (coalesce(b.creative_ref, b.post_id) in (select c.post_id from public.creatives c))
  order by coalesce(b.creative_ref, b.post_id), b.day_index, b.source_order
) t
order by day_index, source_order;

create or replace view public.v_publish_media as
select s.post_id,
  coalesce(b.creative_ref, s.post_id) as creative_ref,
  c.video_url, c.image_url, c.status as creative_status
from public.social_schedule s
left join public.content_backlog b on b.post_id = s.post_id
left join public.creatives c on c.post_id = coalesce(b.creative_ref, s.post_id) and c.status = 'ready';

create or replace view public.v_slot_leaderboard as
select m.slot_key, count(*) as posts,
  round(avg(m.views_per_hour)) as avg_views_per_hour,
  round(avg(m.engagement_rate), 2) as avg_engagement_rate,
  round(avg(s.score), 1) as learned_score
from public.post_metrics m
left join public.slot_performance s on s.slot_key = m.slot_key
group by m.slot_key
order by round(avg(m.views_per_hour)) desc;

create or replace view public.v_ugc_vs_static as
select coalesce(s.creative_type, 'static') as creative_type, m.platform, count(*) as posts,
  round(avg(m.views_per_hour)) as avg_views_per_hour,
  round(avg(m.engagement_rate), 2) as avg_engagement_rate
from public.post_metrics m
join public.social_schedule s on s.post_id = m.post_id
group by coalesce(s.creative_type, 'static'), m.platform
order by 1, 2;

alter table public.content_backlog enable row level security;
alter table public.social_schedule enable row level security;
alter table public.slot_performance enable row level security;
alter table public.creatives enable row level security;
alter table public.post_metrics enable row level security;
alter table public.diag_reports enable row level security;

create policy "anon read backlog" on public.content_backlog for select to anon using (true);
create policy "anon update backlog" on public.content_backlog for update to anon using (true) with check (true);
create policy "anon read schedule" on public.social_schedule for select to anon using (true);
create policy "anon insert schedule" on public.social_schedule for insert to anon with check (true);
create policy "anon update schedule" on public.social_schedule for update to anon using (true) with check (true);
create policy "anon read slot_performance" on public.slot_performance for select to anon using (true);
create policy "anon insert slot_performance" on public.slot_performance for insert to anon with check (true);
create policy "anon update slot_performance" on public.slot_performance for update to anon using (true) with check (true);
create policy "anon read creatives" on public.creatives for select to anon using (true);
create policy "anon insert creatives" on public.creatives for insert to anon with check (true);
create policy "anon update creatives" on public.creatives for update to anon using (true) with check (true);
create policy "anon read metrics" on public.post_metrics for select to anon using (true);
create policy "anon insert metrics" on public.post_metrics for insert to anon with check (true);
create policy "anon read diag" on public.diag_reports for select to anon using (true);
create policy "anon insert diag" on public.diag_reports for insert to anon with check (true);

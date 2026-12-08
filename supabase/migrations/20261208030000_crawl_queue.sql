-- Crawler v2: a job queue so syncs are incremental, resumable and safe to run
-- in parallel. One row per title and source.
create table if not exists public.sync_queue (
  title_id     text not null references public.titles(id) on delete cascade,
  source       text not null,                 -- tmdb | anilist | openlibrary
  due_at       timestamptz not null default now(),
  attempts     int not null default 0,        -- consecutive failures
  last_error   text,
  last_ok_at   timestamptz,
  locked_until timestamptz,                   -- lease held by a running worker
  primary key (title_id, source)
);
create index if not exists sync_queue_due on public.sync_queue (source, due_at);
alter table public.sync_queue enable row level security;  -- no policies: secret key only

alter table public.sync_runs add column if not exists metrics jsonb not null default '{}';

-- Add a job for every published title that has a source id; drop jobs for
-- unpublished titles. Safe to call any time.
create or replace function public.enqueue_sync_jobs()
returns int
language plpgsql
security definer
set search_path = public
as $$
declare added int;
begin
  insert into sync_queue (title_id, source)
  select id,
         case world when 'tv' then 'tmdb' when 'manga' then 'anilist' when 'book' then 'openlibrary' end
    from titles
   where published
     and world in ('tv', 'manga', 'book')
     and ((world = 'tv' and ext ? 'tmdb_id')
       or (world = 'manga' and ext ? 'anilist_id')
       or (world = 'book' and ext ? 'openlibrary_id'))
  on conflict do nothing;
  get diagnostics added = row_count;
  delete from sync_queue q using titles t where t.id = q.title_id and not t.published;
  return added;
end $$;

-- Hand out up to p_limit due jobs for one source and lease them, skipping
-- rows another worker holds. Parallel workers never get the same job.
create or replace function public.claim_sync_jobs(p_source text, p_limit int, p_lease_seconds int default 180)
returns table (title_id text, source text, attempts int)
language sql
security definer
set search_path = public
as $$
  update sync_queue q
     set locked_until = now() + make_interval(secs => p_lease_seconds)
    from (
      select s.title_id, s.source
        from sync_queue s
       where s.source = p_source
         and s.due_at <= now()
         and (s.locked_until is null or s.locked_until < now())
       order by s.due_at
       limit p_limit
       for update skip locked
    ) picked
   where q.title_id = picked.title_id and q.source = picked.source
  returning q.title_id, q.source, q.attempts;
$$;

-- Mark titles due now (e.g. TMDB says they changed).
create or replace function public.mark_due(p_source text, p_title_ids text[])
returns int
language sql
security definer
set search_path = public
as $$
  with u as (
    update sync_queue set due_at = now()
     where source = p_source and title_id = any(p_title_ids) and due_at > now()
    returning 1
  ) select count(*)::int from u;
$$;

-- Queue health for the tool's `queue` command.
create or replace function public.queue_stats()
returns table (source text, total int, due int, failing int, oldest_ok timestamptz, next_due timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select source,
         count(*)::int,
         count(*) filter (where due_at <= now())::int,
         count(*) filter (where attempts > 0)::int,
         min(last_ok_at),
         min(due_at) filter (where due_at > now())
    from sync_queue group by source order by source;
$$;

revoke all on function public.enqueue_sync_jobs() from public, anon, authenticated;
revoke all on function public.claim_sync_jobs(text, int, int) from public, anon, authenticated;
revoke all on function public.mark_due(text, text[]) from public, anon, authenticated;
revoke all on function public.queue_stats() from public, anon, authenticated;
grant execute on function public.enqueue_sync_jobs() to service_role;
grant execute on function public.claim_sync_jobs(text, int, int) to service_role;
grant execute on function public.mark_due(text, text[]) to service_role;
grant execute on function public.queue_stats() to service_role;

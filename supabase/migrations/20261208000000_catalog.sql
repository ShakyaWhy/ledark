-- LeDark catalogue: curated titles (our moat) + data synced from TMDB, AniList,
-- RAWG, Open Library and Steam. Phones read it with the publishable key;
-- only the secret key (service_role) can write.

create table if not exists public.titles (
  id            text primary key,                    -- slug, e.g. 'breaking-bad'
  world         text not null check (world in ('tv', 'manga', 'book', 'game')),
  title         text not null,
  year          int,
  by_line       text,
  format        text,
  rating        numeric,                             -- curated fallback score
  vibe          text not null,                       -- no-spoiler one-liner (ours)
  moods         text[] not null default '{}',
  maturity      jsonb not null,                      -- {"v":8,"l":8,"b":3,"g":6,"s":3}
  triggers      text[] not null default '{}',
  related       text[] not null default '{}',        -- cross-media ids
  curated_where jsonb not null default '{}',         -- {"US":[{"p":"Netflix","t":"sub"}],"*":[...]}
  ext           jsonb not null default '{}',         -- {"tmdb_id":1396,"tmdb_type":"tv",...}
  published     boolean not null default true,
  updated_at    timestamptz not null default now()
);

-- Rich details from the source API for each title. Replaced only on a
-- successful fetch, so a failing API never blanks a title.
create table if not exists public.title_details (
  title_id     text primary key references public.titles(id) on delete cascade,
  source       text not null,                        -- tmdb | anilist | openlibrary | rawg
  overview     text,                                 -- official synopsis: may spoil
  poster_url   text,
  backdrop_url text,
  trailer_url  text,
  genres       text[] not null default '{}',
  people       text[] not null default '{}',         -- creators / cast / authors / studios
  score        numeric,                              -- source score on a 0-10 scale
  score_count  int,
  status       text,                                 -- e.g. Ended, RELEASING, chapters 141
  extra        jsonb not null default '{}',
  fetched_at   timestamptz not null default now()
);

-- Where to watch / read / play, per country (US, IN, UK, CA, BR, AE).
create table if not exists public.availability (
  title_id   text not null references public.titles(id) on delete cascade,
  country    text not null,
  provider   text not null,
  access     text not null check (access in ('sub', 'buy', 'free')),
  url        text,
  price      text,
  source     text not null,                          -- tmdb | anilist | rawg | steam
  fetched_at timestamptz not null default now(),
  primary key (title_id, country, provider, access)
);

create table if not exists public.sync_runs (
  id          bigint generated always as identity primary key,
  started_at  timestamptz not null default now(),
  finished_at timestamptz,
  scope       text,
  ok          int not null default 0,
  failed      int not null default 0,
  errors      jsonb not null default '[]'
);

alter table public.titles        enable row level security;
alter table public.title_details enable row level security;
alter table public.availability  enable row level security;
alter table public.sync_runs     enable row level security;

drop policy if exists "read published titles" on public.titles;
create policy "read published titles" on public.titles
  for select to anon, authenticated using (published);
drop policy if exists "read details" on public.title_details;
create policy "read details" on public.title_details
  for select to anon, authenticated using (true);
drop policy if exists "read availability" on public.availability;
create policy "read availability" on public.availability
  for select to anon, authenticated using (true);
-- sync_runs: no policy, so only the secret key can read or write it.

-- The whole catalogue in the app's JSON format, in one call.
-- Synced availability wins over curated; without any synced rows the
-- curated "where" is used as-is.
create or replace function public.catalog_json()
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select jsonb_build_object(
    'version', coalesce(extract(epoch from greatest(
        (select max(updated_at) from titles),
        (select max(fetched_at) from title_details),
        (select max(fetched_at) from availability)))::bigint, 0),
    'titles', coalesce(jsonb_agg(t.obj order by t.world_order, t.id), '[]'::jsonb)
  )
  from (
    select
      ti.id,
      array_position(array['tv', 'manga', 'book', 'game'], ti.world) as world_order,
      jsonb_strip_nulls(jsonb_build_object(
        'id', ti.id, 'w', ti.world, 'title', ti.title, 'year', ti.year,
        'by', ti.by_line, 'fmt', ti.format, 'rating', ti.rating, 'vibe', ti.vibe,
        'moods', to_jsonb(ti.moods), 'm', ti.maturity, 'tw', to_jsonb(ti.triggers),
        'rel', to_jsonb(ti.related), 'ids', ti.ext,
        'where', coalesce(
          (select jsonb_object_agg(a.country, a.offers)
             from (select country,
                          jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
                            'p', provider, 't', access, 'url', url, 'price', price))
                            order by access, provider) as offers
                     from availability where title_id = ti.id
                    group by country) a),
          ti.curated_where),
        'details', (select jsonb_strip_nulls(jsonb_build_object(
            'source', d.source, 'overview', d.overview, 'poster', d.poster_url,
            'backdrop', d.backdrop_url, 'trailer', d.trailer_url,
            'genres', to_jsonb(d.genres), 'people', to_jsonb(d.people),
            'score', d.score, 'scoreCount', d.score_count, 'status', d.status,
            'extra', d.extra, 'fetched', d.fetched_at))
          from title_details d where d.title_id = ti.id)
      )) as obj,
      ti.world
    from titles ti
    where ti.published
  ) t;
$$;

grant execute on function public.catalog_json() to anon, authenticated;

-- Tells the sync function which key called it ('service_role' for the secret key).
create or replace function public.caller_role()
returns text language sql stable set search_path = public as $$ select current_user::text $$;
grant execute on function public.caller_role() to anon, authenticated;

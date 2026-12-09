-- 1. Curated, sourced facts per title (Story Bridge links, censorship
--    history). Every entry carries its source; the app shows nothing without.
alter table public.titles add column if not exists facts jsonb not null default '{}';

create or replace function public.catalog_json()
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select jsonb_build_object(
    'config', (select coalesce(jsonb_object_agg(key, value), '{}'::jsonb) from app_config),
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
        'rel', to_jsonb(ti.related), 'ids', ti.ext, 'tags', to_jsonb(ti.tags),
        'facts', nullif(ti.facts, '{}'::jsonb),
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

-- 2. Dark Night for Two: two phones, one deck, no accounts.
--    Tables are closed (RLS on, no policies); everything goes through the
--    functions below, which check the member's secret token (stored hashed).
create table if not exists public.duo_sessions (
  code       text primary key,
  country    text not null,
  deck       text[] not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '24 hours'
);
create table if not exists public.duo_members (
  code       text not null references public.duo_sessions(code) on delete cascade,
  seat       smallint not null check (seat in (1, 2)),
  token_hash text not null,
  name       text not null,
  services   text[] not null default '{}',
  joined_at  timestamptz not null default now(),
  primary key (code, seat)
);
create table if not exists public.duo_votes (
  code    text not null references public.duo_sessions(code) on delete cascade,
  seat    smallint not null,
  work_id text not null,
  keep    boolean not null,
  primary key (code, seat, work_id)
);
alter table public.duo_sessions enable row level security;
alter table public.duo_members  enable row level security;
alter table public.duo_votes    enable row level security;

create or replace function public._duo_seat(p_code text, p_token text)
returns smallint
language sql
stable
security definer
set search_path = public, extensions
as $$
  select m.seat from duo_members m join duo_sessions s using (code)
   where m.code = upper(p_code) and s.expires_at > now()
     and m.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex');
$$;
revoke all on function public._duo_seat(text, text) from public, anon, authenticated;

create or replace function public.duo_create(
  p_token text, p_name text, p_country text, p_deck text[], p_services text[])
returns text
language plpgsql
volatile
security definer
set search_path = public, extensions
as $$
declare
  v_code text;
  v_alpha constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
begin
  if length(coalesce(p_token, '')) < 24 then raise exception 'bad token'; end if;
  if cardinality(p_deck) < 1 or cardinality(p_deck) > 80 then raise exception 'bad deck'; end if;
  loop
    v_code := '';
    for i in 1..6 loop
      v_code := v_code || substr(v_alpha, 1 + floor(random() * length(v_alpha))::int, 1);
    end loop;
    exit when not exists (select 1 from duo_sessions where code = v_code);
  end loop;
  insert into duo_sessions (code, country, deck) values (v_code, left(p_country, 2), p_deck);
  insert into duo_members (code, seat, token_hash, name, services)
  values (v_code, 1, encode(extensions.digest(p_token, 'sha256'), 'hex'),
          left(coalesce(nullif(trim(p_name), ''), 'Host'), 24), coalesce(p_services[1:30], '{}'));
  return v_code;
end;
$$;

create or replace function public.duo_join(p_code text, p_token text, p_name text, p_services text[])
returns jsonb
language plpgsql
volatile
security definer
set search_path = public, extensions
as $$
declare
  s duo_sessions;
  v_seat smallint := _duo_seat(p_code, p_token);
begin
  select * into s from duo_sessions where code = upper(p_code) and expires_at > now();
  if not found then raise exception 'no such session'; end if;
  if v_seat is null then
    if length(coalesce(p_token, '')) < 24 then raise exception 'bad token'; end if;
    if exists (select 1 from duo_members where code = s.code and seat = 2) then
      raise exception 'session full';
    end if;
    insert into duo_members (code, seat, token_hash, name, services)
    values (s.code, 2, encode(extensions.digest(p_token, 'sha256'), 'hex'),
            left(coalesce(nullif(trim(p_name), ''), 'Guest'), 24), coalesce(p_services[1:30], '{}'));
    v_seat := 2;
  end if;
  return jsonb_build_object('code', s.code, 'seat', v_seat, 'country', s.country, 'deck', to_jsonb(s.deck));
end;
$$;

create or replace function public.duo_vote(p_code text, p_token text, p_work text, p_keep boolean)
returns void
language plpgsql
volatile
security definer
set search_path = public, extensions
as $$
declare
  v_seat smallint := _duo_seat(p_code, p_token);
begin
  if v_seat is null then raise exception 'not a member'; end if;
  if not exists (select 1 from duo_sessions where code = upper(p_code) and p_work = any(deck)) then
    raise exception 'not in deck';
  end if;
  insert into duo_votes (code, seat, work_id, keep) values (upper(p_code), v_seat, p_work, p_keep)
  on conflict (code, seat, work_id) do update set keep = excluded.keep;
end;
$$;

-- Matches only show once both people have voted on a title; neither sees the
-- other's "no"s.
create or replace function public.duo_state(p_code text, p_token text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public, extensions
as $$
declare
  v_seat smallint := _duo_seat(p_code, p_token);
  v_code text := upper(p_code);
begin
  if v_seat is null then raise exception 'not a member'; end if;
  return jsonb_build_object(
    'seat', v_seat,
    'members', (select coalesce(jsonb_agg(jsonb_build_object('seat', seat, 'name', name,
                  'services', to_jsonb(services),
                  'voted', (select count(*) from duo_votes v where v.code = m.code and v.seat = m.seat)) order by seat), '[]')
                from duo_members m where m.code = v_code),
    'matches', (select coalesce(jsonb_agg(a.work_id), '[]') from duo_votes a
                  join duo_votes b on b.code = a.code and b.work_id = a.work_id and b.seat <> a.seat
                 where a.code = v_code and a.seat = 1 and a.keep and b.keep),
    'expires', (select expires_at from duo_sessions where code = v_code)
  );
end;
$$;

grant execute on function public.duo_create(text, text, text, text[], text[]) to anon, authenticated;
grant execute on function public.duo_join(text, text, text, text[]) to anon, authenticated;
grant execute on function public.duo_vote(text, text, text, boolean) to anon, authenticated;
grant execute on function public.duo_state(text, text) to anon, authenticated;

-- Sessions last a day; sweep them hourly.
select cron.schedule('ledark-duo-cleanup', '23 * * * *',
  $$delete from public.duo_sessions where expires_at < now()$$);

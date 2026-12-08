-- Subgenre tags we set by hand (slasher, heist, revenge...). Tags derived from
-- the source APIs live in title_details.extra.tags.
alter table public.titles add column if not exists tags text[] not null default '{}';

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
        'rel', to_jsonb(ti.related), 'ids', ti.ext, 'tags', to_jsonb(ti.tags),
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

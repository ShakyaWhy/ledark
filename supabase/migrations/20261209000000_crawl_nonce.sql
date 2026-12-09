-- One-time crawl codes. The scheduled job makes a fresh random code each run,
-- stores it here and sends it to the sync function, which burns it. Nothing
-- reusable is stored anywhere, and only the secret key can see this table.
create table if not exists public.crawl_nonces (
  nonce      text primary key,
  created_at timestamptz not null default now()
);
alter table public.crawl_nonces enable row level security; -- no policies: secret key only

-- Burns a code: true only if it existed and is under 5 minutes old.
create or replace function public.consume_crawl_nonce(p_nonce text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare found_it boolean;
begin
  delete from crawl_nonces where created_at < now() - interval '1 hour';
  delete from crawl_nonces
   where nonce = p_nonce and created_at > now() - interval '5 minutes'
  returning true into found_it;
  return coalesce(found_it, false);
end $$;

revoke all on function public.consume_crawl_nonce(text) from public, anon, authenticated;
grant execute on function public.consume_crawl_nonce(text) to service_role;

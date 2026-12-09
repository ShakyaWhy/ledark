-- The LeDark crawl schedule, as it is set up in Supabase (pg_cron, every 30 min).
-- Kept here so it can be recreated; it holds no credentials.
--
-- How it authenticates: each run inserts a fresh random one-time code into
-- crawl_nonces (a table only the secret key can read) and sends it to the sync
-- function, which burns it via consume_crawl_nonce() using its own
-- LEDARK_SECRET_KEY Edge Function secret. Nothing reusable is stored anywhere.
-- Needs migration 20261209000000_crawl_nonce.sql and sync function v15+.

create extension if not exists pg_cron;
create extension if not exists pg_net;

select cron.unschedule('ledark-crawl') where exists (select 1 from cron.job where jobname = 'ledark-crawl');
select cron.schedule('ledark-crawl', '*/30 * * * *', $job$
  with code as (
    insert into public.crawl_nonces (nonce)
    values (replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''))
    returning nonce)
  select net.http_post(
    url := 'https://nkvdcpjhlfbzkxpktjlb.supabase.co/functions/v1/sync?mode=all',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-crawl-nonce', (select nonce from code)),
    body := '{}'::jsonb,
    timeout_milliseconds := 150000);
$job$);

-- Check it:   select jobname, schedule, active from cron.job;
-- Last runs:  select status, return_message, start_time from cron.job_run_details order by start_time desc limit 5;
-- Crawl log:  select id, scope, ok, failed, finished_at from sync_runs order by id desc limit 5;
-- Stop it:    select cron.unschedule('ledark-crawl');

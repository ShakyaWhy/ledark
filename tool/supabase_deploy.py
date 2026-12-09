"""LeDark backend tool: stands in for the Supabase CLI (blocked on the dev PC).

    python tool/supabase_deploy.py migrate   # run supabase/migrations/*.sql   (needs SUPABASE_ACCESS_TOKEN)
    python tool/supabase_deploy.py deploy    # deploy supabase/functions/sync  (needs SUPABASE_ACCESS_TOKEN)
    python tool/supabase_deploy.py seed      # upsert assets/data/catalog.json into the titles table
    python tool/supabase_deploy.py sync [full] [tmdb|anilist|openlibrary]  # crawl what's due (full = everything)
    python tool/supabase_deploy.py queue     # crawler queue health
    python tool/supabase_deploy.py status    # row counts and the last sync runs
    python tool/supabase_deploy.py unpublish game   # hide a world (kept, not deleted)
    python tool/supabase_deploy.py misses [days]  # searches that found nothing
    python tool/supabase_deploy.py config [key json]  # public app config (affiliate tags...)
    python tool/supabase_deploy.py candidates     # gem shortlist -> catalogue/candidates.md
    python tool/supabase_deploy.py schedule  # crawl every 30 min with pg_cron (needs SUPABASE_ACCESS_TOKEN)

Reads keys from lib/ledark.ini (git-ignored). Never prints them.
"""
import json
import re
import sys
import urllib.error
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
INI = ROOT / "lib" / "ledark.ini"


def load_env():
    env = {}
    for line in INI.read_text(encoding="utf-8").splitlines():
        if "=" in line and not line.lstrip().startswith(("#", ";")):
            k, v = line.split("=", 1)
            env[k.strip()] = v.strip()
    return env


ENV = load_env()
URL = ENV["SUPABASE_URL"].rstrip("/")
REF = re.match(r"https://([^.]+)\.", URL).group(1)
SECRET = ENV["SUPABASE_SECRET_KEY"]


def call(method, url, body=None, headers=None, raw=None):
    h = {"User-Agent": "LeDark-deploy/1.0", **(headers or {})}
    data = raw
    if body is not None:
        data = json.dumps(body).encode()
        h.setdefault("Content-Type", "application/json")
    req = urllib.request.Request(url, data=data, method=method, headers=h)
    try:
        with urllib.request.urlopen(req, timeout=300) as r:
            text = r.read().decode() or "null"
            return r.status, json.loads(text) if text.strip()[:1] in "[{n" else text
    except urllib.error.HTTPError as e:
        return e.code, redact(e.read().decode()[:2000])


def redact(text):
    """Keep keys out of anything printed, including echoed error messages."""
    for k, v in ENV.items():
        if v and len(v) > 12 and ("KEY" in k or "TOKEN" in k or "SECRET" in k):
            text = text.replace(v, f"<{k}>")
    return text


def mgmt_headers():
    token = ENV.get("SUPABASE_ACCESS_TOKEN") or ENV.get("SUPABASE_ACESS_TOKEN")
    if not token:
        sys.exit("Add SUPABASE_ACCESS_TOKEN=<personal access token> to lib/ledark.ini "
                 "(Supabase dashboard > Account > Access Tokens).")
    return {"Authorization": f"Bearer {token}"}


def sql(query):
    s, r = call("POST", f"https://api.supabase.com/v1/projects/{REF}/database/query",
                {"query": query}, mgmt_headers())
    if s >= 300:
        sys.exit(f"SQL failed ({s}): {r}")
    return r


def rest_headers(extra=None):
    return {"apikey": SECRET, "Authorization": f"Bearer {SECRET}", **(extra or {})}


# ----------------------------------------------------------------------------- commands

def migrate(only=None):
    for f in sorted((ROOT / "supabase" / "migrations").glob("*.sql")):
        if only and only not in f.name:
            continue
        sql(f.read_text(encoding="utf-8"))
        print("applied", f.name)


def deploy(name="sync"):
    fdir = ROOT / "supabase" / "functions" / name
    boundary = uuid.uuid4().hex
    meta = {"name": name, "entrypoint_path": "index.ts", "verify_jwt": False}
    parts = [
        f'--{boundary}\r\nContent-Disposition: form-data; name="metadata"\r\n'
        f"Content-Type: application/json\r\n\r\n{json.dumps(meta)}\r\n".encode()
    ]
    for f in sorted(fdir.rglob("*")):
        if f.is_file():
            rel = f.relative_to(fdir).as_posix()
            parts.append(
                f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="{rel}"\r\n'
                f"Content-Type: application/typescript\r\n\r\n".encode() + f.read_bytes() + b"\r\n")
    parts.append(f"--{boundary}--\r\n".encode())
    s, r = call("POST", f"https://api.supabase.com/v1/projects/{REF}/functions/deploy?slug={name}",
                headers={**mgmt_headers(), "Content-Type": f"multipart/form-data; boundary={boundary}"},
                raw=b"".join(parts))
    if s >= 300:
        sys.exit(f"Deploy failed ({s}): {r}")
    print(f"deployed {name}: version {r.get('version')} status {r.get('status')}")


def seed():
    cat = json.loads((ROOT / "assets" / "data" / "catalog.json").read_text(encoding="utf-8"))
    presets = cat.get("presets", {})
    rows = []
    for t in cat["titles"]:
        where = t.get("where", {})
        rows.append({
            "id": t["id"], "world": t["w"], "title": t["title"], "year": t.get("year"),
            "by_line": t.get("by"), "format": t.get("fmt"), "rating": t.get("rating"),
            "vibe": t["vibe"], "moods": t.get("moods", []), "maturity": t["m"],
            "triggers": t.get("tw", []), "related": t.get("rel", []), "tags": t.get("tags", []),
            "curated_where": presets[where] if isinstance(where, str) else where,
            "ext": t.get("ids", {}), "facts": t.get("facts", {}), "published": True,
        })
    s, r = call("POST", f"{URL}/rest/v1/titles?on_conflict=id", rows,
                rest_headers({"Prefer": "resolution=merge-duplicates,return=minimal"}))
    if s >= 300:
        sys.exit(f"Seed failed ({s}): {r}")
    # touch updated_at so phones see a new catalogue version
    call("PATCH", f"{URL}/rest/v1/titles?id=not.is.null", {"updated_at": "now()"},
         rest_headers({"Prefer": "return=minimal"}))
    print(f"seeded {len(rows)} titles")


def sync(*args):
    """Crawl: enqueue new titles, pick up TMDB changes, then work through due
    jobs in time-boxed runs until nothing is due. `sync full` refreshes all."""
    full = "full" in args
    source = next((a for a in args if a in ("tmdb", "anilist", "openlibrary")), None)
    extra = (f"&source={source}" if source else "") + ("&full=1" if full else "")
    rounds = 0
    while True:
        mode = "all" if rounds == 0 else "work"
        s, r = call("POST", f"{URL}/functions/v1/sync?mode={mode}{extra if rounds == 0 else ('&source=' + source if source else '')}",
                    {}, rest_headers())
        rounds += 1
        if s >= 300 or not isinstance(r, dict):
            sys.exit(f"Sync failed ({s}): {r}")
        due = sum(q["due"] for q in r.get("queue") or [])
        http = ", ".join(f"{k} {v['calls']} calls/{v['throttled']} throttled/{v['avg_ms']}ms" for k, v in (r.get("http") or {}).items())
        print(f"run {rounds} ({mode}): ok {r['ok']}, failed {r['failed']}, {r['seconds']}s"
              + (f", enqueued {r['enqueued']}" if r.get("enqueued") is not None else "")
              + (f", tmdb changed {r['tmdb_changed']}" if r.get("tmdb_changed") is not None else "")
              + f" | {http or 'no calls'} | still due {due}")
        for e in r.get("errors", [])[:5]:
            print("   ", e)
        if due == 0 or rounds >= 20 or (r["ok"] == 0 and r["failed"] == 0):
            break


def queue():
    """Crawler queue health per source."""
    s, r = call("POST", f"{URL}/rest/v1/rpc/queue_stats", {}, rest_headers())
    if s >= 300:
        sys.exit(f"Failed ({s}): {r}")
    print(f"{'source':12} {'jobs':>5} {'due':>5} {'failing':>8}  oldest refresh            next due")
    for q in r:
        print(f"{q['source']:12} {q['total']:>5} {q['due']:>5} {q['failing']:>8}  {str(q['oldest_ok'])[:19]:25} {str(q['next_due'])[:19]}")


def status():
    for table in ("titles", "title_details", "availability"):
        req = urllib.request.Request(f"{URL}/rest/v1/{table}?select=*", method="HEAD",
                                     headers={**rest_headers({"Prefer": "count=exact"}), "User-Agent": "LeDark-deploy/1.0"})
        with urllib.request.urlopen(req) as resp:
            print(f"{table:14} {resp.headers.get('Content-Range', '?').split('/')[-1]} rows")
    s, r = call("GET", f"{URL}/rest/v1/sync_runs?select=*&order=id.desc&limit=3", headers=rest_headers())
    for run in r if isinstance(r, list) else []:
        print(f"sync #{run['id']} {run['scope']}: ok {run['ok']} failed {run['failed']} at {run['finished_at']}")
        for e in run["errors"][:5]:
            print("   ", e)


def unpublish(world):
    """Hide a whole world from the app (kept in the database, not deleted)."""
    s, r = call("PATCH", f"{URL}/rest/v1/titles?world=eq.{world}", {"published": False, "updated_at": "now()"},
                rest_headers({"Prefer": "return=representation"}))
    if s >= 300:
        sys.exit(f"Unpublish failed ({s}): {r}")
    print(f"unpublished {len(r)} {world} titles")


def misses(days="30"):
    """Searches that found nothing, most frequent first: what to add next."""
    s, r = call("GET", f"{URL}/rest/v1/search_misses?select=query,created_at"
                f"&created_at=gte.{_days_ago(int(days))}&order=created_at.desc&limit=5000", headers=rest_headers())
    if s >= 300:
        sys.exit(f"Failed ({s}): {r}")
    from collections import Counter
    counts = Counter(row["query"].strip().lower() for row in r)
    print(f"{len(r)} empty searches in {days} days, {len(counts)} different:")
    for q, n in counts.most_common(40):
        print(f"  {n:>4}  {q}")


def _days_ago(n):
    import datetime
    return (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=n)).strftime("%Y-%m-%dT%H:%M:%SZ")


def config(key=None, value=None):
    """Show public app config, or set one key to a JSON value.
    e.g. config amazon_tags '{"IN": "ledark-21", "US": "ledark-20"}'"""
    if key is None:
        s, r = call("GET", f"{URL}/rest/v1/app_config?select=key,value", headers=rest_headers())
        for row in r if isinstance(r, list) else []:
            print(f"{row['key']}: {json.dumps(row['value'])}")
        return
    val = json.loads(value)
    s, r = call("POST", f"{URL}/rest/v1/app_config?on_conflict=key", {"key": key, "value": val, "updated_at": "now()"},
                rest_headers({"Prefer": "resolution=merge-duplicates,return=minimal"}))
    if s >= 300:
        sys.exit(f"Failed ({s}): {r}")
    # bump titles so phones fetch the new config with the next catalogue
    call("PATCH", f"{URL}/rest/v1/titles?id=eq.{_any_title()}", {"updated_at": "now()"}, rest_headers({"Prefer": "return=minimal"}))
    print(f"set {key}")


def _any_title():
    s, r = call("GET", f"{URL}/rest/v1/titles?select=id&limit=1", headers=rest_headers())
    return r[0]["id"]


def candidates():
    """Hidden-gem candidates not yet in the catalogue, for manual review.
    Writes catalogue/candidates.md. Curation (moods, vibe, triggers) stays by hand."""
    import urllib.parse
    have = json.loads((ROOT / "assets" / "data" / "catalog.json").read_text(encoding="utf-8"))["titles"]
    tmdb_have = {t["ids"].get("tmdb_id") for t in have}
    ani_have = {t["ids"].get("anilist_id") for t in have}
    H = {"Authorization": "Bearer " + ENV["TMDB_READ_ACCESS_TOKEN"]}
    rows = []
    def tmdb(kind, params):
        out = []
        for page in (1, 2, 3):
            q = urllib.parse.urlencode({**params, "page": page})
            s, r = call("GET", f"https://api.themoviedb.org/3/discover/{kind}?{q}", headers=H)
            out += r.get("results", []) if isinstance(r, dict) else []
        return out
    movie = dict(sort_by="vote_average.desc", certification_country="US", certification="R|NC-17",
                 without_genres="16,10751,99,10402", **{"vote_average.gte": 7.2, "vote_count.gte": 200, "vote_count.lte": 5000})
    for g in ("27", "53", "80", "9648", "35", "10749", "14"):
        for m in tmdb("movie", {**movie, "with_genres": g}):
            if m["id"] not in tmdb_have:
                rows.append(("movie", m["id"], m["title"], (m.get("release_date") or "")[:4], m["original_language"], m["vote_average"], m["vote_count"]))
    tv = dict(sort_by="vote_average.desc", without_genres="16,10751,99,10762,10763,10764,10766,10767",
              **{"vote_average.gte": 7.6, "vote_count.gte": 80, "vote_count.lte": 2500, "first_air_date.gte": "2000-01-01"})
    for g in ("80", "9648", "10765", "35", "18"):
        for m in tmdb("tv", {**tv, "with_genres": g}):
            if m["id"] not in tmdb_have:
                rows.append(("tv", m["id"], m["name"], (m.get("first_air_date") or "")[:4], m["original_language"], m["vote_average"], m["vote_count"]))
    q = """query($g:String){Page(perPage:50){media(type:MANGA,isAdult:false,genre:$g,sort:SCORE_DESC,popularity_lesser:60000,averageScore_greater:74){
      id title{english romaji} startDate{year} countryOfOrigin averageScore popularity}}}"""
    for g in ("Horror", "Psychological", "Thriller", "Mystery", "Romance", "Comedy"):
        s, r = call("POST", "https://graphql.anilist.co", {"query": q, "variables": {"g": g}})
        for m in (r.get("data", {}).get("Page", {}).get("media", []) if isinstance(r, dict) else []):
            if m["id"] not in ani_have:
                rows.append(("manga", m["id"], m["title"]["english"] or m["title"]["romaji"], m["startDate"]["year"] or "",
                             m["countryOfOrigin"], m["averageScore"] / 10, m["popularity"]))
    seen, out = set(), []
    for r in rows:
        if (r[0], r[1]) not in seen:
            seen.add((r[0], r[1]))
            out.append(r)
    (ROOT / "catalogue").mkdir(exist_ok=True)
    lines = ["# Gem candidates (not yet in the catalogue)", "",
             "Real data from TMDB and AniList. Review, then curate moods / vibe / triggers / bars by hand.", "",
             "| world | id | title | year | lang/country | score | votes / members |", "|---|---|---|---|---|---|---|"]
    lines += [f"| {w} | {i} | {t} | {y} | {l} | {sc:.1f} | {n} |" for (w, i, t, y, l, sc, n) in out]
    (ROOT / "catalogue" / "candidates.md").write_text(chr(10).join(lines) + chr(10), encoding="utf-8")
    print(f"{len(out)} candidates -> catalogue/candidates.md")


def schedule():
    sql("create extension if not exists pg_cron; create extension if not exists pg_net;")
    sql(f"""
      select vault.create_secret('{SECRET}', 'ledark_sync_key')
      where not exists (select 1 from vault.secrets where name = 'ledark_sync_key');
    """)
    sql(f"""
      select cron.unschedule('ledark-crawl') where exists (select 1 from cron.job where jobname = 'ledark-crawl');
      select cron.schedule('ledark-crawl', '*/30 * * * *', $$
        select net.http_post(
          url := '{URL}/functions/v1/sync?mode=all',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'apikey', (select decrypted_secret from vault.decrypted_secrets where name = 'ledark_sync_key')),
          body := '{{}}'::jsonb,
          timeout_milliseconds := 150000);
      $$);
    """)
    print("crawler scheduled every 30 minutes (only due or changed titles are fetched)")


if __name__ == "__main__":
    cmd, *args = sys.argv[1:] or ["help"]
    fn = {"migrate": migrate, "deploy": deploy, "seed": seed, "sync": sync,
          "status": status, "schedule": schedule, "unpublish": unpublish, "misses": misses, "queue": queue, "config": config, "candidates": candidates}.get(cmd)
    if not fn:
        sys.exit(__doc__)
    fn(*args)

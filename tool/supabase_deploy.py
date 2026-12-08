"""LeDark backend tool: stands in for the Supabase CLI (blocked on the dev PC).

    python tool/supabase_deploy.py migrate   # run supabase/migrations/*.sql   (needs SUPABASE_ACCESS_TOKEN)
    python tool/supabase_deploy.py deploy    # deploy supabase/functions/sync  (needs SUPABASE_ACCESS_TOKEN)
    python tool/supabase_deploy.py seed      # upsert assets/data/catalog.json into the titles table
    python tool/supabase_deploy.py sync [world]   # run the sync function now
    python tool/supabase_deploy.py status    # row counts and the last sync runs
    python tool/supabase_deploy.py schedule  # nightly sync at 03:00 UTC with pg_cron (needs SUPABASE_ACCESS_TOKEN)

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
            "ext": t.get("ids", {}), "published": True,
        })
    s, r = call("POST", f"{URL}/rest/v1/titles?on_conflict=id", rows,
                rest_headers({"Prefer": "resolution=merge-duplicates,return=minimal"}))
    if s >= 300:
        sys.exit(f"Seed failed ({s}): {r}")
    # touch updated_at so phones see a new catalogue version
    call("PATCH", f"{URL}/rest/v1/titles?id=not.is.null", {"updated_at": "now()"},
         rest_headers({"Prefer": "return=minimal"}))
    print(f"seeded {len(rows)} titles")


def sync(world=None):
    q = f"?world={world}" if world else ""
    s, r = call("POST", f"{URL}/functions/v1/sync{q}", {}, rest_headers())
    print(s, json.dumps(r, indent=1) if isinstance(r, dict) else r)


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


def schedule():
    sql("create extension if not exists pg_cron; create extension if not exists pg_net;")
    sql(f"""
      select vault.create_secret('{SECRET}', 'ledark_sync_key')
      where not exists (select 1 from vault.secrets where name = 'ledark_sync_key');
    """)
    sql(f"""
      select cron.unschedule('ledark-nightly-sync') where exists (select 1 from cron.job where jobname = 'ledark-nightly-sync');
      select cron.schedule('ledark-nightly-sync', '0 3 * * *', $$
        select net.http_post(
          url := '{URL}/functions/v1/sync',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'apikey', (select decrypted_secret from vault.decrypted_secrets where name = 'ledark_sync_key')),
          body := '{{}}'::jsonb,
          timeout_milliseconds := 150000);
      $$);
    """)
    print("nightly sync scheduled at 03:00 UTC (08:30 IST)")


if __name__ == "__main__":
    cmd, *args = sys.argv[1:] or ["help"]
    fn = {"migrate": migrate, "deploy": deploy, "seed": seed, "sync": sync,
          "status": status, "schedule": schedule}.get(cmd)
    if not fn:
        sys.exit(__doc__)
    fn(*args)

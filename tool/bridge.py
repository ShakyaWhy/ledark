"""Story Bridge: find real screen <-> page links for the catalogue.

  python tool/bridge.py find   -> writes catalogue/bridge_candidates.json for review
  python tool/bridge.py apply  -> merges reviewed links into assets/data/catalog.json

Sources, nothing invented:
  * manga -> anime: AniList ADAPTATION relations (already synced into
    title_details.extra.adaptations), matched to TMDB by exact title.
  * book -> film/series: TMDB search by the book's title, kept only when TMDB
    tags the result "based on novel or book" (or similar) and it came out
    after the book.
A link to a title that is in our catalogue points at its id; anything else is
kept as plain facts (title, year, kind, TMDB id) to show as "also adapted as".
"""
import json
import re
import sys
import time
import unicodedata
import urllib.parse
import urllib.request
from pathlib import Path

sys.stdout.reconfigure(encoding="utf-8")
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tool"))
import supabase_deploy as sd  # noqa: E402

TOKEN = sd.ENV["TMDB_READ_ACCESS_TOKEN"]
CAT = ROOT / "assets" / "data" / "catalog.json"
OUT = ROOT / "catalogue" / "bridge_candidates.json"
SOURCE_KEYWORDS = {
    "based on novel or book", "based on novel", "based on short story",
    "based on manga", "based on comic", "based on graphic novel",
    "based on young adult novel", "based on webcomic or webtoon",
}


def tmdb(path, **q):
    url = f"https://api.themoviedb.org/3/{path}?" + urllib.parse.urlencode(q)
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {TOKEN}", "accept": "application/json"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                time.sleep(0.05)
                return json.load(r)
        except Exception:
            time.sleep(1 + attempt)
    return {}


def norm(s):
    s = unicodedata.normalize("NFKD", s or "").encode("ascii", "ignore").decode().lower()
    s = re.sub(r"^(the|a|an)\s+", "", s)
    return re.sub(r"[^a-z0-9]+", "", s)


def base_title(s):
    s = re.sub(r"\s*[-:(]\s*(season|part|zoku|cour|\d+(st|nd|rd|th) season).*$", "", s, flags=re.I)
    s = re.sub(r"\s+season\s+\d+.*$", "", s, flags=re.I)
    s = re.sub(r"\s+\d+$", "", s)
    return s.strip(" .-:")


def keywords(kind, tid):
    k = tmdb(f"{kind}/{tid}/keywords")
    return {x["name"].lower() for x in k.get("keywords", k.get("results", []))}


def find():
    cat = json.loads(CAT.read_text(encoding="utf-8"))
    titles = cat["titles"]
    by_tmdb = {(t["ids"].get("tmdb_type"), t["ids"].get("tmdb_id")): t["id"]
               for t in titles if t["w"] == "tv" and t.get("ids", {}).get("tmdb_id")}
    rows = sd.sql("select t.id, d.extra->'adaptations' a from titles t join title_details d "
                  "on d.title_id = t.id where t.world = 'manga'")
    adapt = {r["id"]: r["a"] or [] for r in rows}
    out = {}

    # manga -> anime (AniList relations)
    for t in titles:
        if t["w"] != "manga":
            continue
        seen = set()
        for a in adapt.get(t["id"], []):
            fmt, _, name = a.partition(": ")
            if fmt not in ("TV", "MOVIE", "ONA", "TV_SHORT"):
                continue
            name = base_title(name)
            key = (fmt == "MOVIE", norm(name))
            if key in seen:
                continue
            seen.add(key)
            kind = "movie" if fmt == "MOVIE" else "tv"
            res = tmdb(f"search/{kind}", query=name, include_adult="false").get("results", [])
            hit = next((r for r in res if norm(r.get("name") or r.get("title")) == norm(name)
                        and (16 in r.get("genre_ids", []))), None)
            if not hit:
                continue
            year = (hit.get("first_air_date") or hit.get("release_date") or "")[:4]
            out.setdefault(t["id"], []).append({
                "kind": "adaptation", "fmt": "Anime film" if kind == "movie" else "Anime series",
                "title": hit.get("name") or hit.get("title"), "year": int(year) if year else None,
                "tmdb": [kind, hit["id"]], "to": by_tmdb.get((kind, hit["id"])),
                "src": "AniList relation + TMDB",
            })

    # book -> film / series (TMDB "based on" keywords)
    for t in titles:
        if t["w"] != "book":
            continue
        for kind in ("movie", "tv"):
            res = tmdb(f"search/{kind}", query=t["title"], include_adult="false").get("results", [])
            for r in res[:6]:
                name = r.get("title") or r.get("name")
                if norm(name) != norm(t["title"]) and norm(r.get("original_title") or r.get("original_name")) != norm(t["title"]):
                    continue
                year = (r.get("release_date") or r.get("first_air_date") or "")[:4]
                if not year or int(year) < (t.get("year") or 0):
                    continue
                kw = keywords(kind, r["id"])
                if not kw & SOURCE_KEYWORDS:
                    continue
                out.setdefault(t["id"], []).append({
                    "kind": "adaptation", "fmt": "Film" if kind == "movie" else "Series",
                    "title": name, "year": int(year), "tmdb": [kind, r["id"]],
                    "to": by_tmdb.get((kind, r["id"])), "src": "TMDB 'based on' keyword",
                    "votes": r.get("vote_count", 0),
                })
        print(".", end="", flush=True)
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    n = sum(len(v) for v in out.values())
    inside = sum(1 for v in out.values() for x in v if x["to"])
    print(f"\n{len(out)} titles, {n} adaptations, {inside} point at catalogue titles -> {OUT}")


def apply():
    """Writes facts.bridge both ways: page -> screen and screen -> page."""
    cands = json.loads(OUT.read_text(encoding="utf-8"))
    cat = json.loads(CAT.read_text(encoding="utf-8"))
    idx = {t["id"]: t for t in cat["titles"]}
    for t in cat["titles"]:
        (t.setdefault("facts", {})).pop("bridge", None)
    for src_id, links in cands.items():
        src = idx.get(src_id)
        if not src:
            continue
        # Many remakes (Wuthering Heights has nine): the three best known.
        links = sorted(links, key=lambda x: -x.get("votes", 0))
        if src["w"] == "book":
            links = [x for x in links if not x.get("reject")][:3]
        keep = [{k: v for k, v in x.items() if k in ("kind", "fmt", "title", "year", "tmdb", "to", "src") and v is not None}
                for x in links if not x.get("reject")]
        if keep:
            src["facts"]["bridge"] = keep
        for x in keep:
            if x.get("to") in idx:
                back = idx[x["to"]]["facts"].setdefault("bridge", [])
                back.append({"kind": "source", "fmt": src["fmt"], "title": src["title"],
                             "year": src.get("year"), "to": src_id, "src": x["src"]})
    for t in cat["titles"]:
        if not t.get("facts"):
            t.pop("facts", None)
    CAT.write_text(json.dumps(cat, ensure_ascii=False, indent=2), encoding="utf-8")
    print("applied", sum(1 for t in cat["titles"] if t.get("facts", {}).get("bridge")), "titles with bridges")


if __name__ == "__main__":
    {"find": find, "apply": apply}[sys.argv[1]]()

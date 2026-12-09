// LeDark catalogue sync.
//
// Refreshes rich details and where-to-get data for every published title from
// TMDB (TV/movies), AniList (manga), Open Library (books), RAWG + Steam (games).
// Only the secret key may call it. A failed fetch keeps the last good data.
//
//   POST /functions/v1/sync              all worlds
//   POST /functions/v1/sync?world=tv     one world
//   headers: apikey: <secret key>
//
// Secrets: TMDB_READ_ACCESS_TOKEN, RAWG_API_KEY (set in the dashboard).

import { createClient, SupabaseClient } from "npm:@supabase/supabase-js@2";

const COUNTRIES = ["US", "IN", "UK", "CA", "BR", "AE"] as const;
type Country = (typeof COUNTRIES)[number];
const TMDB_REGION: Record<Country, string> = { US: "US", IN: "IN", UK: "GB", CA: "CA", BR: "BR", AE: "AE" };
const STEAM_CC: Record<Country, string> = { US: "us", IN: "in", UK: "gb", CA: "ca", BR: "br", AE: "ae" };
const UA = { "User-Agent": "LeDark/1.0 (catalogue sync)" };

type Title = {
  id: string; world: string; title: string; ext: Record<string, string | number>;
  curated_where: Record<string, { p: string; t: Offer["access"] }[]>;
};

/// Curated offers expanded to every country ('*' is the default for countries not listed).
function curatedOffers(t: Title): Offer[] {
  const w = t.curated_where ?? {};
  return COUNTRIES.flatMap((country) =>
    (w[country] ?? w["*"] ?? []).map((o) => ({ country, provider: o.p, access: o.t }))
  );
}
type Offer = { country: Country; provider: string; access: "sub" | "buy" | "free"; url?: string; price?: string };
type Details = {
  source: string; overview?: string; poster_url?: string; backdrop_url?: string; trailer_url?: string;
  genres?: string[]; people?: string[]; score?: number; score_count?: number; status?: string;
  extra?: Record<string, unknown>;
};
type Result = { details?: Details; offers?: Offer[]; offerSources?: string[] };

const env = (k: string) => {
  const v = Deno.env.get(k);
  if (!v) throw new Error(`Missing secret ${k}`);
  return v;
};

// ---------------------------------------------------------------- polite HTTP
// One token bucket per host. A 429 halves that host's rate and pauses it for
// Retry-After; every success creeps the rate back up (AIMD). Limiters live at
// module level, so a warm function keeps what it learned between runs.
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

type Metric = { calls: number; throttled: number; errors: number; ms: number };
let metrics: Record<string, Metric> = {};
const metric = (name: string) => (metrics[name] ??= { calls: 0, throttled: 0, errors: 0, ms: 0 });

class Limiter {
  private tokens: number;
  private last = Date.now();
  private rate: number;
  private pausedUntil = 0;
  constructor(readonly name: string, private readonly maxRate: number, private readonly burst: number) {
    this.rate = maxRate;
    this.tokens = burst;
  }
  async take() {
    for (;;) {
      const now = Date.now();
      if (this.pausedUntil > now) {
        await sleep(this.pausedUntil - now);
        continue;
      }
      this.tokens = Math.min(this.burst, this.tokens + ((now - this.last) / 1000) * this.rate);
      this.last = now;
      if (this.tokens >= 1) {
        this.tokens -= 1;
        return;
      }
      await sleep(Math.ceil(((1 - this.tokens) / this.rate) * 1000));
    }
  }
  pause(seconds: number) {
    this.pausedUntil = Math.max(this.pausedUntil, Date.now() + seconds * 1000);
  }
  throttled(retryAfterSeconds?: number) {
    this.rate = Math.max(this.maxRate / 16, this.rate / 2);
    this.pause(retryAfterSeconds ?? 2);
    metric(this.name).throttled++;
  }
  ok() {
    this.rate = Math.min(this.maxRate, this.rate * 1.05);
  }
}

// Published limits, with headroom: TMDB ~50/s per IP, AniList 30/min (often
// lowered), Open Library asks heavy users to stay near 1/s.
const LIMITERS: Record<string, Limiter> = {
  "api.themoviedb.org": new Limiter("tmdb", 30, 20),
  "graphql.anilist.co": new Limiter("anilist", 25 / 60, 2),
  "openlibrary.org": new Limiter("openlibrary", 1, 2),
  "api.rawg.io": new Limiter("rawg", 4, 4),
  "store.steampowered.com": new Limiter("steam", 1.5, 3),
};

async function getJson(url: string, init: RequestInit = {}, tries = 5): Promise<any> {
  const limiter = LIMITERS[new URL(url).host];
  const name = limiter?.name ?? new URL(url).host;
  for (let i = 0; ; i++) {
    await limiter?.take();
    const t0 = Date.now();
    let r: Response;
    try {
      r = await fetch(url, { ...init, headers: { ...UA, ...(init.headers ?? {}) } });
    } catch (e) {
      metric(name).errors++;
      if (i < tries - 1) {
        await sleep(1000 * 2 ** i + Math.random() * 500);
        continue;
      }
      throw e;
    }
    const m = metric(name);
    m.calls++;
    m.ms += Date.now() - t0;
    // AniList tells us how many calls are left this minute.
    const remaining = r.headers.get("x-ratelimit-remaining");
    if (limiter && remaining !== null && Number(remaining) <= 1) {
      const reset = Number(r.headers.get("x-ratelimit-reset"));
      limiter.pause(reset ? Math.max(1, reset - Date.now() / 1000) : 60);
    }
    if (r.ok) {
      limiter?.ok();
      return r.json();
    }
    if (r.status === 429 && i < tries - 1) {
      await r.body?.cancel();
      limiter?.throttled(Number(r.headers.get("retry-after")) || 2 ** (i + 1));
      continue;
    }
    if (r.status >= 500 && i < tries - 1) {
      await r.body?.cancel();
      m.errors++;
      await sleep(1000 * 2 ** i + Math.random() * 500);
      continue;
    }
    m.errors++;
    throw new Error(`${r.status} ${url.replace(/(key|api_key)=[^&]+/, "$1=***")}`);
  }
}

const everywhere = (o: Omit<Offer, "country">): Offer[] => COUNTRIES.map((country) => ({ ...o, country }));

// ---------------------------------------------------------------- fame
// How well known a title is, from its source's popularity count. A "gem" is
// little known AND well rated: the titles LeDark exists to surface.
type Fame = "famous" | "known" | "gem" | "obscure";
const FAME_LIMITS: Record<string, [famous: number, known: number, minGemScore: number]> = {
  movie: [10000, 5000, 7.3],   // TMDB vote_count
  tv: [5000, 1500, 7.3],       // TMDB vote_count
  manga: [150000, 50000, 7.5], // AniList popularity (members)
  game: [10000, 3000, 7.5],    // RAWG "added" (users with it in their library)
};
/// A hand-set label in the catalogue (titles.ext.fame) always wins: source
/// counts undercount recent releases and regional hits.
function fame(t: Title, kind: string, count?: number, score?: number): Fame | undefined {
  if (t.ext.fame) return t.ext.fame as Fame;
  const lim = FAME_LIMITS[kind];
  if (!lim || count == null) return undefined;
  if (count >= lim[0]) return "famous";
  if (count >= lim[1]) return "known";
  return (score ?? 0) >= lim[2] ? "gem" : "obscure";
}

// ---------------------------------------------------------------- tags
// Source keywords/tags/subjects folded into LeDark's subgenre vocabulary, so
// a search for "slasher" or "dark comedy" finds titles nobody tagged by hand.
const TAG_RULES: [RegExp, string][] = [
  [/slasher|masked killer|final girl/i, "slasher"],
  [/serial (killer|murder)/i, "serial-killer"],
  [/zombie|undead/i, "zombie"],
  [/ghost|haunt|possession|exorcis|demon|paranormal|supernatural/i, "supernatural"],
  [/body horror|body-horror|mutation/i, "body-horror"],
  [/folk horror|cults?|ritual|pagan/i, "folk-horror"],
  [/lovecraft|cosmic horror|eldritch/i, "cosmic"],
  [/vampire/i, "vampire"],
  [/monsters?|creature|kaiju/i, "creature"],
  [/survival/i, "survival"],
  [/revenge|vengeance/i, "revenge"],
  [/heist|con artist|swindl|robbery/i, "heist"],
  [/gangster|mafia|mob|cartel|yakuza|triad|organi[sz]ed crime/i, "gangster"],
  [/police|detective|investigat/i, "police"],
  [/war|soldier|military/i, "war"],
  [/prison|jail/i, "prison"],
  [/satire|satirical|parody/i, "satire"],
  [/dark comedy|black comedy|dark humou?r|dark-humor|black humou?r/i, "dark-comedy"],
  [/sex comedy|raunchy|crude humou?r|ecchi|sexual humou?r|toilet humou?r/i, "raunchy"],
  [/comedy|humou?r|funny|slapstick/i, "comedy"],
  [/horror/i, "horror"],
  [/gore|splatter|gory/i, "gore"],
  [/coming of age|coming-of-age|teen (comedy|drama|horror)/i, "coming-of-age"],
  [/dystopi|post-apocalyptic|apocalypse/i, "dystopia"],
  [/based on (a )?true|true story|biography|real events|true crime/i, "true-story"],
  [/cannibal/i, "cannibalism"],
  [/time (travel|loop)/i, "time-travel"],
  [/romance|romantic|love affair/i, "romance"],
];

// Content-warning terms worth keeping verbatim (the app groups them into
// "Dark, but not that" categories; keep in step with lib/core/warnings.dart).
const WARN_RE = new RegExp(
  [
    "sexual (violence|assault|abuse)", "\\brape", "non-?consen", "molest",
    "child(ren)? (death|abuse|sexual abuse|endangerment|trafficking|murder|harm|killer)",
    "death of (a )?child", "infanticide", "paedophil", "pedophil",
    "animal (death|harm|cruelty|abuse|killing)", "killing (an )?animal",
    "death of (a |his |her )?(dog|pet|cat|horse)", "dog (dies|killed)", "dead dog",
    "suicid", "self[- ]?harm", "self[- ]?mutilat", "tortur", "cannibal", "incest",
    "domestic (abuse|violence)", "spousal abuse", "emotional abuse",
    "abusive (relationship|husband|wife|parent|father|mother)",
    "drug (use|abuse|addiction)", "addict", "heroin", "overdose", "alcoholi",
    "miscarriage", "stillbirth", "pregnancy loss", "forced abortion",
  ].join("|"),
  "i",
);

function warnTerms(...sources: (string | undefined | null)[][]): string[] {
  const out = new Set<string>();
  for (const list of sources) for (const s of list) if (s && WARN_RE.test(s)) out.add(s);
  return [...out].sort();
}

function deriveTags(...sources: (string | undefined | null)[][]): string[] {
  const out = new Set<string>();
  for (const list of sources) {
    for (const s of list) {
      if (!s) continue;
      for (const [re, tag] of TAG_RULES) if (re.test(s)) out.add(tag);
    }
  }
  return [...out].sort();
}

// ---------------------------------------------------------------- provider names
// TMDB lists every plan as its own provider ("Netflix Standard with Ads",
// "HBO Max Amazon Channel"). Fold them into the service people know, using
// the same names as the app's services list.
const PROVIDER_ALIASES: Record<string, string> = {
  "Amazon Prime Video": "Prime Video",
  "Amazon Prime Video Free": "Prime Video",
  "VIZ": "VIZ Manga",
  "Amazon Video": "Prime Video",
  "Apple TV Store": "Apple TV",
  "Apple TV Plus": "Apple TV+",
  "Google Play Movies": "Google Play",
  "Fandango At Home": "Fandango At Home",
  "Hotstar": "JioHotstar",
  "Disney Plus": "Disney+",
  "Paramount Plus": "Paramount+",
  "Sky Go": "Sky",
  "Now TV": "NOW",
  "Now TV Cinema": "NOW",
  "Paramount Plus Premium": "Paramount+",
  "Paramount Plus Essential": "Paramount+",
  "Peacock Premium": "Peacock",
  "Peacock Premium Plus": "Peacock",
  "Britbox": "BritBox",
  "Tubi TV": "Tubi",
  "Fandango at Home Free": "Fandango At Home",
  "STUDIOCANAL PRESENTS": "Studiocanal Presents",
  "Curzon Home Cinema": "Curzon",
  "MGM Plus": "MGM+",
};

/// Storefronts that are aggregators, not places to watch.
const NOT_A_PROVIDER = new Set(["JustWatch TV Store"]);

export function cleanProvider(name: string): string {
  const base = name
    .replace(/\s+(Standard|Basic|Premium)?\s*with Ads$/i, "")
    .replace(/\s+Free with Ads$/i, "")
    .replace(/\s+(Amazon|Apple TV|Roku Premium|Prime Video) Channels?$/i, "")
    .trim();
  return PROVIDER_ALIASES[base] ?? base;
}

// ---------------------------------------------------------------- TMDB (TV + movies)
async function tmdb(t: Title): Promise<Result> {
  const type = (t.ext.tmdb_type as string) ?? "tv";
  const extra = type === "tv" ? "aggregate_credits,content_ratings,keywords" : "credits,release_dates,keywords";
  const d = await getJson(
    `https://api.themoviedb.org/3/${type}/${t.ext.tmdb_id}?language=en-US&append_to_response=watch/providers,videos,${extra}`,
    { headers: { Authorization: `Bearer ${env("TMDB_READ_ACCESS_TOKEN")}` } },
  );
  const img = (p?: string, size = "w500") => (p ? `https://image.tmdb.org/t/p/${size}${p}` : undefined);
  const videos: any[] = d.videos?.results ?? [];
  // Best YouTube trailer: official first, then highest upload resolution
  // (TMDB "size": 1080/720/480), then "Trailer" over teasers, then newest.
  const rank = (v: any) =>
    (v.official ? 10000 : 0) + (v.size ?? 0) * 2 + (v.type === "Trailer" ? 500 : v.type === "Teaser" ? 100 : 0);
  const trailer = videos
    .filter((v) => v.site === "YouTube" && (v.type === "Trailer" || v.type === "Teaser") && v.key)
    .sort((a, b) => rank(b) - rank(a) || String(b.published_at).localeCompare(String(a.published_at)))[0];
  const cast: any[] = (d.aggregate_credits ?? d.credits)?.cast ?? [];
  const creators: string[] = (d.created_by ?? []).map((c: any) => c.name);
  const certs: Record<string, string> = {};
  for (const c of COUNTRIES) {
    const r = TMDB_REGION[c];
    const cert = type === "tv"
      ? d.content_ratings?.results?.find((x: any) => x.iso_3166_1 === r)?.rating
      : d.release_dates?.results?.find((x: any) => x.iso_3166_1 === r)?.release_dates?.find((x: any) => x.certification)?.certification;
    if (cert) certs[c] = cert;
  }

  const offers: Offer[] = [];
  const wp = d["watch/providers"]?.results ?? {};
  const kinds: [string, Offer["access"]][] = [["flatrate", "sub"], ["free", "free"], ["ads", "free"], ["buy", "buy"], ["rent", "buy"]];
  for (const c of COUNTRIES) {
    const region = wp[TMDB_REGION[c]];
    if (!region) continue;
    const seen = new Set<string>();
    for (const [kind, access] of kinds) {
      for (const p of region[kind] ?? []) {
        const provider = cleanProvider(p.provider_name);
        if (NOT_A_PROVIDER.has(provider)) continue;
        // A channel add-on (e.g. "HBO Max Amazon Channel") is still a subscription.
        const key = `${provider}|${access}`;
        if (seen.has(key)) continue;
        seen.add(key);
        // TMDB's region.link is its own watch page, which forwards to
        // JustWatch: no link here, so the app opens the service itself.
        offers.push({ country: c, provider, access });
      }
    }
  }

  return {
    details: {
      source: "tmdb",
      overview: d.overview || undefined,
      poster_url: img(d.poster_path),
      backdrop_url: img(d.backdrop_path, "w780"),
      trailer_url: trailer ? `https://www.youtube.com/watch?v=${trailer.key}` : undefined,
      genres: (d.genres ?? []).map((g: any) => g.name),
      people: [...creators.map((n) => `${n} (creator)`), ...cast.slice(0, 6).map((c) => c.name)],
      score: d.vote_average ? Math.round(d.vote_average * 10) / 10 : undefined,
      score_count: d.vote_count,
      status: type === "tv"
        ? [d.status, d.number_of_seasons && `${d.number_of_seasons} seasons`, d.number_of_episodes && `${d.number_of_episodes} episodes`].filter(Boolean).join(" · ")
        : [d.status, d.runtime && `${d.runtime} min`].filter(Boolean).join(" · "),
      extra: {
        fame: fame(t, type, d.vote_count, d.vote_average),
        tags: deriveTags(
          (d.genres ?? []).map((g: any) => g.name),
          (d.keywords?.keywords ?? d.keywords?.results ?? []).map((k: any) => k.name),
        ),
        warn: warnTerms((d.keywords?.keywords ?? d.keywords?.results ?? []).map((k: any) => k.name)),
        origin: [...new Set<string>([...(d.origin_country ?? []), d.original_language].filter(Boolean))],
        certifications: certs,
        trailer: trailer
          ? { key: trailer.key, size: trailer.size, name: trailer.name, official: trailer.official, type: trailer.type }
          : undefined,
        networks: (d.networks ?? []).map((n: any) => n.name),
        imdb_id: d.imdb_id ?? undefined,
      },
    },
    offers,
    offerSources: ["tmdb"],
  };
}

// ---------------------------------------------------------------- AniList (manga), one call for all
const ANILIST_QUERY = `query($ids:[Int]){Page(perPage:50){media(id_in:$ids,type:MANGA){
  id description(asHtml:false) status chapters volumes averageScore popularity genres countryOfOrigin
  tags{name rank isMediaSpoiler}
  coverImage{extraLarge} bannerImage
  staff(perPage:4){edges{role node{name{full}}}}
  externalLinks{site type language url}
  relations{edges{relationType node{type format title{english romaji}}}}
}}}`;
// Readers that only work in some countries. Anything else counts as global.
const READER_REGIONS: Record<string, Country[]> = {
  "K MANGA": ["US"],
  "VIZ": ["US", "CA", "UK"],
  "Shonen Jump": ["US", "CA", "UK"],
  "Comikey": ["US", "CA", "UK"],
};
const FREE_READERS = new Set(["WEBTOON", "Tapas", "MANGA Plus", "MANGA Plus by SHUEISHA"]);

async function anilistAll(titles: Title[]): Promise<Map<string, Result>> {
  const byAnilist = new Map(titles.map((t) => [Number(t.ext.anilist_id), t]));
  const out = new Map<string, Result>();
  const ids = [...byAnilist.keys()].filter((x) => x);
  for (let i = 0; i < ids.length; i += 50) {
    const j = await getJson("https://graphql.anilist.co", {
      method: "POST",
      headers: { "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({ query: ANILIST_QUERY, variables: { ids: ids.slice(i, i + 50) } }),
    });
    for (const m of j.data.Page.media) {
      const t = byAnilist.get(m.id)!;
      const offers: Offer[] = [];
      const seen = new Set<string>();
      for (const l of m.externalLinks ?? []) {
        if (l.type !== "STREAMING" || (l.language && l.language !== "English") || seen.has(l.site)) continue;
        seen.add(l.site);
        const access: Offer["access"] = FREE_READERS.has(l.site) ? "free" : "sub";
        for (const country of READER_REGIONS[l.site] ?? COUNTRIES) {
          offers.push({ country, provider: cleanProvider(l.site), access, url: l.url });
        }
      }
      const clean = (s?: string) => s?.replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]+>/g, "").replace(/\n{3,}/g, "\n\n").trim();
      out.set(t.id, {
        details: {
          source: "anilist",
          overview: clean(m.description),
          poster_url: m.coverImage?.extraLarge,
          backdrop_url: m.bannerImage ?? undefined,
          genres: m.genres ?? [],
          people: (m.staff?.edges ?? []).map((e: any) => `${e.node.name.full} (${e.role})`),
          score: m.averageScore ? m.averageScore / 10 : undefined,
          score_count: m.popularity,
          status: [m.status, m.chapters && `${m.chapters} chapters`, m.volumes && `${m.volumes} volumes`].filter(Boolean).join(" · "),
          extra: {
            fame: fame(t, "manga", m.popularity, m.averageScore ? m.averageScore / 10 : undefined),
            tags: deriveTags(m.genres ?? [], (m.tags ?? []).filter((x: any) => x.rank >= 60 && !x.isMediaSpoiler).map((x: any) => x.name)),
            warn: warnTerms((m.tags ?? []).filter((x: any) => x.rank >= 40).map((x: any) => x.name)),
            origin: m.countryOfOrigin ? [m.countryOfOrigin] : [],
            adaptations: (m.relations?.edges ?? [])
              .filter((e: any) => e.relationType === "ADAPTATION")
              .map((e: any) => `${e.node.format ?? e.node.type}: ${e.node.title.english ?? e.node.title.romaji}`),
          },
        },
        // AniList knows the reading apps; our curated list adds stores that sell
        // the volumes (Kindle, BookWalker), so every country keeps an option.
        offers: offers.length ? [...offers, ...curatedOffers(t)] : undefined,
        offerSources: offers.length ? ["anilist"] : undefined,
      });
    }
  }
  return out;
}

// ---------------------------------------------------------------- Open Library (books)
async function openlibrary(t: Title): Promise<Result> {
  const id = t.ext.openlibrary_id;
  const [w, r] = await Promise.all([
    getJson(`https://openlibrary.org/works/${id}.json`),
    getJson(`https://openlibrary.org/works/${id}/ratings.json`).catch(() => null),
  ]);
  const desc = typeof w.description === "string" ? w.description : w.description?.value;
  const cover = (w.covers ?? []).find((c: number) => c > 0);
  return {
    details: {
      source: "openlibrary",
      overview: desc?.replace(/\(\[source\].*$/s, "").replace(/-{5,}[\s\S]*$/, "").trim() || undefined,
      poster_url: cover ? `https://covers.openlibrary.org/b/id/${cover}-L.jpg` : undefined,
      genres: (w.subjects ?? []).filter((s: string) => s.length < 30 && !/^(nyt:|new york times|fiction, )/i.test(s)).slice(0, 6),
      score: r?.summary?.average ? Math.round(r.summary.average * 20) / 10 : undefined, // 5-star -> 10
      score_count: r?.summary?.count,
      extra: {
        first_publish: w.first_publish_date,
        fame: fame(t, "book"),
        tags: deriveTags((w.subjects ?? []).slice(0, 40)),
        warn: warnTerms((w.subjects ?? []).slice(0, 80)),
      },
    },
  };
}

// ---------------------------------------------------------------- RAWG + Steam (games)
const RAWG_STORES: Record<number, string> = {
  1: "Steam", 2: "Xbox", 3: "PlayStation Store", 4: "App Store", 5: "GOG", 6: "Nintendo eShop",
  7: "Xbox", 8: "Google Play", 9: "itch.io", 11: "Epic Games Store",
};

async function rawg(t: Title): Promise<Result> {
  const key = env("RAWG_API_KEY");
  const [g, s] = await Promise.all([
    getJson(`https://api.rawg.io/api/games/${t.ext.rawg_id}?key=${key}`),
    getJson(`https://api.rawg.io/api/games/${t.ext.rawg_id}/stores?key=${key}`),
  ]);
  const offers: Offer[] = [];
  const seen = new Set<string>();
  for (const st of s.results ?? []) {
    const name = RAWG_STORES[st.store_id];
    if (!name || seen.has(name)) continue;
    seen.add(name);
    offers.push(...everywhere({ provider: name, access: "buy", url: st.url || undefined }));
  }
  const steamId = t.ext.steam_appid;
  if (steamId) {
    if (!seen.has("Steam")) offers.push(...everywhere({ provider: "Steam", access: "buy" }));
    for (const c of COUNTRIES) {
      try {
        const j = await getJson(`https://store.steampowered.com/api/appdetails?appids=${steamId}&cc=${STEAM_CC[c]}&filters=price_overview`);
        const p = j?.[String(steamId)]?.data?.price_overview;
        const row = offers.find((o) => o.country === c && o.provider === "Steam");
        if (row) {
          row.url = `https://store.steampowered.com/app/${steamId}/`;
          if (p) row.price = p.final_formatted;
        }
      } catch (_) { /* price is optional */ }
    }
  }
  return {
    details: {
      source: "rawg",
      overview: g.description_raw || undefined,
      poster_url: g.background_image ?? undefined,
      backdrop_url: g.background_image_additional ?? undefined,
      genres: (g.genres ?? []).map((x: any) => x.name),
      people: (g.developers ?? []).map((x: any) => x.name),
      score: g.metacritic ? g.metacritic / 10 : g.rating ? Math.round(g.rating * 20) / 10 : undefined,
      score_count: g.ratings_count,
      status: g.released ? `Released ${g.released}` : undefined,
      extra: {
        fame: fame(t, "game", g.added, g.metacritic ? g.metacritic / 10 : g.rating * 2),
        tags: deriveTags((g.genres ?? []).map((x: any) => x.name), (g.tags ?? []).filter((x: any) => x.language === "eng").map((x: any) => x.name)),
        platforms: (g.platforms ?? []).map((p: any) => p.platform.name),
        esrb: g.esrb_rating?.name,
        metacritic: g.metacritic,
        playtime_hours: g.playtime || undefined,
      },
    },
    offers,
    offerSources: ["rawg", "steam"],
  };
}

// ---------------------------------------------------------------- write

async function save(db: SupabaseClient, t: Title, r: Result) {
  if (r.details) {
    const { error } = await db.from("title_details").upsert({
      title_id: t.id, ...r.details, fetched_at: new Date().toISOString(),
    });
    if (error) throw new Error(`details: ${error.message}`);
  }
  if (r.offers && r.offerSources) {
    const del = await db.from("availability").delete().eq("title_id", t.id);
    if (del.error) throw new Error(`availability delete: ${del.error.message}`);
    const rows = dedupe(r.offers).map((o) => ({
      title_id: t.id, country: o.country, provider: o.provider, access: o.access,
      url: o.url ?? null, price: o.price ?? null, source: r.offerSources![0],
    }));
    if (rows.length) {
      const ins = await db.from("availability").insert(rows);
      if (ins.error) throw new Error(`availability insert: ${ins.error.message}`);
    }
  }
}

/// One row per country + provider + access; the first one (with a direct link) wins.
function dedupe(offers: Offer[]): Offer[] {
  const m = new Map<string, Offer>();
  for (const o of offers) {
    const k = `${o.country}|${o.provider}|${o.access}`;
    if (!m.has(k)) m.set(k, o);
  }
  return [...m.values()];
}

async function pool<T>(items: T[], n: number, fn: (x: T) => Promise<void>) {
  const queue = [...items];
  await Promise.all(Array.from({ length: n }, async () => {
    while (queue.length) await fn(queue.shift()!);
  }));
}

// ---------------------------------------------------------------- crawler v2
// Incremental, resumable, polite. Jobs live in sync_queue (one per title and
// source); a run claims what is due, works until its time budget is spent,
// and the next run carries on. Modes:
//   ?mode=enqueue  add jobs for new titles
//   ?mode=changes  mark titles TMDB says changed in the last day as due now
//   ?mode=work     process due jobs (default)
//   ?mode=all      enqueue + changes + work
//   &full=1        mark everything due first (a full refresh)
//   &budget=ms     time budget for work (default 100000)

type Source = "tmdb" | "anilist" | "openlibrary";

/// How long a fresh result stays good. A little jitter spreads the load.
const TTL_HOURS: Record<Source, number> = { tmdb: 24, anilist: 72, openlibrary: 24 * 30 };
const nextDue = (src: Source) =>
  new Date(Date.now() + TTL_HOURS[src] * 3600_000 * (0.9 + Math.random() * 0.2)).toISOString();
/// 5 min, 10, 20 ... capped at a day.
const backoff = (attempts: number) =>
  new Date(Date.now() + Math.min(5 * 60_000 * 2 ** attempts, 24 * 3600_000)).toISOString();

/// Jobs claimed per round, and how many run at once (the limiter sets the pace).
const BATCH: Record<Source, { claim: number; parallel: number }> = {
  tmdb: { claim: 40, parallel: 8 },
  anilist: { claim: 50, parallel: 1 }, // one GraphQL call covers all 50
  openlibrary: { claim: 10, parallel: 2 },
};

async function finishOk(db: SupabaseClient, id: string, src: Source) {
  await db.from("sync_queue").update({
    due_at: nextDue(src), attempts: 0, last_error: null, last_ok_at: new Date().toISOString(), locked_until: null,
  }).eq("title_id", id).eq("source", src);
}

async function finishFail(db: SupabaseClient, id: string, src: Source, attempts: number, error: string) {
  await db.from("sync_queue").update({
    due_at: backoff(attempts), attempts: attempts + 1, last_error: error.slice(0, 300), locked_until: null,
  }).eq("title_id", id).eq("source", src);
}

async function workSource(
  db: SupabaseClient, src: Source, deadline: number,
  tally: { ok: number; failed: number; errors: { id: string; error: string }[] },
) {
  // Leave time to write results before the platform stops the function.
  while (deadline - Date.now() > 15_000) {
    const claim = await db.rpc("claim_sync_jobs", { p_source: src, p_limit: BATCH[src].claim, p_lease_seconds: 180 });
    if (claim.error) throw new Error(`claim ${src}: ${claim.error.message}`);
    const jobs = claim.data as { title_id: string; attempts: number }[];
    if (!jobs.length) return;
    const attemptsOf = new Map(jobs.map((j) => [j.title_id, j.attempts]));
    const { data: rows, error } = await db.from("titles").select("id, world, title, ext, curated_where")
      .in("id", jobs.map((j) => j.title_id));
    if (error) throw new Error(error.message);
    const titles = rows as Title[];

    const fail = async (t: Title, e: unknown) => {
      const msg = String((e as Error)?.message ?? e);
      tally.failed++;
      if (tally.errors.length < 25) tally.errors.push({ id: t.id, error: `${src}: ${msg}` });
      await finishFail(db, t.id, src, attemptsOf.get(t.id) ?? 0, msg);
    };
    const succeed = async (t: Title, r: Result) => {
      await save(db, t, r);
      await finishOk(db, t.id, src);
      tally.ok++;
    };

    if (src === "anilist") {
      try {
        const results = await anilistAll(titles);
        for (const t of titles) {
          const r = results.get(t.id);
          if (r) await succeed(t, r).catch((e) => fail(t, e));
          else await fail(t, "not returned by AniList");
        }
      } catch (e) {
        for (const t of titles) await fail(t, e);
      }
    } else {
      const fetcher = src === "tmdb" ? tmdb : openlibrary;
      await pool(titles, BATCH[src].parallel, async (t) => {
        try {
          await succeed(t, await fetcher(t));
        } catch (e) {
          await fail(t, e);
        }
      });
    }
  }
}

/// Titles TMDB reports as changed in the last day become due now.
async function tmdbChanges(db: SupabaseClient): Promise<number> {
  const changed = new Set<string>();
  const h = { headers: { Authorization: `Bearer ${env("TMDB_READ_ACCESS_TOKEN")}` } };
  for (const kind of ["tv", "movie"]) {
    for (let page = 1, pages = 1; page <= pages && page <= 50; page++) {
      const j = await getJson(`https://api.themoviedb.org/3/${kind}/changes?page=${page}`, h);
      pages = j.total_pages ?? 1;
      for (const r of j.results ?? []) changed.add(`${kind}:${r.id}`);
    }
  }
  const { data } = await db.from("titles").select("id, ext").eq("world", "tv").eq("published", true);
  const ids = (data ?? [])
    .filter((t: any) => changed.has(`${t.ext.tmdb_type ?? "tv"}:${t.ext.tmdb_id}`))
    .map((t: any) => t.id);
  if (!ids.length) return 0;
  const r = await db.rpc("mark_due", { p_source: "tmdb", p_title_ids: ids });
  return (r.data as number) ?? 0;
}

/// Constant-time string compare, so the token can't be guessed by timing.
function sameSecret(a: string, b: string): boolean {
  if (!a || !b || a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req) => {
  const url = Deno.env.get("SUPABASE_URL")!;
  const params = new URL(req.url).searchParams;
  const forbidden = () => Response.json({ error: "Forbidden" }, { status: 403 });

  // Ways in (a third, the scheduler's one-time code, is handled first below):
  //  1. A scheduler sends the crawl-only token (x-crawl-token). It can start a
  //     normal crawl and nothing else; the function writes with its own key.
  //  2. The owner's tool sends the secret key, which can also force `full`.
  const crawlToken = req.headers.get("x-crawl-token") ?? "";
  const crawlNonce = req.headers.get("x-crawl-nonce") ?? "";
  let db: SupabaseClient;
  if (crawlNonce) {
    // 3. The database's own scheduler: a one-time code it just generated.
    const ownKey = Deno.env.get("LEDARK_SECRET_KEY");
    if (!ownKey || params.get("full") === "1") return forbidden();
    db = createClient(url, ownKey, { auth: { persistSession: false } });
    const burned = await db.rpc("consume_crawl_nonce", { p_nonce: crawlNonce });
    if (burned.error || burned.data !== true) return forbidden();
  } else if (crawlToken) {
    const ownKey = Deno.env.get("LEDARK_SECRET_KEY");
    if (!ownKey || !sameSecret(crawlToken, Deno.env.get("CRAWL_TOKEN") ?? "")) return forbidden();
    if (params.get("full") === "1") return Response.json({ error: "full refresh needs the secret key" }, { status: 403 });
    db = createClient(url, ownKey, { auth: { persistSession: false } });
  } else {
    const key = req.headers.get("apikey") ?? req.headers.get("authorization")?.replace(/^Bearer\s+/i, "") ?? "";
    if (!key) return forbidden();
    db = createClient(url, key, { auth: { persistSession: false } });
  }

  // Whatever the way in, the database must see the service role.
  const who = await db.rpc("caller_role");
  if (who.error || who.data !== "service_role") return forbidden();

  const mode = params.get("mode") ?? "work";
  const budget = Math.min(Number(params.get("budget") ?? 100_000), 140_000);
  const only = params.get("source") as Source | null;
  const started = Date.now();
  const deadline = started + budget;
  metrics = {};
  const out: Record<string, unknown> = { mode };

  const run = await db.from("sync_runs").insert({ scope: `${mode}${only ? `:${only}` : ""}` }).select("id").single();
  const tally = { ok: 0, failed: 0, errors: [] as { id: string; error: string }[] };
  try {
    if (mode === "enqueue" || mode === "all") {
      out.enqueued = (await db.rpc("enqueue_sync_jobs")).data;
    }
    if (params.get("full") === "1") {
      let q = db.from("sync_queue").update({ due_at: new Date().toISOString() }).neq("source", "");
      if (only) q = q.eq("source", only);
      await q;
      out.full = true;
    }
    if (mode === "changes" || mode === "all") {
      out.tmdb_changed = await tmdbChanges(db);
    }
    if (mode === "work" || mode === "all") {
      const sources: Source[] = only ? [only] : ["tmdb", "anilist", "openlibrary"];
      await Promise.all(sources.map((src) => workSource(db, src, deadline, tally)));
    }
  } catch (e) {
    tally.errors.push({ id: "-", error: String((e as Error).message ?? e) });
  }

  const queue = (await db.rpc("queue_stats")).data;
  const perSource = Object.fromEntries(
    Object.entries(metrics).map(([k, m]) => [k, { ...m, avg_ms: m.calls ? Math.round(m.ms / m.calls) : 0 }]),
  );
  const summary = {
    ...out, ok: tally.ok, failed: tally.failed, seconds: Math.round((Date.now() - started) / 1000),
    http: perSource, queue, errors: tally.errors,
  };
  if (run.data) {
    await db.from("sync_runs").update({
      finished_at: new Date().toISOString(), ok: tally.ok, failed: tally.failed, errors: tally.errors,
      metrics: { http: perSource, queue, seconds: summary.seconds, ...out },
    }).eq("id", run.data.id);
  }
  return Response.json(summary);
});

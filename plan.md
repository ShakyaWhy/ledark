# After Dark Universe — Build Plan

**Product:** After Dark Universe — What to watch, read, and play tonight.
**Tagline:** One app. One mood. Four worlds. For grown-ups only.
**Scope:** US-first, Global-ready (US, India, UK, Canada, Brazil, UAE + 36 more)
**Age:** 18+ only. Mature content = dark, bold, intense themes. NOT porn.
**Status:** Build-ready plan. Companion to interactive walkthrough.

---

## 1. The Problem

- Netflix, Prime, Hotstar have 50,000+ titles. Users scroll 25 mins and watch nothing.
- Searching "mature" on Google returns porn, not real 18+ shows/books/games.
- Discovery is fragmented: JustWatch for TV, StoryGraph for books, Lezhin for manga, Steam for games. No one connects them.
- No app filters by *how mature* something is, by mood, or by country availability.

## 2. The Solution

One 18+ guide app with 4 tabs, 1 mood engine:

| Tab | What it is | Example |
|---|---|---|
| TV & Movies | 18+ shows + movies | Breaking Bad, Dark, Mirzapur, True Detective, Money Heist, Peaky Blinders, Succession, Ozark, Narcos, Squid Game, The Boys, Game of Thrones |
| Manga / Comics | Seinen, Josei, Manhwa, Webtoon | Berserk, Vagabond, Vinland Saga, Attack on Titan, Solo Leveling, Tower of God, Kingdom, Monster, 20th Century Boys, Blade of the Immortal, Goodnight Punpun, Omniscient Reader |
| Books | Dark novels, thrillers, web novels | Gone Girl, The Silent Patient, The Girl with the Dragon Tattoo, Sharp Objects, Behind Her Eyes, The Housemaid, Verity, The Push, A Court of Thorns and Roses, Fourth Wing, Haunting Adeline, The Last House on Needless Street |
| Games | Mature story-driven games | The Last of Us Part I, Red Dead Redemption 2, The Witcher 3, Baldur's Gate 3, Elden Ring, God of War, Disco Elysium, Cyberpunk 2077, Alan Wake 2, Hades II, Silent Hill 2 Remake, Black Myth: Wukong |

**Core UX promise:** Pick a mood → Get 1 TV + 1 Manga + 1 Book + 1 Game in 10 seconds, with where to get it in *your* country.

## 3. Killer Features (Moat)

1. **Mood, Not Genre**
   - Moods: Dark & Addictive, Bold & Uncensored, Mind-Bending Twists, Slow Burn Crime, Psychological, Gore, Dark Romance, Dark Fantasy
   - User picks 1-3 moods, not "Thriller".

2. **Real Maturity Filter (Own Curation)**
   - 1-10 bars: Violence, Language, Bold Scenes, Gore, Spice
   - Trigger warnings toggle: ON/OFF
   - No API gives this. This is manually curated for top 500 titles at launch. This is the moat.

3. **Where To Watch / Read / Play By Country**
   - Toggle: US / India / UK / Canada / Brazil / UAE
   - Example: Money Heist = Netflix US, Netflix India, Netflix UK (same). Mirzapur = Prime India/US, unavailable UAE (geo-filter).
   - Show price + link out. Never host video/chapters.

4. **No-Spoiler Synopses**
   - 1-line vibe, not plot. TMDB overviews spoil endings — rewrite them.

5. **Cross-Media Recommendations**
   - "If you liked Berserk manga → Watch Berserk anime → Play Elden Ring → Read Vinland Saga"
   - No competitor does this across media.

6. **18+ Safety System**
   - Age gate on first launch (DOB)
   - PIN lock for Mature mode
   - Hide Mature Content toggle (for shared phones / strict countries)
   - Default OFF in UAE / strict regions

7. **My List + Alerts**
   - Mixed list: TV + Manga + Books + Games in one list
   - Alerts: "Season 2 drops", "Chapter 120 out", "Price drop on Steam"

## 4. Competitor Map — Where We Win

| Feature | After Dark | JustWatch | Reelgood | StoryGraph | LudScout / NXTO | Mosaic / Purplecast | Lezhin / INKR |
|---|---|---|---|---|---|---|---|
| TV & Movies | Yes | Yes | Yes | No | No | Yes | No |
| Manga / Comics | Yes | No | No | No | No | Partial | Yes |
| Books | Yes | No | No | Yes | No | Partial | No |
| Games | Yes | No | No | No | Yes | Partial | No |
| Cross-media recs | Yes | No | No | No | No | Partial | No |
| Mood search (dark/bold) | Yes | No | No | Soft only | Soft only | No | No |
| Maturity filter 1-10 | Yes | No | No | No | No | No | No |
| Trigger warnings | Yes | No | No | No | No | No | No |
| 18+ Gate + PIN | Yes | No | No | No | No | No | Partial |
| Where to watch by country | Yes | Yes | Yes | No | No | No | Partial |
| No-spoiler synopsis | Yes | No | No | No | No | No | No |

**Positioning:** Not a better JustWatch. The ONLY 18+ cross-media guide.

- JustWatch: Profitable, ~70% revenue from targeted trailers, ~20% from affiliate. Will never go 18+ only (loses families).
- Reelgood: 10M+ users, monetizes via B2B data licensing to Roku, Microsoft, smart TV makers.
- StoryGraph: Best books mood finder, books only.
- LudScout/NXTO: Best Steam mood finder, requires Steam library, games only.
- Lezhin/INKR/MANGA Plus: Fragmented manga readers. App Store = censored version, web = full version. No TV/books/games.
- Mosaic/Purplecast/Titlefindr/TasteRay: Tiny cross-media trackers, not finders. No maturity, no where-to-watch.

## 5. APIs — Do NOT Host Them, Call Them

You do NOT host TMDB / etc. You call them. You host only your own tiny backend (see Section 6).

| Layer | API | Cost | What It Gives |
|---|---|---|---|
| TV Content | TMDB API | Free | Poster, overview, cast, genres, trailers, certifications (TV-MA, R, 18+), watch providers endpoint `GET /movie/{id}/watch/providers` |
| TV Where-to-Watch (V2) | Streaming Availability API | Free 1k/mo → $49/mo for 25k | Accurate deep links, 65 countries, commercial use allowed |
| TV Where-to-Watch (Alt) | Watchmode API | Free 2.5k credits → ~$349/mo | 436 services, 54 countries, deep links |
| TV Where-to-Watch (Later) | JustWatch Partner API | Enterprise, apply only | 120+ countries, source of truth |
| Manga Metadata | MangaDex API + AniList API + Jikan (MyAnimeList) | Free | Title, chapters, genres, ratings, tags |
| Books Metadata | Open Library API + Google Books API | Free | Title, author, cover, ratings, description |
| Games Metadata | Steam API (Steam Web API + Storefront API) | Free | Price, rating, tags, screenshots, description |
| Ratings Enrichment | OMDb API | Free 1k/day | IMDb, Rotten Tomatoes, Metascore, Rated |
| Tracking / Lists | Trakt API | Free | Certifications, cross-IDs TMDB↔IMDb↔TVDB, watch history |

**What NO API gives you (you build):**
- Mood tags (Dark & Addictive, etc.)
- Maturity bars 1-10 (Violence / Language / Bold Scenes / Gore / Spice)
- No-spoiler synopses
- Trigger warnings

**Limits to know:**
- TMDB watch providers data is sourced from JustWatch, can lag by days/weeks, and does NOT give direct deep-links to Netflix (provider name only).
- Netflix has NO public affiliate program since 2020 (used to pay $10-$25). Do not rely on Netflix affiliate.

## 6. Architecture — App-Only First, Then Tiny Backend

### V1: App-Only (Weeks 1-4, $0 hosting)
```
App -> TMDB / MangaDex / Open Library / Steam (direct)
App local storage: My List, preferences
JSON file in app: 500 curated titles + mood + maturity data
```
- Pros: $0, launch in 2 weeks.
- Cons: API key in app can be stolen. Updates require App Store review.

### V2: App + Supabase / Firebase (Month 2+, $0 to ~$25/mo)
```
App -> YOUR Backend (Supabase Edge Functions) -> TMDB / Streaming Availability / etc.
Backend: Hides API keys, caches TMDB calls (call once, serve 10k users), stores your moat data.
DB: Postgres (Supabase) or Firestore (Firebase)
```
- Use Supabase if you like SQL. Use Firebase if you use Flutter/React Native.
- Free tier covers 10k-50k users.

### Supabase Schema (Minimal)
```sql
-- shows (TV + Movies)
shows(id, tmdb_id, title, year, type, overview_nospoiler, poster_url, rating, certification, moods[], maturity_violence, maturity_language, maturity_bold, maturity_gore, maturity_spice, triggers[], created_at)

-- comics (Manga / Manhwa / Webtoon)
comics(id, mangadex_id, anilist_id, title, year, type, author, status, overview_nospoiler, cover_url, rating, moods[], maturity_*, triggers[])

-- books
books(id, openlibrary_id, googlebooks_id, title, author, year, overview_nospoiler, cover_url, rating, moods[], maturity_*, triggers[])

-- games
games(id, steam_id, title, year, developer, overview_nospoiler, cover_url, rating, price_usd, moods[], maturity_*, triggers[])

-- availability (where to get it, per country)
availability(id, content_type, content_id, country_code, provider_name, provider_type, price, deep_link, updated_at)

-- user lists
user_lists(user_id, content_type, content_id, status, created_at) -- status: want, watching/reading/playing, done

-- user_prefs
user_prefs(user_id, country, services[], moods[], maturity_max, triggers_on, pin_enabled)
```

### Onboarding Flow (90 seconds to first recommendation)
1. Splash + Age Gate (DOB, 18+)
2. Country + Services (Netflix, Prime, Max, Hulu, Disney+, Hotstar, VIZ, Lezhin, Steam, Kindle)
3. Mood Picker (pick 1-3 moods)
4. Maturity Comfort (sliders for Violence / Gore / Spice)
5. Home Feed → First 4 picks (1 per tab)

## 7. Monetization — Can It Really Earn?

Proven model: JustWatch is profitable. Reelgood built 10M users then sold data to Roku/Microsoft.

**Do NOT rely on Netflix affiliate (pays $0).**

Real affiliate payouts (2026):
- Amazon Prime Video: $2-$3 per free trial (Amazon Associates)
- Paramount+: $10-$12 per sale
- Hulu: Up to $9.60 per sale
- Apple TV+: via Apple Performance Partners
- Disney+: ~8% per sale (regional)
- Books: Amazon 4-10% per book, Audible ~$15 per trial
- Games: Steam / Humble affiliate, small %

### Revenue Streams
1. **Pro Subscription:** $2.99/mo or $19.99/year
   - Unlimited mood search, cross-recommendations, hide seen, chapter/season alerts
2. **Affiliate:** TV + Manga + Books + Games clicks
3. **Sponsored / Trailer Ads (Later, like JustWatch):** Studios pay to promote trailers to your 18+ audience. JustWatch gets ~70% revenue from this.
4. **B2B Data (Long-term, like Reelgood):** "What mature shows are trending in India vs US this week?" — sell to studios/publishers.

### Realistic Math
- **10k users:** 2% Pro (200 × $2.99 = $598/mo) + 5k clicks × 2% × $5 = $500/mo → ~$1,100/mo
- **100k users:** 3% Pro (3k × $2.99 = $8,970/mo) + 50k clicks × 2% × $5 = $5,000/mo + ads $3k-$5k → ~$17k-$19k/mo
- **1M users:** B2B data deals + ads dominate. 6-figure potential.

**Verdict:** Not $373/day in Week 1. Realistic $1k-$15k/mo in Year 1 if content is consistent. This is a 12-month asset, not a 5-day challenge product. For fast cash, sell a Whop pack. For long-term asset, build this.

## 8. Content & Growth — App Lives or Dies Here

- **Reels / TikTok / Shorts:** 6-sec Higgsfield-style teasers: "3 shows that will ruin your sleep" → App Store link
- **SEO:** Blog posts: "10 Dark Manga Like Berserk", "Where to Watch Mirzapur in US"
- **No ads for mature content on Meta/TikTok:** Use organic + creators. Do not run paid ads with explicit imagery.
- **Weekly drops:** "This Week in After Dark" — 4 picks (1 per tab)

## 9. Legal / App Store Compliance Checklist

- [ ] Age rating 17+ / 18+ in App Store + Play Store
- [ ] No explicit porn imagery in app, screenshots, or ads
- [ ] No porn keywords in title/description (use "Mature", "18+", "Dark", "Bold")
- [ ] No hosting of video/chapters (link out only)
- [ ] Only link to legal sources (VIZ, MANGA Plus, Lezhin, BookWalker, Netflix, Prime, Steam)
- [ ] DMCA policy + takedown email
- [ ] Privacy: No bank access, no email reading. On-device prefs + Supabase only.
- [ ] GDPR (EU), IT Rules (India), Geo-filter for UAE / strict countries
- [ ] Terms + Privacy Policy in app
- [ ] Age verification + PIN lock implemented

## 10. Roadmap

### Phase 1 — TV Only (Weeks 1-6) — LAUNCH
- [ ] Curate 500 TV/movies with mood + maturity
- [ ] TMDB integration + Streaming Availability (V1: TMDB watch providers)
- [ ] App-only build (Flutter / React Native)
- [ ] App Store + Play Store submission (18+)
- [ ] 15 launch Reels

### Phase 2 — Manga Tab (Month 2)
- [ ] Curate 200 manga/manhwa
- [ ] MangaDex + AniList integration
- [ ] Supabase backend + API key protection + caching
- [ ] Cross-recommendation: TV ↔ Manga

### Phase 3 — Books Tab (Month 3-4)
- [ ] Curate 200 books
- [ ] Open Library + Google Books integration
- [ ] Audible / Kindle affiliate

### Phase 4 — Games Tab (Month 5-6)
- [ ] Curate 200 games
- [ ] Steam API integration
- [ ] Full cross-media engine: TV ↔ Manga ↔ Books ↔ Games

### Phase 5 — Scale (Month 6-12)
- [ ] Pro subscription launch
- [ ] Sponsored placements
- [ ] B2B data reports
- [ ] Local language: Hindi, Spanish, Portuguese

## 11. First 50 Titles To Curate (Seed List)

**TV (15):** Breaking Bad, Dark, Mirzapur, Money Heist, True Detective S1, Peaky Blinders, Succession, Ozark, Narcos, Squid Game, The Boys, Game of Thrones, Sacred Games, The Last of Us (TV), Chernobyl
**Manga (12):** Berserk, Vagabond, Vinland Saga, Attack on Titan, Solo Leveling, Tower of God, Kingdom, Monster, 20th Century Boys, Blade of the Immortal, Goodnight Punpun, Omniscient Reader
**Books (12):** Gone Girl, The Silent Patient, The Girl with the Dragon Tattoo, Sharp Objects, Behind Her Eyes, The Housemaid, Verity, The Push, A Court of Thorns and Roses, Fourth Wing, Haunting Adeline, The Last House on Needless Street
**Games (11):** The Last of Us Part I, Red Dead Redemption 2, The Witcher 3, Baldur's Gate 3, Elden Ring, God of War, Disco Elysium, Cyberpunk 2077, Alan Wake 2, Hades II, Silent Hill 2 Remake

## 12. What To Do Next (This Week)

1. Pick name + domain: After Dark Universe (check App Store + Play Store + domain)
2. Pick stack: Flutter + Supabase (recommended for Android + iOS in one codebase)
3. Get API keys: TMDB (free), OMDb (free), MangaDex (free), Open Library (free), Steam (free)
4. Curate 50 titles in a Google Sheet using schema in Section 6
5. Build onboarding + Home + Detail screens from walkthrough
6. Submit TestFlight / Internal Testing

---

**One-line summary:** After Dark Universe is not a better JustWatch. It is the only 18+ cross-media guide — TV + Manga + Books + Games, by mood, by maturity, by country.

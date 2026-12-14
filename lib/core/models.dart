import 'package:material_ui/material_ui.dart';

/// What a title is. Games were dropped in v2; the data stays unpublished.
enum World {
  tv('tv', 'TV & Movies', 'Watch', Icons.live_tv_rounded, Color(0xFFD4424F)),
  manga(
    'manga',
    'Manga',
    'Read',
    Icons.auto_stories_rounded,
    Color(0xFFF4A259),
  ),
  book('book', 'Books', 'Read', Icons.menu_book_rounded, Color(0xFFA77BF3));

  const World(this.id, this.label, this.verb, this.icon, this.color);
  final String id;
  final String label;
  final String verb;
  final IconData icon;
  final Color color;

  Realm get realm => this == World.tv ? Realm.screen : Realm.read;

  static World? tryId(String id) {
    for (final w in World.values) {
      if (w.id == id) return w;
    }
    return null;
  }
}

/// The two places in the app: something to watch, something to read.
enum Realm {
  screen(
    'Screen',
    'Watch',
    'TV & Movies',
    Icons.live_tv_rounded,
    Color(0xFFD4424F),
  ),
  read(
    'Read',
    'Read',
    'Books & Manga',
    Icons.menu_book_rounded,
    Color(0xFFA77BF3),
  );

  const Realm(this.label, this.verb, this.subtitle, this.icon, this.color);
  final String label;
  final String verb;
  final String subtitle;
  final IconData icon;
  final Color color;

  List<World> get worlds =>
      this == Realm.screen ? const [World.tv] : const [World.book, World.manga];
}

enum Mood {
  darkAddictive('dark_addictive', 'Dark & Addictive', '🖤'),
  mindBending('mind_bending', 'Mind-Bending', '🌀'),
  slowCrime('slow_crime', 'Slow-Burn Crime', '🚬'),
  horror('horror', 'Horror & Gore', '🔪'),
  darkRomance('dark_romance', 'Dark Romance', '🥀'),
  darkFantasy('dark_fantasy', 'Dark Fantasy', '🗡️'),
  wickedComedy('wicked_comedy', 'Wicked Comedy', '😈'),
  raunchyComedy('raunchy_comedy', 'Raunchy Comedy', '🍑', extra: true),
  nonsenseComedy('nonsense_comedy', 'Nonsense Comedy', '🤪', extra: true),
  raunchyAnimation('raunchy_animation', 'Raunchy Animation', '🍸', extra: true),
  darkThriller('dark_thriller', 'Dark Thriller', '🔦', extra: true),
  darkestTwist('darkest_twist', 'Darkest Twist', '🩸', extra: true);

  const Mood(this.id, this.label, this.emoji, {this.extra = false});
  final String id;
  final String label;
  final String emoji;

  /// A finer-grained mood, mostly worked out by `ruleMoods`. Shown only once
  /// the catalogue has enough titles for it (see `Catalog.activeMoods`).
  final bool extra;

  /// v1 moods, folded into the v2 seven. 'bold' became an intensity limit.
  static const _legacy = {
    'twists': 'mind_bending',
    'psych': 'mind_bending',
    'gore': 'horror',
    'dark_comedy': 'wicked_comedy',
    'raunchy': 'wicked_comedy',
  };

  static Mood? tryId(String id) {
    final v2 = _legacy[id] ?? id;
    for (final m in Mood.values) {
      if (m.id == v2) return m;
    }
    return null;
  }
}

enum Country {
  us('US', 'United States', '🇺🇸', 'amazon.com', false),
  india('IN', 'India', '🇮🇳', 'amazon.in', false),
  uk('UK', 'United Kingdom', '🇬🇧', 'amazon.co.uk', false),
  canada('CA', 'Canada', '🇨🇦', 'amazon.ca', false),
  brazil('BR', 'Brazil', '🇧🇷', 'amazon.com.br', false),
  uae('AE', 'UAE', '🇦🇪', 'amazon.ae', true);

  const Country(
    this.code,
    this.label,
    this.flag,
    this.amazonDomain,
    this.strict,
  );
  final String code;
  final String label;
  final String flag;
  final String amazonDomain;

  /// Strict regions default to hiding mature content.
  final bool strict;

  static Country fromCode(String code) => Country.values.firstWhere(
    (c) => c.code == code,
    orElse: () => Country.us,
  );
}

/// LeDark's three content bars, each 1-10. Editorial estimates, not official ratings.
enum Bar {
  violence('v', 'Violence'),
  sex('s', 'Sex'),
  gore('g', 'Gore');

  const Bar(this.key, this.label);
  final String key;
  final String label;
}

enum Access {
  sub('sub', 'Subscription'),
  buy('buy', 'Buy / rent'),
  free('free', 'Free');

  const Access(this.id, this.label);
  final String id;
  final String label;

  static Access fromId(String id) =>
      Access.values.firstWhere((a) => a.id == id, orElse: () => Access.buy);
}

class Offer {
  const Offer(this.provider, this.access, {this.url, this.price});
  final String provider;
  final Access access;

  /// Direct link from the data source, when it has one.
  final String? url;

  /// Local price, e.g. "₹ 3,599" (games on Steam).
  final String? price;
}

/// Rich details synced from the source API (TMDB, AniList, Open Library, RAWG).
class WorkDetails {
  const WorkDetails({
    required this.source,
    this.overview,
    this.poster,
    this.backdrop,
    this.trailer,
    this.genres = const [],
    this.people = const [],
    this.score,
    this.scoreCount,
    this.status,
    this.extra = const {},
  });

  final String source;

  /// Official synopsis. Unlike our vibe line, this may contain spoilers.
  final String? overview;
  final String? poster;
  final String? backdrop;
  final String? trailer;
  final List<String> genres;
  final List<String> people;

  /// Source score on a 0-10 scale.
  final double? score;
  final int? scoreCount;
  final String? status;
  final Map<String, dynamic> extra;

  String get sourceLabel => switch (source) {
    'tmdb' => 'TMDB',
    'anilist' => 'AniList',
    'openlibrary' => 'Open Library',
    'rawg' => 'RAWG',
    _ => source,
  };

  factory WorkDetails.fromJson(Map<String, dynamic> j) => WorkDetails(
    source: j['source'] as String? ?? '',
    overview: j['overview'] as String?,
    poster: j['poster'] as String?,
    backdrop: j['backdrop'] as String?,
    trailer: j['trailer'] as String?,
    genres: [for (final g in j['genres'] as List? ?? const []) g as String],
    people: [for (final g in j['people'] as List? ?? const []) g as String],
    score: (j['score'] as num?)?.toDouble(),
    scoreCount: (j['scoreCount'] as num?)?.toInt(),
    status: (j['status'] as String?)?.isEmpty ?? true
        ? null
        : j['status'] as String,
    extra: (j['extra'] as Map?)?.cast<String, dynamic>() ?? const {},
  );
}

/// How well known a title is. Gems are little known but highly rated.
enum Fame {
  famous,
  known,
  gem,
  obscure,
  unknown;

  static Fame from(Object? v) => switch (v) {
    'famous' => Fame.famous,
    'known' => Fame.known,
    'gem' => Fame.gem,
    'obscure' => Fame.obscure,
    _ => Fame.unknown,
  };
}

class Work {
  Work({
    required this.id,
    required this.world,
    required this.title,
    required this.year,
    required this.by,
    required this.format,
    required this.rating,
    required this.vibe,
    required this.moods,
    required this.maturity,
    required this.triggers,
    required this.related,
    this.curatedTags = const [],
    required this.where,
    this.details,
    this.curatedFame = Fame.unknown,
    this.facts = const {},
  });

  final String id;
  final World world;
  final String title;
  final int year;
  final String by;
  final String format;
  final double rating;
  final String vibe;
  final List<Mood> moods;
  final Map<Bar, int> maturity;
  final List<String> triggers;
  final List<String> related;

  /// Subgenre tags we set by hand (e.g. slasher, heist, revenge).
  final List<String> curatedTags;

  /// Country code -> offers; '*' is the default for any country not listed.
  final Map<String, List<Offer>> where;

  /// Synced from the source API; null until the backend has fetched it.
  final WorkDetails? details;

  /// Hand-set label from the catalogue, used until the backend sends its own.
  final Fame curatedFame;

  /// Curated, sourced facts: `bridge` (screen <-> page links) and `bans`
  /// (censorship history), and `origin` (a book's country). Each entry names
  /// its source.
  final Map<String, dynamic> facts;

  List<Map<String, dynamic>> factList(String key) => [
    for (final x in facts[key] as List? ?? const [])
      if (x is Map) x.cast<String, dynamic>(),
  ];

  /// Country codes of origin (e.g. KR, JP), without the language codes.
  Set<String> get originCountries => {
    for (final o in origin)
      if (o.length == 2 && o == o.toUpperCase()) o,
  };

  Fame get fame {
    final synced = Fame.from(details?.extra['fame']);
    return synced == Fame.unknown ? curatedFame : synced;
  }

  bool get isGem => fame == Fame.gem;
  bool get isMovie => format == 'Movie';

  /// Official age ratings for TV & movies (e.g. US: TV-MA, UK: 18), as TMDB
  /// reports them. Empty for other worlds and for unrated titles.
  Map<String, String> get officialRatings {
    if (world != World.tv) return const {};
    final certs = details?.extra['certifications'];
    if (certs is! Map) return const {};
    return {
      for (final e in certs.entries)
        if (e.value is String &&
            (e.value as String).isNotEmpty &&
            e.value != 'NR')
          e.key as String: e.value as String,
    };
  }

  /// The official rating in [c], or the US rating when [c] has none.
  ({String label, String country})? officialRating(Country c) {
    final r = officialRatings;
    if (r[c.code] case final v?) return (label: v, country: c.code);
    if (r['US'] case final v?) return (label: v, country: 'US');
    return null;
  }

  /// Subgenre tags: ours plus those the backend derives from TMDB keywords,
  /// AniList tags, RAWG tags and Open Library subjects.
  Set<String> get tags => {
    ...curatedTags,
    for (final t in details?.extra['tags'] as List? ?? const []) t as String,
  };

  /// Country codes and languages of origin, e.g. {KR, ko}, from the backend.
  /// Open Library has none, so books carry theirs as a sourced fact.
  Set<String> get origin => {
    for (final o in details?.extra['origin'] as List? ?? const []) o as String,
    for (final o in factList('origin'))
      if (o['c'] case final String c) c,
  };

  int level(Bar b) => maturity[b] ?? 1;
  int get peak => maturity.values.fold(0, (a, b) => a > b ? a : b);

  List<Offer> offersIn(Country c) => where[c.code] ?? where['*'] ?? const [];

  /// Rating on a common 10-point scale, for ranking across worlds.
  double get score10 => world == World.book ? rating * 2 : rating;

  /// Rating out of 10 for screen, or out of 5 for books (Goodreads style).
  String get ratingLabel => world == World.book
      ? '${rating.toStringAsFixed(1)} / 5'
      : rating.toStringAsFixed(1);
}

enum ListStatus {
  want('want', 'Want'),
  active('active', 'In progress'),
  done('done', 'Done');

  const ListStatus(this.id, this.label);
  final String id;
  final String label;

  String activeLabel(World w) => switch (this) {
    ListStatus.want => 'Want to ${w.verb.toLowerCase()}',
    ListStatus.active => switch (w) {
      World.tv => 'Watching',
      _ => 'Reading',
    },
    ListStatus.done => 'Done',
  };

  static ListStatus fromId(String id) => ListStatus.values.firstWhere(
    (s) => s.id == id,
    orElse: () => ListStatus.want,
  );
}

const allServices = <String>[
  'Netflix',
  'Prime Video',
  'HBO Max',
  'Hulu',
  'Disney+',
  'JioHotstar',
  'Crave',
  'NOW',
  'OSN+',
  'VIZ Manga',
  'K MANGA',
  'WEBTOON',
  'Tapas',
  'Kindle',
  'Audible',
  'Steam',
  'PlayStation Store',
  'Xbox',
];

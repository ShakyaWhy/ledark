import 'package:material_ui/material_ui.dart';

/// The four worlds LeDark covers.
enum World {
  tv('tv', 'TV & Movies', 'Watch', Icons.live_tv_rounded, Color(0xFFE5383B)),
  manga('manga', 'Manga', 'Read', Icons.auto_stories_rounded, Color(0xFFF4A259)),
  book('book', 'Books', 'Read', Icons.menu_book_rounded, Color(0xFFA77BF3)),
  game('game', 'Games', 'Play', Icons.sports_esports_rounded, Color(0xFF2EC4B6));

  const World(this.id, this.label, this.verb, this.icon, this.color);
  final String id;
  final String label;
  final String verb;
  final IconData icon;
  final Color color;

  static World fromId(String id) => World.values.firstWhere((w) => w.id == id);
}

enum Mood {
  darkAddictive('dark_addictive', 'Dark & Addictive', '🖤'),
  bold('bold', 'Bold & Uncensored', '🔥'),
  twists('twists', 'Mind-Bending Twists', '🌀'),
  slowCrime('slow_crime', 'Slow Burn Crime', '🚬'),
  psych('psych', 'Psychological', '🧠'),
  gore('gore', 'Gore', '🩸'),
  darkRomance('dark_romance', 'Dark Romance', '🥀'),
  darkFantasy('dark_fantasy', 'Dark Fantasy', '🗡️');

  const Mood(this.id, this.label, this.emoji);
  final String id;
  final String label;
  final String emoji;

  static Mood? tryId(String id) {
    for (final m in Mood.values) {
      if (m.id == id) return m;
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

  const Country(this.code, this.label, this.flag, this.amazonDomain, this.strict);
  final String code;
  final String label;
  final String flag;
  final String amazonDomain;

  /// Strict regions default to hiding mature content.
  final bool strict;

  static Country fromCode(String code) =>
      Country.values.firstWhere((c) => c.code == code, orElse: () => Country.us);
}

/// The five maturity bars, each scored 1-10 by LeDark's own curation.
enum Bar {
  violence('v', 'Violence'),
  language('l', 'Language'),
  bold('b', 'Bold Scenes'),
  gore('g', 'Gore'),
  spice('s', 'Spice');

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
  const Offer(this.provider, this.access);
  final String provider;
  final Access access;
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
    required this.where,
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

  /// Country code -> offers; '*' is the default for any country not listed.
  final Map<String, List<Offer>> where;

  int level(Bar b) => maturity[b] ?? 1;
  int get peak => maturity.values.fold(0, (a, b) => a > b ? a : b);

  List<Offer> offersIn(Country c) => where[c.code] ?? where['*'] ?? const [];

  /// Rating on a common 10-point scale, for ranking across worlds.
  double get score10 => world == World.book ? rating * 2 : rating;

  /// Rating out of 10 for screen, or out of 5 for books (Goodreads style).
  String get ratingLabel =>
      world == World.book ? '${rating.toStringAsFixed(1)} / 5' : rating.toStringAsFixed(1);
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
            World.game => 'Playing',
            _ => 'Reading',
          },
        ListStatus.done => 'Done',
      };

  static ListStatus fromId(String id) =>
      ListStatus.values.firstWhere((s) => s.id == id, orElse: () => ListStatus.want);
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

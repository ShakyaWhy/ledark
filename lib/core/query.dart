import 'models.dart';

/// Understands free-text searches like "raunchy and dark comedies",
/// "dark horror slasher", "korean revenge movies" or "hidden gem manga".
///
/// Phrases map to concepts (a mood or subgenre tag, each with a weight) and
/// to filters (world, series/movie, country, gems only). Words it does not
/// know are matched against titles, creators, genres and tags.
class Query {
  Query._(this.text, this.concepts, this.filters, this.words);

  final String text;
  final List<Concept> concepts;
  final QueryFilters filters;
  final List<String> words;

  bool get isEmpty => concepts.isEmpty && filters.isEmpty && words.isEmpty;

  /// What the app understood, for the chips under the search box.
  List<String> get understood => [
    for (final c in concepts) c.label,
    ...filters.labels,
  ];

  static const _stop = {
    'a',
    'an',
    'and',
    'or',
    'the',
    'with',
    'some',
    'i',
    'im',
    'want',
    'wanna',
    'to',
    'see',
    'show',
    'me',
    'like',
    'that',
    'are',
    'is',
    'in',
    'of',
    'for',
    'something',
    'anything',
    'get',
    'give',
    'find',
    'any',
    'stuff',
    'tonight',
    'good',
    'best',
    'really',
    'very',
    'please',
    'from',
    'about',
  };

  factory Query.parse(String input) {
    var s =
        ' ${input.toLowerCase().replaceAll(RegExp(r"[^a-z0-9\s'-]"), ' ').replaceAll("'", '')} ';
    s = s.replaceAll(RegExp(r'\s+'), ' ');
    final concepts = <Concept>[];
    final f = QueryFilters();

    // Longest phrases first, so "dark comedy" wins over "dark".
    for (final p in _phrases) {
      final re = RegExp(' (${p.pattern}) ');
      if (!re.hasMatch(s)) continue;
      s = s.replaceAll(re, ' ');
      if (p.concept case final c?) {
        if (!concepts.any((x) => x.label == c.label)) concepts.add(c);
      }
      p.apply?.call(f);
    }
    final words = [
      for (final w in s.trim().split(' '))
        if (w.length > 1 && !_stop.contains(w)) w,
    ];
    return Query._(input, concepts, f, words);
  }

  /// Ranked matches. Filters are hard; concepts and words add to the score.
  List<Work> run(Iterable<Work> works, {bool gemsFirst = true}) {
    final strong = [
      for (final c in concepts)
        if (c.weight >= 2) c,
    ];
    final scored = <(Work, double)>[];
    for (final w in works) {
      if (!filters.accepts(w)) continue;
      var score = 0.0;
      var hits = 0;
      for (final c in concepts) {
        final s = c.score(w);
        if (s > 0) hits++;
        score += s;
      }
      for (final word in words) {
        final s = _wordScore(w, word);
        if (s > 0) hits++;
        score += s;
      }
      // Something to match on, and nothing matched: skip it.
      if ((concepts.isNotEmpty || words.isNotEmpty) && hits == 0) continue;
      // With a specific ask ("slasher", "horror"), a title that only matches a
      // vague word like "dark" is noise, not a result.
      if (strong.isNotEmpty &&
          words.every((x) => _wordScore(w, x) == 0) &&
          strong.every((c) => c.score(w) == 0)) {
        continue;
      }
      // All concepts matched: a strong bonus, so "raunchy + dark comedy" titles lead.
      if (concepts.length > 1 && concepts.every((c) => c.score(w) > 0)) {
        score += 2;
      }
      scored.add((w, score));
    }
    scored.sort((a, b) {
      final byScore = b.$2.compareTo(a.$2);
      if (byScore != 0) return byScore;
      if (gemsFirst && a.$1.isGem != b.$1.isGem) return a.$1.isGem ? -1 : 1;
      return (b.$1.details?.score ?? b.$1.score10).compareTo(
        a.$1.details?.score ?? a.$1.score10,
      );
    });
    return [for (final (w, _) in scored) w];
  }

  static double _wordScore(Work w, String word) {
    bool has(String s) => s.toLowerCase().contains(word);
    if (has(w.title)) return 5;
    if (has(w.by)) return 3;
    if (w.tags.any(has) || (w.details?.genres ?? const []).any(has)) return 1.5;
    if (has(w.vibe) || w.moods.any((m) => has(m.label))) return 1;
    return 0;
  }
}

/// A mood or subgenre the user asked for. Hand-set moods count most,
/// hand-set tags next, tags derived from the source APIs least.
class Concept {
  const Concept(
    this.label, {
    this.moods = const {},
    this.tags = const {},
    this.weight = 2,
  });

  final String label;
  final Set<Mood> moods;
  final Set<String> tags;
  final double weight;

  double score(Work w) {
    if (w.moods.any(moods.contains)) return weight * 1.5;
    if (w.curatedTags.any(tags.contains)) return weight * 1.4;
    if (w.tags.any(tags.contains)) return weight;
    return 0;
  }
}

class QueryFilters {
  Set<World> worlds = {};
  String? format; // 'Movie' or 'Series'
  bool gemsOnly = false;
  Set<String> origin = {};

  bool get isEmpty =>
      worlds.isEmpty && format == null && !gemsOnly && origin.isEmpty;

  List<String> get labels => [
    if (format == 'Movie')
      'Movies'
    else if (format == 'Series')
      'Series'
    else
      ...worlds.map((w) => w.label),
    if (gemsOnly) 'Hidden gems',
    if (origin.isNotEmpty) _originLabel(origin),
  ];

  bool accepts(Work w) {
    if (worlds.isNotEmpty && !worlds.contains(w.world)) return false;
    if (format == 'Movie' && !w.isMovie) return false;
    if (format == 'Series' && (w.isMovie || w.world != World.tv)) return false;
    if (gemsOnly && !w.isGem) return false;
    if (origin.isNotEmpty && !w.origin.any(origin.contains)) return false;
    return true;
  }

  static String _originLabel(Set<String> o) => switch (o.first) {
    'IN' || 'hi' => 'From India',
    'KR' || 'ko' => 'From Korea',
    'JP' || 'ja' => 'From Japan',
    'ES' || 'es' => 'Spanish-language',
    'FR' || 'fr' => 'French',
    'US' || 'GB' || 'en' => 'English-language',
    'CN' || 'zh' || 'HK' || 'cn' => 'Chinese-language',
    'BR' || 'pt' => 'Portuguese-language',
    _ => 'Foreign',
  };
}

class _Phrase {
  const _Phrase(this.pattern, {this.concept, this.apply});
  final String pattern;
  final Concept? concept;
  final void Function(QueryFilters)? apply;
}

Concept _mood(String label, Mood m, Set<String> tags, {double weight = 2}) =>
    Concept(label, moods: {m}, tags: tags, weight: weight);

// v2: raunchy and dark comedy share the Wicked Comedy mood, gore lives in
// Horror & Gore, twists and psychological in Mind-Bending. The old
// distinctions survive as tags, so searches stay precise.
final _darkComedy = Concept('Dark comedy', tags: {'dark-comedy', 'satire'});
final _raunchy = Concept('Raunchy', tags: {'raunchy'});
final _horror = _mood('Horror', Mood.horror, {'horror'});
final _comedy = Concept(
  'Comedy',
  moods: {Mood.wickedComedy},
  tags: {'comedy', 'dark-comedy', 'raunchy', 'satire'},
);
Concept _tag(String label, String tag, {double weight = 2.5}) =>
    Concept(label, tags: {tag}, weight: weight);

// Order matters: longer, more specific phrases first.
final _phrases = <_Phrase>[
  // filters: what kind of thing
  _Phrase(
    r'hidden gems?|underrated|lesser[- ]known|under the radar|obscure|not (so )?(well[- ])?known|cult classics?',
    apply: (f) => f.gemsOnly = true,
  ),
  // Not bare 'show': "show me horror" is not a request for series.
  _Phrase(
    r'tv shows?|tv series|web series|shows|series|k-?dramas?',
    apply: (f) {
      f.worlds.add(World.tv);
      f.format = 'Series';
    },
  ),
  _Phrase(
    r'movies?|films?|cinema',
    apply: (f) {
      f.worlds.add(World.tv);
      f.format = 'Movie';
    },
  ),
  _Phrase(
    r'manga|manhwa|manhua|webtoons?|comics?|graphic novels?',
    apply: (f) => f.worlds.add(World.manga),
  ),
  _Phrase(
    r'something to read|to read|reads?|reading',
    apply: (f) => f.worlds.addAll({World.book, World.manga}),
  ),
  _Phrase(
    r'books?|novels?|audiobooks?',
    apply: (f) => f.worlds.add(World.book),
  ),
  // filters: where from
  _Phrase(
    r'indian|bollywood|hindi|tamil|telugu|desi',
    apply: (f) => f.origin.addAll({'IN', 'hi', 'ta', 'te'}),
  ),
  _Phrase(
    r'korean|k-?drama|south korean',
    apply: (f) => f.origin.addAll({'KR', 'ko'}),
  ),
  _Phrase(r'japanese|j-?horror', apply: (f) => f.origin.addAll({'JP', 'ja'})),
  _Phrase(
    r'spanish|mexican|argentin(e|ian)|latin american|latino',
    apply: (f) => f.origin.addAll({'ES', 'MX', 'AR', 'es'}),
  ),
  _Phrase(r'french', apply: (f) => f.origin.addAll({'FR', 'fr'})),
  _Phrase(r'brazilian|portuguese', apply: (f) => f.origin.addAll({'BR', 'pt'})),
  _Phrase(
    r'chinese|hong kong|cantonese|mandarin',
    apply: (f) => f.origin.addAll({'CN', 'HK', 'zh', 'cn'}),
  ),
  _Phrase(r'british|uk|english', apply: (f) => f.origin.addAll({'GB'})),

  // the newer moods: before the single words they are made of
  _Phrase(
    r'(raunchy |adult |dirty |crude )?(animat\w*|cartoons?)',
    concept: _mood('Raunchy animation', Mood.raunchyAnimation, {}, weight: 3),
  ),
  _Phrase(
    r'(non[- ]?sens\w*|absurd\w*|idiotic|stupid)( (dark )?(comed\w*|humou?r))?|mockumentar\w*',
    concept: _mood('Nonsense comedy', Mood.nonsenseComedy, {}, weight: 3),
  ),
  _Phrase(
    r'(dark|psychological|twisted) thrillers?',
    concept: _mood('Dark thriller', Mood.darkThriller, {}, weight: 3),
  ),
  _Phrase(
    r'(dark|darkest|sick|twisted) (twists?|endings?)',
    concept: _mood('Darkest twist', Mood.darkestTwist, {}, weight: 3),
  ),

  // comedy
  _Phrase(
    r'dark (comed\w*|humou?r)|black (comed\w*|humou?r)|darkly funny|twisted humou?r|morbid humou?r',
    concept: _darkComedy,
  ),
  _Phrase(
    r'raunch\w*|sex comed\w*|dirty|crude|filthy|vulgar|naughty|nsfw|sexy|adult comed\w*|smutty|lewd',
    concept: _raunchy,
  ),
  _Phrase(r'satire|satirical|parody', concept: _tag('Satire', 'satire')),
  _Phrase(r'comed\w*|funny|hilarious|laugh|humou?r|comic', concept: _comedy),

  // horror and its subgenres
  _Phrase(
    r'slash\w*|masked killers?|final girl|stalk and slash',
    concept: _tag('Slasher', 'slasher', weight: 3),
  ),
  _Phrase(
    r'zomb\w*|undead|infected',
    concept: _tag('Zombies', 'zombie', weight: 3),
  ),
  _Phrase(
    r'ghosts?|haunted|hauntings?|possession|exorcisms?|demons?|paranormal|supernatural',
    concept: _tag('Supernatural', 'supernatural', weight: 3),
  ),
  _Phrase(
    r'body horror|mutations?|grotesque',
    concept: _tag('Body horror', 'body-horror', weight: 3),
  ),
  _Phrase(
    r'folk horror|cults?|rituals?|pagan',
    concept: _tag('Cults & folk horror', 'folk-horror', weight: 3),
  ),
  _Phrase(
    r'lovecraft(ian)?|cosmic horror|eldritch',
    concept: _tag('Cosmic horror', 'cosmic', weight: 3),
  ),
  _Phrase(r'vampires?', concept: _tag('Vampires', 'vampire', weight: 3)),
  _Phrase(r'monsters?|creatures?|kaiju', concept: _tag('Monsters', 'creature')),
  _Phrase(
    r'cannibal(s|ism)?',
    concept: _tag('Cannibals', 'cannibalism', weight: 3),
  ),
  _Phrase(
    r'horr\w*|scary|terrifying|creepy|spooky|frightening|nightmares?|chilling',
    concept: _horror,
  ),

  // crime and the rest
  _Phrase(
    r'serial killers?|psychopaths?|murderers?',
    concept: _tag('Serial killers', 'serial-killer', weight: 3),
  ),
  _Phrase(
    r'heists?|con (men|man|artists?)|scams?|swindl\w*|robbery',
    concept: _tag('Heists & cons', 'heist', weight: 3),
  ),
  _Phrase(
    r'revenge|vengeance|payback',
    concept: _tag('Revenge', 'revenge', weight: 3),
  ),
  _Phrase(
    r'gangsters?|mafia|mob|cartels?|yakuza|triads?|underworld',
    concept: _tag('Gangsters', 'gangster', weight: 3),
  ),
  _Phrase(r'prisons?|jail', concept: _tag('Prison', 'prison')),
  _Phrase(r'war|soldiers?|military', concept: _tag('War', 'war')),
  _Phrase(r'survival|stranded|survive', concept: _tag('Survival', 'survival')),
  _Phrase(
    r'dystopi(a|an)|post-?apocalyptic|apocalypse|end of the world',
    concept: _tag('Dystopia', 'dystopia'),
  ),
  _Phrase(
    r'true (story|crime)|based on (a )?true|real (events|case)',
    concept: _tag('True story', 'true-story'),
  ),
  _Phrase(
    r'time (travel|loops?)',
    concept: _tag('Time travel', 'time-travel', weight: 3),
  ),
  _Phrase(
    r'cops?|police|detectives?|investigation',
    concept: _tag('Police', 'police'),
  ),

  // moods
  _Phrase(
    r'mind[- ]?bending|twists?|twisty|mind ?f\w*|puzzle|mystery|mysteries|whodunn?it',
    concept: Concept(
      'Mind-bending',
      moods: {Mood.mindBending},
      tags: {'twists', 'time-travel'},
    ),
  ),
  _Phrase(
    r'slow[- ]?burn|crime|noir|thrillers?',
    concept: _mood('Crime', Mood.slowCrime, {'police', 'gangster', 'heist'}),
  ),
  _Phrase(
    r'psychological|psycho|disturbing|unsettling|mind games',
    concept: Concept('Psychological', tags: {'psychological'}),
  ),
  _Phrase(
    r'gore|gory|bloody|brutal|splatter|violent|extreme',
    concept: Concept('Gore', tags: {'gore'}, weight: 2.5),
  ),
  _Phrase(
    r'dark romance|romance|romantic|love stor(y|ies)|spicy|steamy|smut|enemies to lovers',
    concept: _mood('Dark romance', Mood.darkRomance, {'romance'}),
  ),
  _Phrase(
    r'dark fantasy|fantasy|swords?|magic|mytholog(y|ical)|myths?',
    concept: _mood('Dark fantasy', Mood.darkFantasy, {}),
  ),
  _Phrase(
    r'bold|uncensored|explicit|edgy|unfiltered',
    concept: Concept('Bold & uncensored', tags: {'bold'}),
  ),
  _Phrase(
    r'binge(able|worthy)?|addictive|gritty|intense|dark',
    concept: _mood('Dark', Mood.darkAddictive, {}, weight: 1),
  ),
];

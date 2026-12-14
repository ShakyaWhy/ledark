import 'models.dart';
import 'taste.dart';
import 'warnings.dart';

/// How someone reacts to one kind of title (a mood, a country, a decade...),
/// with the titles behind it, so every claim can be opened and checked.
class Leaning<K> {
  Leaning(this.key, this.label);

  final K key;
  final String label;
  final List<Work> loved = [];
  final List<Work> skipped = [];
  final List<Work> seen = [];

  /// Love rate against this person's own average, pulled towards zero when
  /// there are few reactions. Above 0: more than usual. Set by the analysis.
  double lift = 0;

  /// Seen-only titles are neutral and never move a rate.
  int get judged => loved.length + skipped.length;
  double get rate => judged == 0 ? 0 : loved.length / judged;

  bool get isLike => loved.length >= 2 && lift > 0.04;
  bool get isDislike => skipped.length >= 2 && lift < -0.04;
}

/// One plain-language observation and the numbers it rests on.
class Finding {
  const Finding(
    this.emoji,
    this.title,
    this.evidence, {
    this.meters = const [],
    this.note,
  });
  final String emoji;
  final String title;

  /// The whole reason in words. Read aloud, and shown when there are no
  /// [meters] to show it instead.
  final String evidence;

  /// The same numbers, ready to draw.
  final List<FindingMeter> meters;

  /// What the meters can't say: where a number comes from, or what to do.
  final String? note;
}

/// One measured value out of its maximum. [passed] marks numbers about titles
/// someone passed on, which are drawn in their own colour.
class FindingMeter {
  const FindingMeter(
    this.label,
    this.value,
    this.max,
    this.shown, {
    this.passed = false,
  });

  FindingMeter.loved(this.label, Leaning<Object?> l)
    : value = l.loved.length.toDouble(),
      max = l.judged.toDouble(),
      shown = 'loved ${l.loved.length} of ${l.judged}',
      passed = false;

  final String label;
  final double value;
  final double max;
  final String shown;
  final bool passed;

  double get share => max == 0 ? 0 : (value / max).clamp(0, 1);
}

/// Average of a content bar over loved and over skipped titles.
typedef BarSplit = ({Bar bar, double? loved, double? skipped});

/// A detailed reading of someone's Loved / Not for me reactions.
///
/// Everything is counted from those reactions and the catalogue, on the phone.
/// Patterns need a minimum number of titles before they are mentioned.
class TasteInsights {
  TasteInsights._(this._byId, this._moodsChosen, this._visible);

  final Work? Function(String) _byId;
  final Set<Mood> _moodsChosen;
  final List<Work> _visible;

  /// Reacted titles in the order people reacted, oldest first.
  final List<(Work, Reaction)> history = [];

  late final int lovedCount;
  late final int skippedCount;
  late final int seenCount;
  late final List<Leaning<Mood>> moods;
  late final List<Leaning<String>> tags;
  late final List<Leaning<String>> formats;
  late final List<Leaning<String>> countries;
  late final List<Leaning<int>> decades;
  late final List<Leaning<String>> creators;
  late final List<Leaning<Avoid>> warnings;
  late final List<BarSplit> bars;
  late final List<Finding> findings;

  /// Moods with fewer than two reactions, and how many titles wait in each.
  late final List<({Mood mood, int waiting})> unexplored;

  static const minReactions = 3;

  int get judged => lovedCount + skippedCount;
  int get lovePercent => judged == 0 ? 0 : (100 * lovedCount / judged).round();

  /// How far to trust this, by how much there is to go on.
  String get confidence => judged < 10
      ? 'First impressions. Gets sharper from 10 reactions.'
      : judged < 25
      ? 'Taking shape. Solid from 25 reactions.'
      : 'Solid: based on $judged reactions.';

  factory TasteInsights.from({
    required Map<String, Reaction> reactions,
    required Work? Function(String) byId,
    required List<Work> visible,
    Set<Mood> moodsChosen = const {},
    String Function(String code)? countryName,
  }) {
    final out = TasteInsights._(byId, moodsChosen, visible);
    out._analyse(reactions, countryName ?? (c) => c);
    return out;
  }

  void _analyse(
    Map<String, Reaction> reactions,
    String Function(String) countryName,
  ) {
    for (final e in reactions.entries) {
      if (_byId(e.key) case final w?) history.add((w, e.value));
    }
    int count(Reaction r) => history.where((h) => h.$2 == r).length;
    lovedCount = count(Reaction.loved);
    skippedCount = count(Reaction.nope);
    seenCount = count(Reaction.seen);

    moods = _group((w) => w.moods, (m) => m.label);
    tags = _group(
      (w) => w.tags.difference(TasteProfile.ignoredTags),
      (t) => '${t[0].toUpperCase()}${t.substring(1).replaceAll('-', ' ')}',
    );
    formats = _group((w) => [formatOf(w)], (f) => f);
    countries = _group((w) => w.originCountries, countryName);
    decades = _group((w) => [w.year ~/ 10 * 10], (d) => '${d}s')
      ..sort((a, b) => a.key.compareTo(b.key));
    creators = _group(
      (w) => [
        for (final n in w.by.split(','))
          if (n.trim().isNotEmpty) n.trim(),
      ],
      (n) => n,
    );
    warnings = _group(avoidsIn, (a) => a.label);
    bars = [
      if (judged > 0)
        for (final b in Bar.values)
          (
            bar: b,
            loved: _mean(_works(Reaction.loved).map((w) => w.level(b))),
            skipped: _mean(_works(Reaction.nope).map((w) => w.level(b))),
          ),
    ];
    final touched = {for (final l in moods) l.key: l.judged + l.seen.length};
    unexplored = [
      for (final m in Mood.values)
        if ((touched[m] ?? 0) < 2)
          (
            mood: m,
            waiting: _visible
                .where(
                  (w) => w.moods.contains(m) && !reactions.containsKey(w.id),
                )
                .length,
          ),
    ]..removeWhere((u) => u.waiting < 3);
    findings = _findings();
  }

  static String formatOf(Work w) => switch (w.world) {
    World.tv => w.isMovie ? 'Movies' : 'Series',
    World.manga => 'Manga & webtoons',
    World.book => 'Books',
  };

  Iterable<Work> _works(Reaction r) =>
      history.where((h) => h.$2 == r).map((h) => h.$1);

  /// Splits the history by [keys], strongest likes first.
  List<Leaning<K>> _group<K>(
    Iterable<K> Function(Work) keys,
    String Function(K) label,
  ) {
    final m = <K, Leaning<K>>{};
    for (final (w, r) in history) {
      for (final k in keys(w).toSet()) {
        final l = m.putIfAbsent(k, () => Leaning<K>(k, label(k)));
        final bucket = switch (r) {
          Reaction.loved => l.loved,
          Reaction.nope => l.skipped,
          Reaction.seen => l.seen,
        };
        bucket.add(w);
      }
    }
    // Someone's own average, nudged to the middle so that "loved all five"
    // still leaves room for a favourite.
    final base = (lovedCount + 2) / (judged + 4);
    for (final l in m.values) {
      l.lift = (l.loved.length + 2 * base) / (l.judged + 2) - base;
    }
    return m.values.toList()..sort((a, b) {
      final c = b.lift.compareTo(a.lift);
      return c != 0 ? c : b.judged.compareTo(a.judged);
    });
  }

  static double? _mean(Iterable<num> xs) =>
      xs.isEmpty ? null : xs.fold(0.0, (a, b) => a + b) / xs.length;

  // ---- In words -----------------------------------------------------------

  /// The mood someone loves, and the one they pass on, more than usual.
  Leaning<Mood>? get topMood => moods.where((l) => l.isLike).firstOrNull;
  Leaning<Mood>? get offMood =>
      moods.reversed.where((l) => l.isDislike).firstOrNull;

  /// One sentence that sums someone up, from their clearest patterns.
  String get headline {
    final (like, off) = (topMood, offMood);
    if (like == null && off == null) {
      return 'No strong pattern yet: your taste is broad, or just getting started.';
    }
    if (off == null) return 'You fall for ${like!.label}.';
    if (like == null) return 'You tend to pass on ${off.label}.';
    return 'You fall for ${like.label}, and tend to pass on ${off.label}.';
  }

  static String _tally(Leaning<Object?> l) =>
      'loved ${l.loved.length} of ${l.judged}';

  List<Finding> _findings() => [
    ?_sweetSpot(),
    ?_intensityGap(),
    ?_formatGap(),
    ?_gemsOrFamous(),
    ?_crowd(),
    ?_maker(),
    ?_hardSubject(),
    ?_saidAndDone(),
    ?_lately(),
  ];

  /// Two moods together that do better than either does alone.
  Finding? _sweetSpot() {
    double lift(Mood m) => moods.firstWhere((x) => x.key == m).lift;
    final pair =
        _group(
              (w) => [
                for (final a in w.moods)
                  for (final b in w.moods)
                    if (a.index < b.index) (a, b),
              ],
              (p) => '${p.$1.label} + ${p.$2.label}',
            )
            .where(
              (l) =>
                  l.loved.length >= 3 &&
                  l.isLike &&
                  l.lift >= lift(l.key.$1) &&
                  l.lift >= lift(l.key.$2),
            )
            .firstOrNull;
    return pair == null
        ? null
        : Finding(
            '🧬',
            'Your sweet spot: ${pair.label}',
            'You ${_tally(pair)}.',
            meters: [FindingMeter.loved('Together', pair)],
          );
  }

  /// The content bar that best separates loved from passed on.
  Finding? _intensityGap() {
    if (lovedCount < 3 || skippedCount < 3) return null;
    double gap(BarSplit b) => b.loved! - b.skipped!;
    final top = bars.reduce((a, b) => gap(b).abs() > gap(a).abs() ? b : a);
    if (gap(top).abs() < 1.2) return null;
    final more = gap(top) > 0;
    return Finding(
      more ? '🔥' : '🧊',
      '${top.bar.label} ${more ? 'pulls you in' : 'puts you off'}',
      'It averages ${top.loved!.toStringAsFixed(1)} in what you loved and '
          '${top.skipped!.toStringAsFixed(1)} in what you passed on '
          '(our editorial 1–10 guide).',
      meters: _averages(top.loved!, top.skipped!),
      note:
          'Average ${top.bar.label.toLowerCase()} on our editorial 1–10 guide.',
    );
  }

  static List<FindingMeter> _averages(double loved, double passed) => [
    FindingMeter('Loved', loved, 10, loved.toStringAsFixed(1)),
    FindingMeter(
      'Passed on',
      passed,
      10,
      passed.toStringAsFixed(1),
      passed: true,
    ),
  ];

  Finding? _formatGap() {
    final judged = formats.where((l) => l.judged >= 3).toList()
      ..sort((a, b) => b.rate.compareTo(a.rate));
    if (judged.length < 2) return null;
    final (best, worst) = (judged.first, judged.last);
    if (best.rate - worst.rate < 0.25) return null;
    return Finding(
      '🎯',
      '${best.label} land better than ${worst.label.toLowerCase()}',
      'You ${_tally(best)} ${best.label.toLowerCase()}, against '
          '${worst.loved.length} of ${worst.judged} ${worst.label.toLowerCase()}.',
      meters: [
        FindingMeter.loved(best.label, best),
        FindingMeter.loved(worst.label, worst),
      ],
    );
  }

  Finding? _gemsOrFamous() {
    final byFame = _group((w) => [w.fame], (f) => f.name);
    Leaning<Fame>? of(Fame f) =>
        byFame.where((l) => l.key == f && l.judged >= 5).firstOrNull;
    final (gem, famous) = (of(Fame.gem), of(Fame.famous));
    if (gem == null || famous == null) return null;
    if ((gem.rate - famous.rate).abs() < 0.2) return null;
    final deep = gem.rate > famous.rate;
    return Finding(
      deep ? '💎' : '🌟',
      '${deep ? 'Hidden gems' : 'The famous ones'} suit you better',
      'You ${_tally(gem)} hidden gems and ${famous.loved.length} of '
          '${famous.judged} famous titles.',
      meters: [
        FindingMeter.loved('Hidden gems', gem),
        FindingMeter.loved('Famous', famous),
      ],
    );
  }

  /// Does the crowd's score predict yours? One source at a time, so TMDB and
  /// AniList scores are never mixed.
  Finding? _crowd() {
    for (final (source, name) in [('tmdb', 'TMDB'), ('anilist', 'AniList')]) {
      List<double> scores(Reaction r) => [
        for (final w in _works(r))
          if (w.details case final d? when d.source == source)
            if (d.score case final s? when s > 0) s,
      ];
      final (up, down) = (scores(Reaction.loved), scores(Reaction.nope));
      if (up.length < 4 || down.length < 4) continue;
      final (a, b) = (_mean(up)!, _mean(down)!);
      return Finding(
        '📊',
        a - b >= 0.3
            ? 'You mostly agree with $name scores'
            : a - b <= -0.3
            ? 'You go against the crowd on $name'
            : '$name scores don’t predict you',
        'Average score ${a.toStringAsFixed(1)} for what you loved, '
            '${b.toStringAsFixed(1)} for what you passed on.',
        meters: _averages(a, b),
        note: 'Average $name score out of 10.',
      );
    }
    return null;
  }

  Finding? _maker() {
    final m = creators.where((l) => l.isLike).firstOrNull;
    return m == null
        ? null
        : Finding(
            '✍️',
            'You keep coming back to ${m.label}',
            'Loved: ${m.loved.map((w) => w.title).join(', ')}.',
          );
  }

  /// Subject matter that goes with passing.
  Finding? _hardSubject() {
    final h = warnings.reversed
        .where((l) => l.skipped.length >= 3 && l.isDislike)
        .firstOrNull;
    return h == null
        ? null
        : Finding(
            '🚫',
            'You often pass on titles with: ${h.label.toLowerCase()}',
            'Passed on ${h.skipped.length} of ${h.judged}. '
                'You can keep these out altogether in Settings.',
            meters: [
              FindingMeter(
                'Passed on',
                h.skipped.length.toDouble(),
                h.judged.toDouble(),
                '${h.skipped.length} of ${h.judged}',
                passed: true,
              ),
            ],
            note: 'You can keep these out altogether in Settings.',
          );
  }

  /// The moods you told us against what you actually love.
  Finding? _saidAndDone() {
    if (_moodsChosen.isEmpty) return null;
    final miss = moods.reversed
        .where((l) => _moodsChosen.contains(l.key) && l.isDislike)
        .firstOrNull;
    if (miss != null) {
      return Finding(
        '🪞',
        'You picked ${miss.label}, but rarely love it',
        'You ${_tally(miss)}. You can change your moods in Settings.',
        meters: [FindingMeter.loved(miss.label, miss)],
        note: 'You can change your moods in Settings.',
      );
    }
    final hidden = moods
        .where(
          (l) =>
              !_moodsChosen.contains(l.key) && l.isLike && l.loved.length >= 3,
        )
        .firstOrNull;
    return hidden == null
        ? null
        : Finding(
            '🪞',
            '${hidden.label} isn’t in your moods, but could be',
            'You ${_tally(hidden)}. You can add it on the home screen.',
            meters: [FindingMeter.loved(hidden.label, hidden)],
            note: 'You can add it on the home screen.',
          );
  }

  /// The latest eight reactions against everything before them.
  Finding? _lately() {
    final order = history.where((h) => h.$2 != Reaction.seen).toList();
    if (order.length < 16) return null;
    List<Work> loves(Iterable<(Work, Reaction)> hs) => [
      for (final (w, r) in hs)
        if (r == Reaction.loved) w,
    ];
    final recent = loves(order.skip(order.length - 8));
    final before = loves(order.take(order.length - 8));
    if (recent.length < 3 || before.length < 3) return null;
    double share(List<Work> ws, Mood m) =>
        ws.where((w) => w.moods.contains(m)).length / ws.length;
    double change(Mood m) => share(recent, m) - share(before, m);
    final top = Mood.values.reduce((a, b) => change(b) > change(a) ? b : a);
    if (change(top) < 0.3) return null;
    final (now, then) = (
      (share(recent, top) * 100).round(),
      (share(before, top) * 100).round(),
    );
    return Finding(
      '📈',
      'Lately: more ${top.label}',
      '$now% of your latest loves, up from $then% before.',
      meters: [
        FindingMeter('Before', then.toDouble(), 100, '$then% of loves'),
        FindingMeter('Lately', now.toDouble(), 100, '$now% of loves'),
      ],
    );
  }
}

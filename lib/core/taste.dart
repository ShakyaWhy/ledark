import 'dart:math';

import 'models.dart';

/// How someone reacted to a title. Stored on the phone only; no login.
enum Reaction {
  loved('loved', 'Loved it', '❤️'),
  seen('seen', 'Seen it', '👁'),
  nope('nope', 'Not for me', '✕');

  const Reaction(this.id, this.label, this.emoji);
  final String id;
  final String label;
  final String emoji;

  static Reaction? tryId(String? id) {
    for (final r in Reaction.values) {
      if (r.id == id) return r;
    }
    return null;
  }
}

/// What the app has learned from reactions: which moods, subgenres, places
/// and creators someone leans towards or away from, and how intense they like it.
class TasteProfile {
  TasteProfile._(
    this.moods,
    this.tags,
    this.origins,
    this.creators,
    this.intensity,
    this.lovedCount,
    this.nopeCount,
  );

  final Map<Mood, double> moods;
  final Map<String, double> tags;
  final Map<String, double> origins;
  final Map<String, double> creators;

  /// Average of each content bar over loved titles (null until something is loved).
  final Map<Bar, double>? intensity;
  final int lovedCount;
  final int nopeCount;

  bool get isEmpty => lovedCount == 0 && nopeCount == 0;

  /// Tags too generic to say anything about taste.
  static const _ignoredTags = {
    'police',
    'coming-of-age',
    'romance',
    'comedy',
    'survival',
  };

  factory TasteProfile.from(
    Map<String, Reaction> reactions,
    Work? Function(String) byId,
  ) {
    final moods = <Mood, double>{};
    final tags = <String, double>{};
    final origins = <String, double>{};
    final creators = <String, double>{};
    final bars = <Bar, List<int>>{for (final b in Bar.values) b: []};
    var loved = 0, nope = 0;
    void add<K>(Map<K, double> m, K k, double v) => m[k] = (m[k] ?? 0) + v;

    for (final e in reactions.entries) {
      final w = byId(e.key);
      if (w == null) continue;
      final weight = switch (e.value) {
        Reaction.loved => 1.0,
        Reaction.nope => -1.0,
        Reaction.seen => 0.2, // seen says a little: they chose to watch it
      };
      if (e.value == Reaction.loved) loved++;
      if (e.value == Reaction.nope) nope++;
      for (final m in w.moods) {
        add(moods, m, weight);
      }
      for (final t in w.tags) {
        if (!_ignoredTags.contains(t)) add(tags, t, weight);
      }
      for (final o in w.origin) {
        if (o.length == 2 && o == o.toUpperCase()) {
          add(origins, o, weight); // country codes only
        }
      }
      add(creators, w.by, weight);
      if (e.value == Reaction.loved) {
        for (final b in Bar.values) {
          bars[b]!.add(w.level(b));
        }
      }
    }
    final intensity = loved == 0
        ? null
        : {
            for (final b in Bar.values)
              b: bars[b]!.reduce((a, c) => a + c) / bars[b]!.length,
          };
    return TasteProfile._(
      moods,
      tags,
      origins,
      creators,
      intensity,
      loved,
      nope,
    );
  }

  /// How well a title fits this taste, roughly -3..3. 0 when nothing is known.
  double fit(Work w) {
    if (isEmpty) return 0;
    var s = 0.0;
    for (final m in w.moods) {
      s += (moods[m] ?? 0) * 0.6;
    }
    for (final t in w.tags) {
      s += (tags[t] ?? 0) * 0.4;
    }
    for (final o in w.origin) {
      s += (origins[o] ?? 0) * 0.3;
    }
    s += (creators[w.by] ?? 0) * 1.0;
    // Squash so one strong signal can't dominate everything.
    return 3 * (2 / (1 + exp(-s / 3)) - 1);
  }

  /// Strongest leanings, for the "Your dark DNA" screen.
  List<MapEntry<K, double>> top<K>(
    Map<K, double> m, {
    int n = 5,
    bool positive = true,
  }) {
    final list =
        m.entries.where((e) => positive ? e.value > 0 : e.value < 0).toList()
          ..sort(
            (a, b) => positive
                ? b.value.compareTo(a.value)
                : a.value.compareTo(b.value),
          );
    return list.take(n).toList();
  }
}

/// Everything ranking needs to know about the person right now.
class RankContext {
  const RankContext({
    required this.moods,
    required this.taste,
    required this.country,
    required this.services,
    required this.gemsFirst,
    required this.servicesFirst,
    required this.reactions,
    this.byId,
  });

  final Set<Mood> moods;
  final TasteProfile taste;
  final Country country;
  final Set<String> services;
  final bool gemsFirst;
  final bool servicesFirst;
  final Map<String, Reaction> reactions;
  final Work? Function(String)? byId;

  bool onMyServices(Work w) =>
      w.offersIn(country).any((o) => services.contains(o.provider));
}

/// Ranks titles and says why. Every reason is a fact the app actually has:
/// your mood, a title you loved, your services, the source's vote count.
class Recommender {
  const Recommender(this.ctx);
  final RankContext ctx;

  double score(Work w) {
    final moodHits = ctx.moods.isEmpty
        ? 1
        : w.moods.where(ctx.moods.contains).length;
    var s = moodHits * 4.0;
    s += ctx.taste.fit(w) * 1.5;
    if (ctx.gemsFirst) {
      s += switch (w.fame) {
        Fame.gem => 1.0,
        Fame.famous => -1.0,
        _ => 0,
      };
    }
    // Something you can actually watch where you live beats something you can't.
    // (Books and manga are sold everywhere, so this only moves TV & movies.)
    if (w.world == World.tv) s += w.offersIn(ctx.country).isEmpty ? -2.0 : 0.6;
    if (ctx.servicesFirst && ctx.services.isNotEmpty && ctx.onMyServices(w)) {
      s += 1.2;
    }
    s += (w.details?.score ?? w.score10) / 10;
    return s;
  }

  List<Work> rank(Iterable<Work> pool) {
    final scored = [for (final w in pool) (w, score(w))]
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (w, _) in scored) w];
  }

  /// Picks from the top few, so a shuffle changes the answer without
  /// dropping to poor matches.
  Work? pick(Iterable<Work> pool, int seed, {int spread = 4}) {
    final ranked = rank(pool);
    if (ranked.isEmpty) return null;
    return ranked[Random(seed).nextInt(min(spread, ranked.length))];
  }

  /// The loved title most like [w], for "Because you loved…".
  Work? closestLoved(Work w) {
    final byId = ctx.byId;
    if (byId == null) return null;
    Work? best;
    var bestScore = 0.0;
    for (final e in ctx.reactions.entries) {
      if (e.value != Reaction.loved || e.key == w.id) continue;
      final l = byId(e.key);
      if (l == null) continue;
      final shared =
          l.moods.where(w.moods.contains).length * 1.0 +
          l.tags.where(w.tags.contains).length * 0.6 +
          (l.by == w.by ? 3 : 0) +
          (l.origin.any(w.origin.contains) ? 0.4 : 0);
      if (shared > bestScore) {
        bestScore = shared;
        best = l;
      }
    }
    return bestScore >= 1.5 ? best : null;
  }

  /// One short line, at most two reasons, most personal first.
  String why(Work w, {Map<Bar, int>? comfort}) {
    final reasons = <String>[];
    if (closestLoved(w) case final l?) {
      reasons.add(
        l.by == w.by
            ? 'From the maker of ${l.title}, which you loved'
            : 'Because you loved ${l.title}',
      );
    }
    final moodHit = w.moods.where(ctx.moods.contains).firstOrNull;
    if (moodHit != null && reasons.length < 2) {
      reasons.add('fits your ${moodHit.label} mood');
    }
    if (ctx.services.isNotEmpty && reasons.length < 2) {
      final mine = w
          .offersIn(ctx.country)
          .where((o) => ctx.services.contains(o.provider))
          .firstOrNull;
      if (mine != null) reasons.add("it's on your ${mine.provider}");
    }
    if (w.isGem && reasons.length < 2) {
      final n = w.details?.scoreCount;
      // Open Library's counts are too sparse to quote; the gem label still stands.
      final quotable = n != null && w.details!.source != 'openlibrary';
      reasons.add(
        quotable
            ? 'rated high by only ${_compact(n)} people on ${w.details!.sourceLabel}'
            : 'a hidden gem',
      );
    }
    if (comfort != null &&
        reasons.length < 2 &&
        (comfort[Bar.gore] ?? 10) <= 4) {
      reasons.add('light on gore, as you asked');
    }
    if (reasons.isEmpty) {
      final s = w.details?.score;
      return s != null
          ? 'Rated ${s.toStringAsFixed(1)} on ${w.details!.sourceLabel}.'
          : 'A LeDark pick.';
    }
    final line = reasons.join(', and ');
    return '${line[0].toUpperCase()}${line.substring(1)}.';
  }

  static String _compact(int n) =>
      n >= 1000 ? '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}k' : '$n';
}

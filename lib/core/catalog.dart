import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';
import 'mood_rules.dart';

/// The bundled, hand-curated catalogue (V1: app-only, no backend).
class Catalog {
  Catalog._(this.works, this.version, [this.config = const {}])
    : _byId = {for (final w in works) w.id: w};

  final List<Work> works;

  /// Bundled catalogue: 1. Remote: seconds since epoch of its last change.
  final int version;

  /// Public app settings from the backend (affiliate tags, trial links).
  final Map<String, dynamic> config;
  final Map<String, Work> _byId;

  /// Moods worth offering: the core seven, and any newer mood that has at
  /// least [_minMoodTitles] titles, so nobody picks one that comes up empty.
  late final List<Mood> activeMoods = [
    for (final m in Mood.values)
      if (!m.extra ||
          works.where((w) => w.moods.contains(m)).length >= _minMoodTitles)
        m,
  ];
  static const _minMoodTitles = 5;

  static Future<Catalog> load() async {
    final raw = await rootBundle.loadString('assets/data/catalog.json');
    return Catalog.parse(raw);
  }

  factory Catalog.parse(String raw) {
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final presets = (json['presets'] as Map<String, dynamic>? ?? const {}).map(
      (k, v) => MapEntry(k, _parseWhere(v as Map<String, dynamic>)),
    );
    final works = <Work>[];
    for (final t in json['titles'] as List) {
      final m = t as Map<String, dynamic>;
      // Skip worlds this version doesn't show (e.g. games in an old cache).
      final world = World.tryId(m['w'] as String);
      if (world == null) continue;
      final where = m['where'];
      final handMoods = [
        for (final id in m['moods'] as List) ?Mood.tryId(id as String),
      ];
      final handTags = [
        for (final x in m['tags'] as List? ?? const []) x as String,
      ];
      final maturity = {
        for (final b in Bar.values)
          b: ((m['m'] as Map<String, dynamic>)[b.key] as num? ?? 1).toInt(),
      };
      final details = m['details'] == null
          ? null
          : WorkDetails.fromJson(m['details'] as Map<String, dynamic>);
      final syncedTags = [
        for (final x in details?.extra['tags'] as List? ?? const [])
          x as String,
      ];
      works.add(
        Work(
          id: m['id'] as String,
          world: world,
          title: m['title'] as String,
          year: m['year'] as int,
          by: m['by'] as String,
          format: m['fmt'] as String,
          rating: (m['rating'] as num).toDouble(),
          vibe: m['vibe'] as String,
          // Hand-set moods first: they lead wherever only one is shown.
          moods: {
            ...handMoods,
            ...ruleMoods(
              moods: handMoods.toSet(),
              tags: {...handTags, ...syncedTags},
              genres: details?.genres ?? const [],
              maturity: maturity,
            ),
          }.toList(),
          maturity: maturity,
          triggers: [for (final x in m['tw'] as List? ?? const []) x as String],
          related: [for (final x in m['rel'] as List? ?? const []) x as String],
          curatedTags: handTags,
          where: where is String
              ? presets[where]!
              : _parseWhere(where as Map<String, dynamic>? ?? const {}),
          details: details,
          curatedFame: Fame.from((m['ids'] as Map?)?['fame']),
          facts: (m['facts'] as Map?)?.cast<String, dynamic>() ?? const {},
        ),
      );
    }
    if (works.isEmpty) throw const FormatException('Catalogue has no titles');
    return Catalog._(
      works,
      (json['version'] as num? ?? 0).toInt(),
      (json['config'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }

  static Map<String, List<Offer>> _parseWhere(Map<String, dynamic> m) => m.map(
    (country, offers) => MapEntry(country, [
      for (final o in offers as List)
        Offer(
          (o as Map<String, dynamic>)['p'] as String,
          Access.fromId(o['t'] as String),
          url: o['url'] as String?,
          price: o['price'] as String?,
        ),
    ]),
  );

  Work? byId(String id) => _byId[id];

  /// Cross-media chain: curated links first, then the closest mood match
  /// from each other world, never the same world twice in a row.
  List<Work> crossovers(Work w, bool Function(Work) visible) {
    final out = <Work>[];
    for (final id in w.related) {
      final r = _byId[id];
      if (r != null && visible(r)) out.add(r);
    }
    for (final world in World.values) {
      if (world == w.world || out.any((o) => o.world == world)) continue;
      final best = works.where((o) => o.world == world && visible(o)).toList()
        ..sort((a, b) => _overlap(b, w).compareTo(_overlap(a, w)));
      if (best.isNotEmpty && _overlap(best.first, w) > 0) out.add(best.first);
    }
    return out;
  }

  static int _overlap(Work a, Work b) => a.moods.where(b.moods.contains).length;

  /// Tonight's picks: one per world. Mood match always wins; among equal
  /// matches, [gemsFirst] favours gems over famous titles. Weighted toward the chosen moods and,
  /// with [gemsFirst], away from the titles everyone already knows.
  Map<World, Work> picks(
    Set<Mood> moods,
    bool Function(Work) visible,
    int seed, {
    bool gemsFirst = false,
  }) {
    final rnd = Random(seed);
    final out = <World, Work>{};
    for (final world in World.values) {
      final pool = works.where((w) => w.world == world && visible(w)).toList();
      if (pool.isEmpty) continue;
      int score(Work w) =>
          (moods.isEmpty ? 1 : w.moods.where(moods.contains).length) * 4 +
          (gemsFirst ? _fameBonus(w.fame) : 0);
      final best = pool.map(score).reduce(max);
      final top = pool.where((w) => score(w) == best).toList();
      // Mix in near misses so a shuffle has somewhere to go.
      final near = best > 1
          ? pool
                .where((w) => score(w) == best - 1 || score(w) == best - 2)
                .toList()
          : <Work>[];
      final choices = [...top, ...top, ...near];
      out[world] = choices[rnd.nextInt(choices.length)];
    }
    return out;
  }

  static int _fameBonus(Fame f) => switch (f) {
    Fame.gem => 1,
    Fame.famous => -1,
    _ => 0,
  };

  /// Little-known, highly rated titles, best first.
  List<Work> gems(bool Function(Work) visible) =>
      works.where((w) => w.isGem && visible(w)).toList()..sort(
        (a, b) => (b.details?.score ?? b.score10).compareTo(
          a.details?.score ?? a.score10,
        ),
      );

  List<Work> search(String q, bool Function(Work) visible) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return const [];
    return works.where((w) {
      if (!visible(w)) return false;
      return w.title.toLowerCase().contains(s) ||
          w.by.toLowerCase().contains(s) ||
          w.format.toLowerCase().contains(s) ||
          w.moods.any((m) => m.label.toLowerCase().contains(s));
    }).toList()..sort((a, b) {
      final ap = a.title.toLowerCase().startsWith(s) ? 0 : 1;
      final bp = b.title.toLowerCase().startsWith(s) ? 0 : 1;
      return ap != bp ? ap - bp : b.rating.compareTo(a.rating);
    });
  }
}

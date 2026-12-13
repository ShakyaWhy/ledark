import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'catalog.dart';
import 'models.dart';

enum MindRole {
  director('Director'),
  writer('Writer'),
  manga('Manga & webtoons');

  const MindRole(this.label);
  final String label;

  static MindRole? tryId(Object? id) =>
      values.where((r) => r.name == id).firstOrNull;
}

/// A director, novelist or manga artist known for dark work.
class Mind {
  const Mind(this.name, this.role, this.line);
  final String name;
  final MindRole role;

  /// One line in LeDark's own words.
  final String line;

  bool get isDirector => role == MindRole.director;
}

/// A mind with the titles of theirs the user's limits allow.
class MindShelf {
  MindShelf(this.mind, List<Work> works)
    : works = [...works]..sort((a, b) => a.year.compareTo(b.year));

  final Mind mind;

  /// Oldest first, never empty.
  final List<Work> works;

  static int _total(Work w) => w.maturity.values.fold(0, (a, b) => a + b);

  static int _byIntensity(Work a, Work b) {
    final peak = a.peak.compareTo(b.peak);
    return peak != 0 ? peak : _total(a).compareTo(_total(b));
  }

  /// The gentlest way in.
  Work get startHere => works.reduce((a, b) => _byIntensity(b, a) < 0 ? b : a);

  /// The most intense, by LeDark's own violence, sex and gore bars.
  Work get darkest => works.reduce((a, b) => _byIntensity(b, a) > 0 ? b : a);
}

/// "Dark Minds at Work": who made the titles, and where to go next.
class Minds {
  Minds(this.all);

  final List<Mind> all;

  /// One title doesn't make a page worth opening.
  static const minTitles = 2;

  static Minds? _loaded;
  static Minds get instance => _loaded ?? Minds(const []);

  static Future<void> load() async => _loaded = Minds.parse(
    await rootBundle.loadString('assets/data/minds.json'),
  );

  factory Minds.parse(String raw) => Minds([
    for (final m in (jsonDecode(raw) as Map<String, dynamic>)['minds'] as List)
      if (MindRole.tryId((m as Map)['role']) case final role?)
        Mind(m['name'] as String, role, m['line'] as String),
  ]);

  /// Names in a credit such as "Doc Hammer & Christopher McCulloch".
  static Set<String> creditedIn(String by) => {
    for (final n in by.split(RegExp(r'\s*(?:,|&)\s*|\s+and\s+')))
      if (n.trim().isNotEmpty) n.trim().toLowerCase(),
  };

  /// Minds with enough titles in the catalogue, in our order. [visible]
  /// applies the user's limits; a mind with nothing left is dropped.
  List<MindShelf> shelves(Catalog catalog, bool Function(Work) visible) {
    final byName = <String, List<Work>>{};
    for (final w in catalog.works) {
      for (final n in creditedIn(w.by)) {
        (byName[n] ??= []).add(w);
      }
    }
    return [
      for (final m in all)
        if (byName[m.name.toLowerCase()] case final works?
            when works.length >= minTitles)
          if (works.where(visible).toList() case final open
              when open.isNotEmpty)
            MindShelf(m, open),
    ];
  }

  /// The shelf of whoever made [w], if they have one.
  MindShelf? shelfFor(Work w, Catalog catalog, bool Function(Work) visible) {
    final names = creditedIn(w.by);
    if (!all.any((m) => names.contains(m.name.toLowerCase()))) return null;
    return shelves(
      catalog,
      visible,
    ).where((s) => names.contains(s.mind.name.toLowerCase())).firstOrNull;
  }

  /// Where to go next on the other side: reads after a director, films and
  /// shows after an author. True sources and adaptations come first, then
  /// our hand-made links, then the closest match in mood and theme.
  static List<({Work work, bool sameStory})> crossOver(
    MindShelf shelf,
    Catalog catalog,
    bool Function(Work) visible, {
    int take = 4,
  }) {
    final realm = shelf.works.first.world.realm;
    final stories = <String>{}, linked = <String>{};
    for (final w in shelf.works) {
      for (final b in w.factList('bridge')) {
        if (b['to'] case final String id) stories.add(id);
      }
      linked.addAll(w.related);
    }
    final moods = <Mood, int>{};
    final tags = <String, int>{};
    for (final w in shelf.works) {
      for (final m in w.moods) {
        moods[m] = (moods[m] ?? 0) + 1;
      }
      for (final t in w.tags) {
        tags[t] = (tags[t] ?? 0) + 1;
      }
    }
    final n = shelf.works.length;
    double score(Work w) {
      if (stories.contains(w.id)) return 1000;
      var s = linked.contains(w.id) ? 100.0 : 0.0;
      for (final m in w.moods) {
        s += (moods[m] ?? 0) / n;
      }
      for (final t in w.tags) {
        s += 1.5 * (tags[t] ?? 0) / n;
      }
      return s + (w.isGem ? 0.3 : 0);
    }

    final scored = [
      for (final w in catalog.works)
        if (w.world.realm != realm && visible(w)) (w, score(w)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return [
      for (final (w, s) in scored.take(take))
        if (s >= 1) (work: w, sameStory: stories.contains(w.id)),
    ];
  }
}

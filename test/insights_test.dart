import 'package:flutter_test/flutter_test.dart';
import 'package:ledark/core/insights.dart';
import 'package:ledark/core/models.dart';
import 'package:ledark/core/mood_rules.dart';
import 'package:ledark/core/taste.dart';

Work _work(
  String id, {
  List<Mood> moods = const [Mood.horror],
  int gore = 5,
  List<String> triggers = const [],
}) => Work(
  id: id,
  world: World.tv,
  title: id,
  year: 2010,
  by: 'Maker $id',
  format: 'Movie',
  rating: 8,
  vibe: 'v',
  moods: moods,
  maturity: {Bar.violence: 5, Bar.sex: 1, Bar.gore: gore},
  triggers: triggers,
  related: const [],
  where: const {},
);

TasteInsights _insights(Map<Work, Reaction> r, {Set<Mood> chosen = const {}}) {
  final byId = {for (final w in r.keys) w.id: w};
  return TasteInsights.from(
    reactions: {for (final e in r.entries) e.key.id: e.value},
    byId: (id) => byId[id],
    visible: r.keys.toList(),
    moodsChosen: chosen,
  );
}

Set<Mood> _rules({
  Set<String> tags = const {},
  List<String> genres = const [],
  int violence = 1,
}) => ruleMoods(
  moods: const {},
  tags: tags,
  genres: genres,
  maturity: {Bar.violence: violence, Bar.sex: 1, Bar.gore: 1},
);

void main() {
  group('mood rules', () {
    test('a filthy cartoon is animation, not live-action raunch', () {
      expect(_rules(tags: {'raunchy'}, genres: ['Animation', 'Comedy']), {
        Mood.raunchyAnimation,
      });
      expect(_rules(tags: {'raunchy', 'comedy'}), {Mood.raunchyComedy});
    });

    test('a cartoon set by hand is not live-action raunch before it syncs', () {
      final moods = ruleMoods(
        moods: {Mood.raunchyAnimation},
        tags: {'raunchy', 'dark-comedy'},
        genres: const [],
        maturity: const {},
      );
      expect(moods, isNot(contains(Mood.raunchyComedy)));
    });

    test('raunchy without comedy is not a comedy', () {
      expect(_rules(tags: {'raunchy', 'romance'}), isEmpty);
    });

    test('a ghost story is not a dark thriller', () {
      expect(_rules(genres: ['Thriller'], violence: 7), {Mood.darkThriller});
      expect(
        _rules(genres: ['Thriller'], tags: {'supernatural'}, violence: 7),
        isEmpty,
      );
    });

    test('a mild twist is not a darkest twist', () {
      expect(_rules(tags: {'twists'}, violence: 3), isEmpty);
      expect(_rules(tags: {'twists'}, violence: 8), {Mood.darkestTwist});
    });
  });

  group('insights', () {
    test('likes and dislikes come from love rate, not from volume', () {
      final i = _insights({
        for (var n = 0; n < 4; n++)
          _work('r$n', moods: [Mood.darkRomance]): Reaction.loved,
        for (var n = 0; n < 5; n++) _work('hl$n'): Reaction.loved,
        for (var n = 0; n < 7; n++) _work('hn$n'): Reaction.nope,
      });
      expect(
        i.headline,
        'You fall for Dark Romance, and tend to pass on Horror & Gore.',
      );
      expect(i.lovePercent, 56);
    });

    test('loving everything still shows favourites', () {
      final i = _insights({
        for (var n = 0; n < 5; n++) _work('a$n'): Reaction.loved,
      });
      expect(i.headline, 'You fall for Horror & Gore.');
    });

    test('seen-only titles never move a rate', () {
      final i = _insights({
        _work('a'): Reaction.loved,
        _work('b'): Reaction.seen,
        _work('c'): Reaction.nope,
      });
      expect(i.judged, 2);
      expect(i.moods.single.rate, 0.5);
      expect(i.moods.single.seen.length, 1);
    });

    test('names what separates loved from passed on, with the numbers', () {
      final i = _insights({
        for (var n = 0; n < 4; n++) _work('l$n', gore: 2): Reaction.loved,
        for (var n = 0; n < 4; n++)
          _work('n$n', gore: 9, triggers: ['Torture']): Reaction.nope,
      });
      final gore = i.findings.firstWhere((f) => f.title.startsWith('Gore'));
      expect(gore.title, 'Gore puts you off');
      expect(gore.evidence, allOf(contains('2.0'), contains('9.0')));
      expect(i.findings.any((f) => f.title.contains('torture')), isTrue);
    });

    test('a drawn finding shows the same numbers as its words', () {
      final i = _insights({
        for (var n = 0; n < 4; n++) _work('l$n', gore: 2): Reaction.loved,
        for (var n = 0; n < 4; n++) _work('n$n', gore: 9): Reaction.nope,
      });
      final gore = i.findings.firstWhere((f) => f.title.startsWith('Gore'));
      expect([for (final m in gore.meters) m.shown], ['2.0', '9.0']);
      expect([for (final m in gore.meters) m.share], [0.2, 0.9]);
      expect([for (final m in gore.meters) m.passed], [false, true]);
      for (final f in i.findings) {
        for (final m in f.meters) {
          expect(f.evidence, contains(m.shown));
        }
      }
    });

    test('only passes: no crash, and no love is claimed', () {
      final i = _insights({
        for (var n = 0; n < 4; n++) _work('n$n'): Reaction.nope,
      });
      expect(i.headline, 'You tend to pass on Horror & Gore.');
      expect(i.bars.first.loved, isNull);
    });

    test('points out a chosen mood that is rarely loved', () {
      final i = _insights(
        {
          for (var n = 0; n < 4; n++) _work('n$n'): Reaction.nope,
          for (var n = 0; n < 4; n++)
            _work('l$n', moods: [Mood.slowCrime]): Reaction.loved,
        },
        chosen: {Mood.horror},
      );
      expect(
        i.findings.any((f) => f.title.contains('picked Horror & Gore')),
        isTrue,
      );
    });

    test('notices a recent shift, in the order people reacted', () {
      final i = _insights({
        for (var n = 0; n < 8; n++) _work('old$n'): Reaction.loved,
        for (var n = 0; n < 8; n++)
          _work('new$n', moods: [Mood.darkFantasy]): Reaction.loved,
      });
      expect(
        i.findings.any((f) => f.title == 'Lately: more Dark Fantasy'),
        isTrue,
      );
    });

    test('titles no longer in the catalogue are ignored', () {
      final i = TasteInsights.from(
        reactions: const {'gone': Reaction.loved},
        byId: (_) => null,
        visible: const [],
      );
      expect(i.judged, 0);
      expect(i.findings, isEmpty);
    });
  });
}

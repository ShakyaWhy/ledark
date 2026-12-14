import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ledark/core/app_state.dart';
import 'package:ledark/core/catalog.dart';
import 'package:ledark/core/links.dart';
import 'package:ledark/core/models.dart';
import 'package:ledark/core/query.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Catalog catalog;

  setUpAll(() {
    catalog = Catalog.parse(
      File('assets/data/catalog.json').readAsStringSync(),
    );
  });

  Future<AppState> freshState([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    return AppState(await SharedPreferences.getInstance(), catalog);
  }

  group('seed catalogue', () {
    test('has the seed list plus hidden-gem movies and series', () {
      final count = {
        for (final w in World.values)
          w: catalog.works.where((x) => x.world == w).length,
      };
      expect(count[World.tv], 304);
      expect(count[World.manga], 73);
      expect(count[World.book], 76);
    });

    test('ids are unique and every related id exists', () {
      final ids = catalog.works.map((w) => w.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final w in catalog.works) {
        for (final r in w.related) {
          expect(catalog.byId(r), isNotNull, reason: '${w.id} -> $r');
        }
      }
    });

    test('every book has a sourced country, so it shows in the Atlas', () {
      for (final w in catalog.works.where((w) => w.world == World.book)) {
        expect(w.originCountries, isNotEmpty, reason: w.id);
        for (final o in w.factList('origin')) {
          expect(o['src'], startsWith('https://www.wikidata.org/wiki/Q'));
        }
      }
      expect(catalog.byId('ring-suzuki')!.originCountries, {'JP'});
      expect(catalog.byId('mexican-gothic')!.originCountries, {'CA', 'MX'});
    });

    test('every title is fully curated', () {
      for (final w in catalog.works) {
        expect(w.moods, isNotEmpty, reason: w.id);
        expect(w.vibe.length, inInclusiveRange(20, 120), reason: w.id);
        for (final b in Bar.values) {
          expect(
            w.level(b),
            inInclusiveRange(1, 10),
            reason: '${w.id} ${b.key}',
          );
        }
      }
    });

    test('Mirzapur is geo-filtered out of the UAE but streams in India', () {
      final m = catalog.byId('mirzapur')!;
      expect(m.offersIn(Country.uae), isEmpty);
      expect(
        m.offersIn(Country.india).map((o) => o.provider),
        contains('Prime Video'),
      );
    });

    test('every provider gets an https link', () {
      for (final w in catalog.works) {
        for (final c in Country.values) {
          for (final o in w.offersIn(c)) {
            expect(providerLink(o.provider, w, c).scheme, 'https');
          }
        }
      }
    });
  });

  group('age gate', () {
    final today = DateTime(2026, 12, 8);

    test('18 today passes, one day short is blocked', () async {
      final ok = await freshState();
      expect(
        await ok.submitBirthDate(DateTime(2008, 12, 8), now: today),
        isTrue,
      );
      expect(ok.ageVerified, isTrue);

      final young = await freshState();
      expect(
        await young.submitBirthDate(DateTime(2008, 12, 9), now: today),
        isFalse,
      );
      expect(young.ageBlocked, isTrue);
      expect(young.ageVerified, isFalse);
    });
  });

  group('safety and picks', () {
    test('hide mature removes anything with a bar of 8 or more', () async {
      final s = await freshState();
      await s.setHideMature(true);
      expect(s.visible(catalog.byId('the-boys')!), isFalse);
      expect(s.visible(catalog.byId('tower-of-god')!), isTrue);
    });

    test('UAE defaults to hiding mature content', () async {
      final s = await freshState();
      await s.setCountry(Country.uae, applyStrictDefault: true);
      expect(s.hideMature, isTrue);
      await s.setCountry(Country.india, applyStrictDefault: true);
      expect(s.hideMature, isFalse);
    });

    test('comfort limits filter by the chosen bar', () async {
      final s = await freshState();
      await s.setComfort(Bar.sex, 5);
      expect(s.visible(catalog.byId('haunting-adeline')!), isFalse);
      expect(s.visible(catalog.byId('pluto')!), isTrue);
    });

    test('tonight gives one pick per world, matching the mood', () async {
      final s = await freshState();
      await s.toggleMood(Mood.darkRomance);
      for (var seed = 0; seed < 20; seed++) {
        final picks = catalog.picks(s.moods, s.visible, seed);
        expect(picks.keys.toSet(), World.values.toSet());
        expect(picks[World.book]!.moods, contains(Mood.darkRomance));
      }
    });

    test('a fourth mood replaces the oldest', () async {
      final s = await freshState();
      for (final m in [
        Mood.horror,
        Mood.mindBending,
        Mood.darkRomance,
        Mood.slowCrime,
      ]) {
        await s.toggleMood(m);
      }
      expect(s.moods, {Mood.mindBending, Mood.darkRomance, Mood.slowCrime});
    });

    test('cross-media chain leaves the starting world', () async {
      final s = await freshState();
      final chain = catalog.crossovers(catalog.byId('berserk')!, s.visible);
      expect(chain.first.id, 'elden-ring');
      expect(chain.map((w) => w.world).toSet().length, greaterThan(1));
    });
  });

  group('PIN and My List', () {
    test('PIN is checked by hash and survives a restart', () async {
      final s = await freshState();
      await s.setPin('4821');
      expect(s.checkPin('4821'), isTrue);
      expect(s.checkPin('0000'), isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys().any((k) => prefs.get(k).toString().contains('4821')),
        isFalse,
      );

      final again = AppState(prefs, catalog);
      expect(again.locked, isTrue);
      expect(again.checkPin('4821'), isTrue);
    });

    test('My List persists mixed worlds and statuses', () async {
      final s = await freshState();
      await s.setStatus(catalog.byId('dark')!, ListStatus.active);
      await s.setStatus(catalog.byId('berserk')!, ListStatus.want);
      await s.setStatus(catalog.byId('elden-ring')!, ListStatus.done);
      await s.setStatus(catalog.byId('berserk')!, null);

      final again = AppState(await SharedPreferences.getInstance(), catalog);
      expect(again.list, {
        'dark': ListStatus.active,
        'elden-ring': ListStatus.done,
      });
    });

    test('reset keeps the age check but clears the rest', () async {
      final s = await freshState({'ageVerified': true, 'onboarded': true});
      await s.setPin('1111');
      await s.setStatus(catalog.byId('dark')!, ListStatus.want);
      await s.reset();
      expect(s.ageVerified, isTrue);
      expect(s.onboarded, isFalse);
      expect(s.pinEnabled, isFalse);
      expect(s.list, isEmpty);
    });
  });

  group('remote catalogue format', () {
    test('parses synced details, direct links and prices without presets', () {
      final c = Catalog.parse('''
        {"version": 1765180800, "titles": [{
          "id": "elden-ring", "w": "game", "title": "Elden Ring", "year": 2022, "by": "FromSoftware",
          "fmt": "Game", "rating": 9.6, "vibe": "A shattered kingdom and gods that hit very hard.",
          "moods": ["dark_fantasy"], "m": {"v": 8, "l": 2, "b": 2, "g": 8, "s": 1},
          "where": {"IN": [{"p": "Steam", "t": "buy", "url": "https://store.steampowered.com/app/1245620/", "price": "₹ 3,599"}]},
          "details": {"source": "rawg", "poster": "https://media.rawg.io/x.jpg", "genres": ["Action", "RPG"],
                      "people": ["FromSoftware"], "score": 9.4, "status": "Released 2022-02-25",
                      "extra": {"platforms": ["PC", "PlayStation 5"]}}
        }]}
      ''');
      final w = c.byId('elden-ring')!;
      expect(c.version, 1765180800);
      final steam = w.offersIn(Country.india).single;
      expect(steam.price, '₹ 3,599');
      expect(steam.url, startsWith('https://store.steampowered.com/'));
      expect(w.offersIn(Country.us), isEmpty);
      expect(w.details!.sourceLabel, 'RAWG');
      expect(w.details!.score, 9.4);
      expect(w.details!.extra['platforms'], contains('PC'));
    });

    test('an empty catalogue is rejected so the app keeps its old one', () {
      expect(
        () => Catalog.parse('{"version": 5, "titles": []}'),
        throwsFormatException,
      );
    });
  });

  group('hidden gems', () {
    test('movies are in the TV & Movies world and can be filtered', () async {
      final s = await freshState();
      final movies = s.worksIn(World.tv, format: 'Movie');
      expect(movies.length, 192);
      expect(movies.every((w) => w.isMovie), isTrue);
      expect(
        s.worksIn(World.tv, format: 'Series').any((w) => w.isMovie),
        isFalse,
      );
    });

    test('a hand-set fame label is used until the backend sends one', () {
      // TV & movies: no hand-set labels; fame comes from TMDB vote counts only.
      expect(
        catalog.works
            .where((w) => w.world == World.tv)
            .every((w) => w.curatedFame == Fame.unknown),
        isTrue,
      );
      expect(catalog.byId('last-house-needless')!.isGem, isTrue);
    });
  });

  group('typed search', () {
    Future<List<Work>> search(String q) async {
      final s = await freshState();
      return Query.parse(q).run(catalog.works.where(s.visible));
    }

    test('every mood has at least 10 titles in every world', () {
      for (final m in Mood.values.where((m) => !m.extra)) {
        for (final w in World.values) {
          final n = catalog.works
              .where((x) => x.world == w && x.moods.contains(m))
              .length;
          expect(n, greaterThanOrEqualTo(10), reason: '${m.id} in ${w.id}');
        }
      }
    });

    test(
      '"raunchy and dark comedies" puts titles that are both first',
      () async {
        final q = Query.parse('raunchy and dark comedies');
        expect(q.understood, containsAll(['Raunchy', 'Dark comedy']));
        final r = await search('raunchy and dark comedies');
        expect(r.length, greaterThan(20));
        final top = r.take(5);
        expect(
          top.every(
            (w) => w.tags.contains('raunchy') && w.tags.contains('dark-comedy'),
          ),
          isTrue,
        );
      },
    );

    test('"dark horror slasher" leads with slashers', () async {
      final r = await search('dark horror slasher');
      expect(r.take(8).every((w) => w.tags.contains('slasher')), isTrue);
    });

    test('world, format and gem filters', () async {
      expect(
        (await search('horror manga')).every((w) => w.world == World.manga),
        isTrue,
      );
      expect((await search('raunchy movies')).every((w) => w.isMovie), isTrue);
      expect(Query.parse('show me horror').filters.format, isNull);
    });
  });

  group('v2 simplification', () {
    test('7 core moods, 3 bars, no games', () {
      expect(Mood.values.where((m) => !m.extra).length, 7);
      expect(Bar.values.length, 3);
      expect(catalog.works.map((w) => w.world).toSet(), World.values.toSet());
    });

    test('v1 mood ids saved on a phone map to v2 moods', () {
      expect(Mood.tryId('twists'), Mood.mindBending);
      expect(Mood.tryId('raunchy'), Mood.wickedComedy);
      expect(Mood.tryId('gore'), Mood.horror);
      expect(Mood.tryId('bold'), isNull);
    });

    test(
      'an old cached catalogue with games still loads, without the games',
      () {
        final c = Catalog.parse(
          '{"version": 1, "titles": ['
          '{"id": "g", "w": "game", "title": "G", "year": 2020, "by": "x", "fmt": "Game", "rating": 8, "vibe": "v", "moods": [], "m": {}},'
          '{"id": "t", "w": "tv", "title": "T", "year": 2020, "by": "x", "fmt": "Series", "rating": 8, "vibe": "v", "moods": ["twists"], "m": {}}'
          ']}',
        );
        expect(c.works.map((w) => w.id), ['t']);
        expect(c.byId('t')!.moods, [Mood.mindBending]);
      },
    );

    test('every v2 mood has at least 10 titles in every world', () {
      for (final m in Mood.values.where((m) => !m.extra)) {
        for (final w in World.values) {
          expect(
            catalog.works
                .where((x) => x.world == w && x.moods.contains(m))
                .length,
            greaterThanOrEqualTo(10),
            reason: '${m.id} in ${w.id}',
          );
        }
      }
    });
  });
}

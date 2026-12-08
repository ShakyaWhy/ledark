import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ledark/core/app_state.dart';
import 'package:ledark/core/catalog.dart';
import 'package:ledark/core/links.dart';
import 'package:ledark/core/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Catalog catalog;

  setUpAll(() {
    catalog = Catalog.parse(File('assets/data/catalog.json').readAsStringSync());
  });

  Future<AppState> freshState([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    return AppState(await SharedPreferences.getInstance(), catalog);
  }

  group('seed catalogue', () {
    test('has the plan.md seed list across all four worlds', () {
      final count = {for (final w in World.values) w: catalog.works.where((x) => x.world == w).length};
      expect(count[World.tv], 15);
      expect(count[World.manga], 12);
      expect(count[World.book], 12);
      expect(count[World.game], 12);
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

    test('every title is fully curated', () {
      for (final w in catalog.works) {
        expect(w.moods, isNotEmpty, reason: w.id);
        expect(w.vibe.length, inInclusiveRange(20, 120), reason: w.id);
        for (final b in Bar.values) {
          expect(w.level(b), inInclusiveRange(1, 10), reason: '${w.id} ${b.key}');
        }
      }
    });

    test('Mirzapur is geo-filtered out of the UAE but streams in India', () {
      final m = catalog.byId('mirzapur')!;
      expect(m.offersIn(Country.uae), isEmpty);
      expect(m.offersIn(Country.india).map((o) => o.provider), contains('Prime Video'));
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
      expect(await ok.submitBirthDate(DateTime(2008, 12, 8), now: today), isTrue);
      expect(ok.ageVerified, isTrue);

      final young = await freshState();
      expect(await young.submitBirthDate(DateTime(2008, 12, 9), now: today), isFalse);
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
      await s.setComfort(Bar.spice, 5);
      expect(s.visible(catalog.byId('haunting-adeline')!), isFalse);
      expect(s.visible(catalog.byId('elden-ring')!), isTrue);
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
      for (final m in [Mood.gore, Mood.psych, Mood.bold, Mood.twists]) {
        await s.toggleMood(m);
      }
      expect(s.moods, {Mood.psych, Mood.bold, Mood.twists});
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
      expect(prefs.getKeys().any((k) => prefs.get(k).toString().contains('4821')), isFalse);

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
      expect(again.list, {'dark': ListStatus.active, 'elden-ring': ListStatus.done});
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
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ledark/core/catalog.dart';
import 'package:ledark/core/minds.dart';
import 'package:ledark/core/models.dart';

void main() {
  final catalog = Catalog.parse(
    File('assets/data/catalog.json').readAsStringSync(),
  );
  final minds = Minds.parse(File('assets/data/minds.json').readAsStringSync());
  bool all(Work w) => true;
  MindShelf shelf(String name) =>
      minds.shelves(catalog, all).firstWhere((s) => s.mind.name == name);

  group('dark minds', () {
    test('both directors and writers have pages', () {
      final s = minds.shelves(catalog, all);
      expect(s.where((m) => m.mind.isDirector).length, greaterThan(2));
      expect(s.where((m) => !m.mind.isDirector).length, greaterThan(5));
    });

    test('shared credits are split, whole names only', () {
      expect(Minds.creditedIn('A One, B Two & C Three and D Four'), {
        'a one',
        'b two',
        'c three',
        'd four',
      });
      expect(Minds.creditedIn('Bob Clark'), isNot(contains('clark')));
      expect(Minds.creditedIn('Andy Sand'), {'andy sand'});
    });

    test('one title is not enough for a page', () {
      for (final s in minds.shelves(catalog, all)) {
        expect(s.works.length, greaterThanOrEqualTo(Minds.minTitles));
      }
    });

    test('limits hide titles, and a mind with none left', () {
      final gentle = minds.shelves(catalog, (w) => w.peak < 8);
      for (final s in gentle) {
        expect(s.works.every((w) => w.peak < 8), isTrue);
      }
      expect(minds.shelves(catalog, (_) => false), isEmpty);
    });

    test('the way in is never darker than the deep end', () {
      for (final s in minds.shelves(catalog, all)) {
        expect(s.startHere.peak, lessThanOrEqualTo(s.darkest.peak));
      }
    });

    test('directors lead to reads, writers to films and shows', () {
      for (final s in minds.shelves(catalog, all)) {
        final next = Minds.crossOver(s, catalog, all);
        expect(next, isNotEmpty, reason: s.mind.name);
        expect(
          next.every(
            (x) =>
                x.work.world.realm ==
                (s.mind.isDirector ? Realm.read : Realm.screen),
          ),
          isTrue,
          reason: s.mind.name,
        );
      }
    });

    test('a true adaptation comes before a similar title', () {
      final next = Minds.crossOver(shelf('Gillian Flynn'), catalog, all);
      expect(next.first.work.id, 'gone-girl-2014');
      expect(next.first.sameStory, isTrue);
    });
  });
}

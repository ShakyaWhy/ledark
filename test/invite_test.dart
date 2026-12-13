import 'package:flutter_test/flutter_test.dart';
import 'package:ledark/core/invite.dart';

void main() {
  group('invite links', () {
    test('the link we share gives its code back', () {
      expect(Invite.codeIn(Invite.link('ABC234')), 'ABC234');
      expect(Invite.codeIn(Invite.message('ABC234')), 'ABC234');
    });

    test('the app link from the invite page works, in any case', () {
      expect(Invite.codeIn('ledark://night?c=abc234'), 'ABC234');
    });

    test('other text, sites and bad codes are ignored', () {
      for (final t in [
        null,
        '',
        'ABC234',
        'https://example.com/ledark/n/?c=ABC234',
        'https://shakyawhy.github.io/other/?c=ABC234',
        'ledark://other?c=ABC234',
        'ledark://night',
        'ledark://night?c=ABC23',
        'ledark://night?c=ABC2340',
        'ledark://night?c=%zz',
        "ledark://night?c=';drop",
      ]) {
        expect(Invite.codeIn(t), isNull, reason: '$t');
      }
    });
  });
}

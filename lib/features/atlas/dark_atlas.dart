import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/taste.dart';
import '../../core/theme.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';

/// Dark stories by where they come from (TMDB origin country, AniList
/// country of origin, Wikidata for books). A country gets a stamp once you've
/// seen or loved something from it.
class DarkAtlasScreen extends StatelessWidget {
  const DarkAtlasScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const DarkAtlasScreen()));

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final byCountry = atlasOf(s);
    final codes = byCountry.keys.toList()
      ..sort((a, b) {
        final c = byCountry[b]!.length.compareTo(byCountry[a]!.length);
        return c != 0 ? c : countryName(a).compareTo(countryName(b));
      });
    final stamped = [
      for (final c in codes)
        if (stampedBy(s, byCountry[c]!) != null) c,
    ];
    final faces = _faces(codes, byCountry);
    return Scaffold(
      appBar: AppBar(title: const Text('Dark Atlas')),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'Every country does darkness its own way. Pick one and go.',
                      style: TextStyle(color: Palette.muted, height: 1.4),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _Passport(stamped, codes.length),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                // Taller with larger text, so names never overflow.
                mainAxisExtent: 90 + MediaQuery.textScalerOf(context).scale(48),
              ),
              itemCount: codes.length,
              itemBuilder: (context, i) {
                final c = codes[i];
                return _CountryTile(
                  code: c,
                  works: byCountry[c]!,
                  face: faces[c],
                  stamped: stamped.contains(c),
                  onTap: () => CountryScreen.open(context, c),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// One poster per country: its best rated with artwork. Co-productions count
  /// for several countries, so a poster already used is skipped.
  static Map<String, Work> _faces(
    List<String> codes,
    Map<String, List<Work>> byCountry,
  ) {
    final used = <String>{};
    final out = <String, Work>{};
    // Smallest first: they have the fewest to choose from.
    for (final c in codes.reversed) {
      final withArt =
          byCountry[c]!.where((w) => w.details?.poster != null).toList()
            ..sort((a, b) => b.score10.compareTo(a.score10));
      final w =
          withArt.where((w) => !used.contains(w.id)).firstOrNull ??
          withArt.firstOrNull;
      if (w == null) continue;
      used.add(w.id);
      out[c] = w;
    }
    return out;
  }
}

/// The title that earned a country its stamp: the first one seen or loved.
Work? stampedBy(AppState s, List<Work> works) {
  final ids = {for (final w in works) w.id: w};
  for (final e in s.reactions.entries) {
    if (e.value == Reaction.nope) continue;
    if (ids[e.key] case final w?) return w;
  }
  return null;
}

/// Country code -> visible titles from there.
Map<String, List<Work>> atlasOf(AppState s) {
  final out = <String, List<Work>>{};
  for (final w in s.catalog.works) {
    if (!s.visible(w)) continue;
    for (final c in w.originCountries) {
      (out[c] ??= []).add(w);
    }
  }
  return out;
}

/// The page your stamps collect on.
class _Passport extends StatelessWidget {
  const _Passport(this.stamped, this.total);
  final List<String> stamped;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Your passport',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
              ),
              Text(
                '${stamped.length} of $total countries',
                style: const TextStyle(color: Palette.muted, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (stamped.isEmpty)
            Row(
              children: [
                const _BlankStamp(),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text(
                    'No stamps yet. Mark any title “Seen it” or “Loved it” '
                    'and its country lands here.',
                    style: TextStyle(color: Palette.muted, height: 1.35),
                  ),
                ),
              ],
            )
          else ...[
            Semantics(
              label: 'Stamped: ${stamped.map(countryName).join(', ')}',
              excludeSemantics: true,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final c in stamped) PassportStamp(c, size: 70)],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Mark a title “Seen it” or “Loved it” to stamp its country.',
              style: TextStyle(color: Palette.faint, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }
}

class _BlankStamp extends StatelessWidget {
  const _BlankStamp();

  @override
  Widget build(BuildContext context) => Container(
    width: 62,
    height: 62,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: Palette.line, width: 2),
    ),
    child: const Icon(Icons.public_rounded, color: Palette.faint),
  );
}

/// An inked entry stamp. Shape, ink and tilt depend on the country, so a page
/// of them looks collected and each country always gets the same one.
class PassportStamp extends StatelessWidget {
  const PassportStamp(this.code, {super.key, this.size = 64});
  final String code;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _StampPainter(code)),
  );
}

class _StampPainter extends CustomPainter {
  const _StampPainter(this.code);
  final String code;

  // Inks that stay readable on the dark surface and over a dimmed poster.
  static const _inks = [
    Color(0xFFF0626B),
    Color(0xFF6FB7E8),
    Color(0xFF5CCB9A),
    Color(0xFFB79BFF),
    Color(0xFFF4A259),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final seed = code.codeUnits.fold(7, (a, c) => a * 31 + c);
    final rnd = Random(seed);
    // Weights picked to spread the inks evenly over the countries we have.
    final ink =
        _inks[(code.codeUnitAt(0) * 1 + code.codeUnitAt(1) * 4) % _inks.length];
    final name = countryName(code).toUpperCase();
    final round = seed % 3 != 0;
    // Everything below is laid out on a 100 x 100 stamp.
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / 100)
      ..rotate((rnd.nextDouble() - 0.5) * 0.5)
      ..saveLayer(const Rect.fromLTRB(-60, -60, 60, 60), Paint());

    Paint line(double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = ink;
    if (round) {
      canvas
        ..drawCircle(Offset.zero, 46, line(3.5))
        ..drawCircle(Offset.zero, 29, line(1.6));
      _arc(canvas, name, ink, top: true);
      _arc(canvas, 'LEDARK', ink, top: false);
      _text(canvas, code, 27, ink, Offset.zero, 46);
    } else {
      RRect box(double w, double h, double r) => RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        Radius.circular(r),
      );
      canvas
        ..drawRRect(box(94, 68, 10), line(3.5))
        ..drawRRect(box(84, 58, 6), line(1.6));
      _text(canvas, name, 11, ink, const Offset(0, -19), 76);
      _text(canvas, code, 28, ink, const Offset(0, 1), 60);
      _text(canvas, 'LEDARK', 9, ink, const Offset(0, 21), 70);
    }

    // Worn ink: small gaps where the rubber didn't touch the page.
    final gap = Paint()..blendMode = BlendMode.dstOut;
    for (var i = 0; i < 26; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * 100 - 50, rnd.nextDouble() * 100 - 50),
        0.4 + rnd.nextDouble() * 0.8,
        gap,
      );
    }
    canvas
      ..restore()
      ..restore();
  }

  static TextPainter _layout(String s, double fontSize, Color ink) =>
      TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            color: ink,
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  /// Centred text, narrowed to fit [maxWidth].
  static void _text(
    Canvas canvas,
    String s,
    double fontSize,
    Color ink,
    Offset at,
    double maxWidth,
  ) {
    final t = _layout(s, fontSize, ink);
    final k = min(1.0, maxWidth / t.width);
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(k);
    t.paint(canvas, Offset(-t.width / 2, -t.height / 2));
    canvas.restore();
    t.dispose();
  }

  /// Text set around the ring, over the top or under the foot.
  static void _arc(Canvas canvas, String s, Color ink, {required bool top}) {
    const radius = 37.5, gap = 1.2;
    var fontSize = top ? 10.5 : 8.5;
    List<TextPainter> letters() => [
      for (final c in s.split('')) _layout(c, fontSize, ink),
    ];
    double sweep(List<TextPainter> ls) =>
        ls.fold(0.0, (a, l) => a + l.width + gap) / radius;
    var ls = letters();
    final room = top ? pi * 1.15 : pi * 0.6;
    if (sweep(ls) > room) {
      fontSize *= room / sweep(ls);
      for (final l in ls) {
        l.dispose();
      }
      ls = letters();
    }
    final dir = top ? 1.0 : -1.0;
    var a = -dir * sweep(ls) / 2;
    for (final l in ls) {
      final half = (l.width + gap) / radius / 2;
      a += dir * half;
      canvas
        ..save()
        ..rotate(a)
        ..translate(0, -dir * radius);
      l.paint(canvas, Offset(-l.width / 2, -l.height / 2));
      canvas.restore();
      a += dir * half;
      l.dispose();
    }
  }

  @override
  bool shouldRepaint(_StampPainter old) => old.code != code;
}

class _CountryTile extends StatelessWidget {
  const _CountryTile({
    required this.code,
    required this.works,
    required this.face,
    required this.stamped,
    required this.onTap,
  });
  final String code;
  final List<Work> works;
  final Work? face;
  final bool stamped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final watch = works.where((w) => w.world == World.tv).length;
    final read = works.length - watch;
    final roomy = MediaQuery.textScalerOf(context).scale(10) <= 12;
    final counts = [
      if (watch > 0) '$watch to watch',
      if (read > 0) '$read to read',
    ].join(' · ');
    return Semantics(
      button: true,
      label: '${countryName(code)}, $counts${stamped ? ', stamped' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Palette.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Palette.line),
        ),
        child: InkWell(
          onTap: onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (face?.details?.poster case final art?)
                Image.network(
                  art,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.5),
                  cacheWidth: 500,
                  // Dimmed, so the flag, name and stamp stay in front.
                  color: const Color(0x40000000),
                  colorBlendMode: BlendMode.srcATop,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x40000000), Color(0xF007060A)],
                    stops: [0.1, 0.9],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(flagOf(code), style: const TextStyle(fontSize: 26)),
                    const Spacer(),
                    Text(
                      countryName(code),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      // The split needs more width than large text leaves.
                      roomy || watch == 0 || read == 0
                          ? counts
                          : '${works.length} titles',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFC9C3CF),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (stamped) ...[
                // Darkens bright posters under the ink.
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.55, -0.4),
                      radius: 0.8,
                      colors: [Color(0xC007060A), Color(0x0007060A)],
                      stops: [0.35, 1],
                    ),
                  ),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: PassportStamp(code, size: 72),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One country's dark side: what it's known for and everything from there.
class CountryScreen extends StatelessWidget {
  const CountryScreen(this.code, {super.key});
  final String code;

  static Future<void> open(BuildContext context, String code) {
    AppScope.read(context).visitAtlas(code);
    return Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => CountryScreen(code)));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final works = s.recommender().rank(atlasOf(s)[code] ?? const []);
    final earned = stampedBy(s, works);
    final moodCount = <Mood, int>{};
    for (final w in works) {
      for (final m in w.moods) {
        moodCount[m] = (moodCount[m] ?? 0) + 1;
      }
    }
    final known =
        (moodCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(3)
            .map((e) => '${e.key.emoji} ${e.key.label}')
            .join('   ');
    return Scaffold(
      appBar: AppBar(title: Text('${flagOf(code)}  ${countryName(code)}')),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (known.isNotEmpty) ...[
                    const Text(
                      'WHAT IT DOES BEST HERE',
                      style: TextStyle(
                        color: Palette.muted,
                        fontSize: 11,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(known, style: const TextStyle(fontSize: 15)),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    works.length == 1
                        ? '1 title.'
                        : '${works.length} titles, best for you first.',
                    style: const TextStyle(color: Palette.muted, fontSize: 13),
                  ),
                  if (earned != null) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        PassportStamp(code, size: 76),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Stamped. ${earned.title} got you in.',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 140,
                mainAxisSpacing: 12,
                crossAxisSpacing: 10,
                childAspectRatio: 2 / 3,
              ),
              itemCount: works.length,
              itemBuilder: (context, i) => PosterTile(
                works[i],
                onTap: () => openWork(context, works[i]),
                showMeta: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String flagOf(String code) {
  if (code.length != 2) return '🏳️';
  return String.fromCharCodes([
    for (final c in code.toUpperCase().codeUnits) 0x1F1E6 + c - 65,
  ]);
}

String countryName(String code) => _names[code] ?? code;

const _names = {
  'US': 'United States',
  'GB': 'United Kingdom',
  'KR': 'South Korea',
  'JP': 'Japan',
  'IN': 'India',
  'FR': 'France',
  'ES': 'Spain',
  'DE': 'Germany',
  'IT': 'Italy',
  'DK': 'Denmark',
  'SE': 'Sweden',
  'NO': 'Norway',
  'FI': 'Finland',
  'IS': 'Iceland',
  'IE': 'Ireland',
  'BE': 'Belgium',
  'NL': 'Netherlands',
  'AT': 'Austria',
  'CH': 'Switzerland',
  'PL': 'Poland',
  'CZ': 'Czechia',
  'HU': 'Hungary',
  'RO': 'Romania',
  'GR': 'Greece',
  'PT': 'Portugal',
  'RU': 'Russia',
  'UA': 'Ukraine',
  'RS': 'Serbia',
  'HR': 'Croatia',
  'TR': 'Türkiye',
  'IL': 'Israel',
  'IR': 'Iran',
  'EG': 'Egypt',
  'ZA': 'South Africa',
  'NG': 'Nigeria',
  'MX': 'Mexico',
  'AR': 'Argentina',
  'BR': 'Brazil',
  'CL': 'Chile',
  'CO': 'Colombia',
  'CA': 'Canada',
  'AU': 'Australia',
  'NZ': 'New Zealand',
  'CN': 'China',
  'HK': 'Hong Kong',
  'TW': 'Taiwan',
  'TH': 'Thailand',
  'ID': 'Indonesia',
  'PH': 'Philippines',
  'MY': 'Malaysia',
  'SG': 'Singapore',
  'VN': 'Vietnam',
  'PK': 'Pakistan',
  'BD': 'Bangladesh',
  'LK': 'Sri Lanka',
  'NP': 'Nepal',
  'AE': 'United Arab Emirates',
  'SA': 'Saudi Arabia',
  'LB': 'Lebanon',
  'JO': 'Jordan',
  'MA': 'Morocco',
  'TN': 'Tunisia',
};

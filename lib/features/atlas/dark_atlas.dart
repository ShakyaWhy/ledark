import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/taste.dart';
import '../../core/theme.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';

/// Dark stories by where they come from (TMDB origin country, AniList
/// country of origin). A country gets a stamp once you've seen or loved
/// something from it.
class DarkAtlasScreen extends StatelessWidget {
  const DarkAtlasScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const DarkAtlasScreen()));

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final byCountry = atlasOf(s);
    final codes = byCountry.keys.toList()
      ..sort((a, b) => byCountry[b]!.length.compareTo(byCountry[a]!.length));
    final stamped = {
      for (final c in codes)
        if (byCountry[c]!.any((w) => _isStamp(s.reactionTo(w)))) c,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Dark Atlas')),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Every country does darkness its own way. Pick one and go.',
                    style: TextStyle(color: Palette.muted, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  _Passport(stamped.length, codes.length),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.7,
              ),
              itemCount: codes.length,
              itemBuilder: (context, i) {
                final c = codes[i];
                return _CountryTile(
                  code: c,
                  count: byCountry[c]!.length,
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
}

bool _isStamp(Reaction? r) => r == Reaction.seen || r == Reaction.loved;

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

class _Passport extends StatelessWidget {
  const _Passport(this.stamped, this.total);
  final int stamped;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Palette.line),
      ),
      child: Row(
        children: [
          const Icon(Icons.public_rounded, color: Palette.blood, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Passport: $stamped of $total countries',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Mark something “Seen” or “Loved” to stamp its country.',
                  style: TextStyle(color: Palette.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : stamped / total,
                    minHeight: 6,
                    backgroundColor: Palette.line,
                    color: Palette.blood,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CountryTile extends StatelessWidget {
  const _CountryTile({
    required this.code,
    required this.count,
    required this.stamped,
    required this.onTap,
  });
  final String code;
  final int count;
  final bool stamped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(flagOf(code), style: const TextStyle(fontSize: 30)),
                  const Spacer(),
                  Text(
                    countryName(code),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '$count ${count == 1 ? 'title' : 'titles'}',
                    style: const TextStyle(color: Palette.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (stamped)
              Positioned(
                top: 10,
                right: 10,
                child: Transform.rotate(
                  angle: -0.25,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: Palette.blood, width: 2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'STAMPED',
                      style: TextStyle(
                        color: Palette.blood,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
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
                    '${works.length} titles, best for you first.',
                    style: const TextStyle(color: Palette.muted, fontSize: 13),
                  ),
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

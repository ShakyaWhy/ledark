import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import 'gem_deck.dart';

const _countryNames = {
  'US': '🇺🇸 United States',
  'GB': '🇬🇧 United Kingdom',
  'IN': '🇮🇳 India',
  'KR': '🇰🇷 Korea',
  'JP': '🇯🇵 Japan',
  'ES': '🇪🇸 Spain',
  'FR': '🇫🇷 France',
  'AR': '🇦🇷 Argentina',
  'MX': '🇲🇽 Mexico',
  'BR': '🇧🇷 Brazil',
  'DE': '🇩🇪 Germany',
  'IT': '🇮🇹 Italy',
  'SE': '🇸🇪 Sweden',
  'DK': '🇩🇰 Denmark',
  'CN': '🇨🇳 China',
  'HK': '🇭🇰 Hong Kong',
  'TH': '🇹🇭 Thailand',
  'AU': '🇦🇺 Australia',
  'CA': '🇨🇦 Canada',
  'RU': '🇷🇺 Russia',
  'ID': '🇮🇩 Indonesia',
  'TW': '🇹🇼 Taiwan',
};

/// What LeDark has learned about you, from your reactions only.
class TasteDnaScreen extends StatelessWidget {
  const TasteDnaScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const TasteDnaScreen()));

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final taste = s.taste;
    final t = Theme.of(context).textTheme;
    final moods = taste.top(taste.moods, n: 7);
    final tags = taste.top(taste.tags, n: 8);
    final places = taste.top(taste.origins, n: 5);
    final offMoods = taste.top(taste.moods, n: 3, positive: false);
    final offTags = taste.top(taste.tags, n: 4, positive: false);
    final maxMood = moods.isEmpty ? 1.0 : moods.first.value;

    return Scaffold(
      appBar: AppBar(title: const Text('Your dark DNA')),
      body: taste.lovedCount + taste.nopeCount < 3
          ? EmptyNote(
              icon: Icons.fingerprint_rounded,
              title: 'Still getting to know you',
              body:
                  'React to a few titles (Loved, Seen, Not for me) and your DNA appears here. '
                  'It stays on this phone.',
              action: FilledButton(
                onPressed: () => GemDeckScreen.open(context),
                child: const Text('Swipe the gem deck'),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
              children: [
                Text(
                  'From ${taste.lovedCount} loved and ${taste.nopeCount} skipped titles. Only on this phone.',
                  style: t.bodyMedium?.copyWith(color: Palette.muted),
                ),
                if (moods.isNotEmpty) ...[
                  const _Label('Moods you lean into'),
                  for (final e in moods)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 170,
                            child: Text(
                              '${e.key.emoji}  ${e.key.label}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: (e.value / maxMood).clamp(0.05, 1.0),
                                minHeight: 10,
                                backgroundColor: Palette.raised,
                                color: Palette.blood,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                if (tags.isNotEmpty) ...[
                  const _Label('Your kind of story'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in tags) _Chip(e.key.replaceAll('-', ' ')),
                    ],
                  ),
                ],
                if (places.isNotEmpty) ...[
                  const _Label('Where your favourites come from'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in places)
                        _Chip(_countryNames[e.key] ?? e.key),
                    ],
                  ),
                ],
                if (taste.intensity case final i?) ...[
                  const _Label('How intense you like it'),
                  for (final b in Bar.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 90,
                            child: Text(
                              b.label,
                              style: const TextStyle(color: Palette.muted),
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: i[b]! / 10,
                                minHeight: 10,
                                backgroundColor: Palette.raised,
                                color: Palette.level(i[b]!.round()),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 40,
                            child: Text(
                              i[b]!.toStringAsFixed(1),
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Average of what you loved, on our editorial 1–10 guide.',
                      style: TextStyle(color: Palette.faint, fontSize: 12),
                    ),
                  ),
                ],
                if (offMoods.isNotEmpty || offTags.isNotEmpty) ...[
                  const _Label('Not your thing'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final e in offMoods)
                        _Chip('${e.key.emoji} ${e.key.label}', muted: true),
                      for (final e in offTags)
                        _Chip(e.key.replaceAll('-', ' '), muted: true),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () => GemDeckScreen.open(context),
                  icon: const Icon(Icons.diamond_outlined, size: 18),
                  label: const Text('Teach it more: swipe the gem deck'),
                ),
              ],
            ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: Palette.muted),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.muted = false});
  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: muted ? Palette.surface : Palette.blood.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: muted ? Palette.line : Palette.blood.withValues(alpha: 0.6),
      ),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 13,
        color: muted ? Palette.muted : Palette.text,
        decoration: muted ? TextDecoration.lineThrough : null,
      ),
    ),
  );
}

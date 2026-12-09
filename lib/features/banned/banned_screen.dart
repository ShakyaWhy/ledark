import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/links.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/poster.dart';
import '../atlas/dark_atlas.dart' show flagOf;
import '../detail/detail_screen.dart';

/// Titles that were banned, refused or cut somewhere, from sourced lists.
class BannedScreen extends StatelessWidget {
  const BannedScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const BannedScreen()));

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final works =
        s.catalog.works
            .where((w) => w.factList('bans').isNotEmpty && s.visible(w))
            .toList()
          ..sort(
            (a, b) =>
                b.factList('bans').length.compareTo(a.factList('bans').length),
          );
    return Scaffold(
      appBar: AppBar(title: const Text('Banned Somewhere')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          const Text(
            'Once too much for a government somewhere. Every line comes from a cited list; tap it to read the source.',
            style: TextStyle(color: Palette.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          for (final w in works) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PosterTile(
                  w,
                  width: 72,
                  showMeta: false,
                  onTap: () => openWork(context, w),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        w.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '${w.format} · ${w.year}',
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      BanList(w, compact: true),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
          ],
        ],
      ),
    );
  }
}

/// The ban entries for [work], each linking to its source.
class BanList extends StatelessWidget {
  const BanList(this.work, {super.key, this.compact = false});
  final Work work;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bans = work.factList('bans');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in compact ? bans.take(4) : bans)
          InkWell(
            onTap: () => openUrl(b['src'] as String),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 26,
                    child: Text(
                      b['c'] is String ? flagOf(b['c'] as String) : '🌐',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${b['where']}: ${b['what']}'
                          '${b['when'] != null && !RegExp(r'\d').hasMatch('${b['what']}') ? ' (${b['when']})' : ''}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                        if (!compact)
                          Text(
                            '“${b['quote']}”  Wikipedia ↗',
                            style: const TextStyle(
                              color: Palette.faint,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (compact && bans.length > 4)
          Text(
            '+ ${bans.length - 4} more',
            style: const TextStyle(color: Palette.muted, fontSize: 12.5),
          ),
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/minds.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';

/// Dark Minds at Work: the directors and writers behind the darkness.
class MindsScreen extends StatefulWidget {
  const MindsScreen({super.key});

  @override
  State<MindsScreen> createState() => _MindsScreenState();
}

class _MindsScreenState extends State<MindsScreen> {
  String _show = 'all';

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final shelves = [
      for (final m in Minds.instance.shelves(s.catalog, s.visible))
        if (_show == 'all' || (_show == 'directors') == m.mind.isDirector) m,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Dark Minds at Work')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const Text(
            'The directors and writers behind the darkest titles here. '
            'Where to start, and how far they go.',
            style: TextStyle(color: Palette.muted, height: 1.4),
          ),
          const SizedBox(height: 14),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'all', label: Text('All')),
              ButtonSegment(value: 'directors', label: Text('Directors')),
              ButtonSegment(value: 'writers', label: Text('Writers')),
            ],
            selected: {_show},
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: Palette.blood.withValues(alpha: 0.2),
              selectedForegroundColor: Palette.text,
              side: const BorderSide(color: Palette.line),
              textStyle: const TextStyle(fontWeight: FontWeight.w700),
            ),
            onSelectionChanged: (v) => setState(() => _show = v.first),
          ),
          const SizedBox(height: 16),
          if (shelves.isEmpty)
            const EmptyNote(
              icon: Icons.shield_outlined,
              title: 'Nobody within your limits',
              body: 'Your comfort limits hide all of their titles. You can change them in Settings.',
            ),
          for (final m in shelves) ...[
            _MindCard(m),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _MindCard extends StatelessWidget {
  const _MindCard(this.shelf);
  final MindShelf shelf;

  @override
  Widget build(BuildContext context) {
    final m = shelf.mind;
    final n = shelf.works.length;
    return Material(
      color: Palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Palette.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => MindScreen.open(context, m.name),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      m.role.label.toUpperCase(),
                      style: Theme.of(context).textTheme.labelSmall
                          ?.copyWith(color: Palette.blood),
                    ),
                    const SizedBox(height: 4),
                    Text(m.name, style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      m.line,
                      style: const TextStyle(
                        color: Palette.muted,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '$n ${n == 1 ? 'title' : 'titles'}',
                      style: const TextStyle(
                        color: Palette.faint,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _Fan(shelf.works),
            ],
          ),
        ),
      ),
    );
  }
}

/// Up to three covers, overlapped like a hand of cards.
class _Fan extends StatelessWidget {
  const _Fan(this.works);
  final List<Work> works;

  @override
  Widget build(BuildContext context) {
    final show = works.take(3).toList();
    return ExcludeSemantics(
      child: SizedBox(
        width: 62.0 + 22 * (show.length - 1),
        height: 93,
        child: Stack(
          children: [
            for (final (i, w) in show.indexed)
              Positioned(
                left: 22.0 * i,
                child: SizedBox(
                  width: 62,
                  height: 93,
                  child: Poster(w, showMeta: false),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One director or writer: the way in, the deep end, and what to pick up next.
class MindScreen extends StatelessWidget {
  const MindScreen(this.name, {super.key});
  final String name;

  static Future<void> open(BuildContext context, String name) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => MindScreen(name)));

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final shelf = Minds.instance
        .shelves(s.catalog, s.visible)
        .where((m) => m.mind.name == name)
        .firstOrNull;
    if (shelf == null) {
      return Scaffold(
        appBar: AppBar(title: Text(name)),
        body: const Center(
          child: EmptyNote(
            icon: Icons.shield_outlined,
            title: 'Nothing within your limits',
            body: 'Your comfort limits hide all of their titles.',
          ),
        ),
      );
    }
    final t = Theme.of(context).textTheme;
    final m = shelf.mind;
    final start = shelf.startHere, darkest = shelf.darkest;
    final next = Minds.crossOver(shelf, s.catalog, s.visible);
    final total = s.catalog.works
        .where((w) => Minds.creditedIn(w.by).contains(m.name.toLowerCase()))
        .length;
    final hidden = total - shelf.works.length;

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.role.label.toUpperCase(),
                  style: t.labelSmall?.copyWith(color: Palette.blood),
                ),
                const SizedBox(height: 6),
                Text(m.name, style: t.displaySmall),
                const SizedBox(height: 10),
                Text(
                  m.line,
                  style: t.bodyLarge?.copyWith(
                    color: Palette.muted,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (start.id != darkest.id) ...[
            const SectionLabel('The way in'),
            _Row(start, note: 'Start here: the gentlest of these'),
            const SectionLabel('The deep end'),
            _Row(darkest, note: 'The most intense of these', bars: true),
          ],
          SectionLabel(
            start.id == darkest.id ? 'Their work' : 'All their titles here',
          ),
          for (final w in shelf.works) _Row(w),
          if (hidden > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                '$hidden more hidden by your comfort limits',
                style: const TextStyle(color: Palette.faint, fontSize: 13),
              ),
            ),
          if (next.isNotEmpty) ...[
            SectionLabel(
              m.isDirector ? 'Same darkness, on the page' : 'Now watch',
            ),
            for (final x in next)
              _Row(
                x.work,
                note: !x.sameStory
                    ? null
                    : m.isDirector
                    ? 'The original story'
                    : 'Made from their story',
              ),
            if (next.any((x) => !x.sameStory))
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                  'Picked by LeDark for a similar mood and themes.',
                  style: TextStyle(color: Palette.faint, fontSize: 12),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.work, {this.note, this.bars = false});
  final Work work;
  final String? note;
  final bool bars;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => openWork(context, work),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 64,
              height: 96,
              child: Poster(work, showMeta: false),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (note != null) ...[
                    Text(
                      note!,
                      style: const TextStyle(
                        color: Palette.blood,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    work.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    '${work.format} · ${work.year}',
                    style: const TextStyle(color: Palette.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    work.vibe,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(height: 1.35, fontSize: 13.5),
                  ),
                  if (bars) ...[const SizedBox(height: 8), MaturityBars(work)],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

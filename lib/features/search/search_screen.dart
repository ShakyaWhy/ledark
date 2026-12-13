import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/misses.dart';
import '../../core/query.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _q = TextEditingController();
  final _misses = MissReporter();
  Timer? _missTimer;

  @override
  void dispose() {
    _missTimer?.cancel();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final query = Query.parse(_q.text);
    final results = query.run(
      s.catalog.works.where(s.visible),
      gemsFirst: s.gemsFirst,
    );
    // Nothing found and you've stopped typing: tell us what to add (words only).
    _missTimer?.cancel();
    if (results.isEmpty && s.shareMisses && _q.text.trim().length >= 3) {
      final text = _q.text;
      _missTimer = Timer(
        const Duration(seconds: 2),
        () => _misses.report(text),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _q,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Try “raunchy dark comedies” or “korean revenge”',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: Palette.muted,
                ),
                suffixIcon: _q.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(_q.clear),
                      ),
              ),
            ),
          ),
          Expanded(
            child: _q.text.trim().isEmpty
                ? const _Suggestions()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (query.understood.isNotEmpty)
                        _Understood(query.understood, results.length),
                      Expanded(
                        child: results.isEmpty
                            ? EmptyNote(
                                icon: Icons.search_off_rounded,
                                title: 'No match for “${_q.text.trim()}”',
                                body:
                                    s.hideMature ||
                                        s.comfort.values.any((v) => v < 10)
                                    ? 'Your comfort limits or “Hide mature content” may be hiding matches.'
                                    : 'Try fewer words, or a mood like “dark comedy” or “slasher”.',
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  4,
                                  16,
                                  24,
                                ),
                                itemCount: results.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, i) => WorkRow(results[i]),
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

class _Suggestions extends StatelessWidget {
  const _Suggestions();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListView(
      children: [
        const SectionLabel('Search by mood'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [
              for (final m in s.catalog.activeMoods)
                MoodChip(
                  m,
                  dense: true,
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => _MoodSheet(m),
                  ),
                ),
            ],
          ),
        ),
        const SectionLabel('Highest rated'),
        for (final w
            in (s.catalog.works.where(s.visible).toList()
                  ..sort((a, b) => b.score10.compareTo(a.score10)))
                .take(6))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: WorkRow(w),
          ),
      ],
    );
  }
}

class _MoodSheet extends StatelessWidget {
  const _MoodSheet(this.mood);
  final Mood mood;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final works = s.catalog.works
        .where((w) => s.visible(w) && w.moods.contains(mood))
        .toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (_, ctrl) => ListView(
        controller: ctrl,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            '${mood.emoji}  ${mood.label}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
          for (final w in works)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: WorkRow(w),
            ),
        ],
      ),
    );
  }
}

/// A list row: small poster, title, world, vibe.
class WorkRow extends StatelessWidget {
  const WorkRow(this.work, {super.key, this.trailing});
  final Work work;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => openWork(context, work),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: Poster(work, showMeta: false),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${work.world.label.toUpperCase()} · ${work.year}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      color: work.world.color,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    work.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    work.vibe,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Palette.muted,
                      fontSize: 13,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ?? RatingBadge(work),
          ],
        ),
      ),
    );
  }
}

/// "Searching for: Dark comedy · Raunchy · Movies — 14 titles"
class _Understood extends StatelessWidget {
  const _Understood(this.labels, this.count);
  final List<String> labels;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final l in labels)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Palette.blood.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Palette.blood.withValues(alpha: 0.6)),
              ),
              child: Text(
                l,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          Text(
            '  $count ${count == 1 ? 'title' : 'titles'}',
            style: const TextStyle(color: Palette.muted, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

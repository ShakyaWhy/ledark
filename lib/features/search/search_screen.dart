import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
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

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final results = s.catalog.search(_q.text, s.visible);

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
                hintText: 'Titles, creators, moods…',
                prefixIcon: const Icon(Icons.search_rounded, color: Palette.muted),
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
                : results.isEmpty
                    ? EmptyNote(
                        icon: Icons.search_off_rounded,
                        title: 'No match for “${_q.text.trim()}”',
                        body: 'The catalogue is small for now: 50 hand-picked titles. More every week.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => WorkRow(results[i]),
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
              for (final m in Mood.values)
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
        for (final w in (s.catalog.works.where(s.visible).toList()..sort((a, b) => b.score10.compareTo(a.score10))).take(6))
          Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: WorkRow(w)),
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
    final works = s.catalog.works.where((w) => s.visible(w) && w.moods.contains(mood)).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (_, ctrl) => ListView(
        controller: ctrl,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text('${mood.emoji}  ${mood.label}', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          for (final w in works) Padding(padding: const EdgeInsets.only(bottom: 10), child: WorkRow(w)),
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
            SizedBox(width: 64, child: AspectRatio(aspectRatio: 2 / 3, child: Poster(work, showMeta: false))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${work.world.label.toUpperCase()} · ${work.year}',
                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 1, color: work.world.color),
                  ),
                  const SizedBox(height: 3),
                  Text(work.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 3),
                  Text(work.vibe, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Palette.muted, fontSize: 13, height: 1.3)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing ?? HeatPill(work),
          ],
        ),
      ),
    );
  }
}

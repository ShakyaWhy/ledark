import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';

class BrowseScreen extends StatelessWidget {
  const BrowseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: World.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Four worlds'),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: Palette.blood,
            labelColor: Palette.text,
            unselectedLabelColor: Palette.muted,
            dividerColor: Palette.line,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800),
            tabs: [
              for (final w in World.values)
                Tab(
                  child: Row(
                    children: [
                      Icon(w.icon, size: 18, color: w.color),
                      const SizedBox(width: 8),
                      Text(w.label),
                    ],
                  ),
                ),
            ],
          ),
        ),
        body: TabBarView(
          children: [for (final w in World.values) _WorldTab(w)],
        ),
      ),
    );
  }
}

class _WorldTab extends StatefulWidget {
  const _WorldTab(this.world);
  final World world;

  @override
  State<_WorldTab> createState() => _WorldTabState();
}

class _WorldTabState extends State<_WorldTab>
    with AutomaticKeepAliveClientMixin {
  Mood? _mood;

  /// TV & Movies only: null = all, 'Series' or 'Movie'.
  String? _format;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = AppScope.of(context);
    final works = s.worksIn(widget.world, mood: _mood, format: _format);
    final hidden = s.catalog.works
        .where((w) => w.world == widget.world && !s.visible(w))
        .length;

    return CustomScrollView(
      slivers: [
        if (widget.world == World.tv)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'Series', label: Text('Series')),
                  ButtonSegment(value: 'Movie', label: Text('Movies')),
                ],
                selected: {_format ?? 'all'},
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: Palette.blood.withValues(alpha: 0.2),
                  selectedForegroundColor: Palette.text,
                  side: const BorderSide(color: Palette.line),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onSelectionChanged: (v) =>
                    setState(() => _format = v.first == 'all' ? null : v.first),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              itemCount: Mood.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final m = Mood.values[i];
                return MoodChip(
                  m,
                  dense: true,
                  selected: _mood == m,
                  onTap: () => setState(() => _mood = _mood == m ? null : m),
                );
              },
            ),
          ),
        ),
        if (works.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyNote(
              icon: Icons.filter_alt_off_outlined,
              title: 'Nothing here',
              body: _mood == null
                  ? 'Your comfort limits hide every ${widget.world.label.toLowerCase()} title.'
                  : 'No ${widget.world.label.toLowerCase()} matches ${_mood!.label} within your limits.',
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 160,
                mainAxisSpacing: 14,
                crossAxisSpacing: 12,
                childAspectRatio: 2 / 3,
              ),
              itemCount: works.length,
              itemBuilder: (_, i) => PosterTile(
                works[i],
                onTap: () => openWork(context, works[i]),
              ),
            ),
          ),
        if (hidden > 0)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    size: 16,
                    color: Palette.faint,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$hidden hidden by your comfort limits',
                      style: const TextStyle(
                        color: Palette.faint,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }
}

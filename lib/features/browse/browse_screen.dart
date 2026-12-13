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
      length: Realm.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Discover'),
          bottom: TabBar(
            indicatorColor: Palette.blood,
            labelColor: Palette.text,
            unselectedLabelColor: Palette.muted,
            dividerColor: Palette.line,
            labelStyle: const TextStyle(fontWeight: FontWeight.w800),
            tabs: [
              for (final r in Realm.values)
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(r.icon, size: 18, color: r.color),
                      const SizedBox(width: 8),
                      Text(r.label),
                      const SizedBox(width: 6),
                      Text(
                        r.subtitle,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Palette.faint,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        body: TabBarView(
          children: [for (final r in Realm.values) _RealmTab(r)],
        ),
      ),
    );
  }
}

class _RealmTab extends StatefulWidget {
  const _RealmTab(this.realm);
  final Realm realm;

  @override
  State<_RealmTab> createState() => _RealmTabState();
}

class _RealmTabState extends State<_RealmTab>
    with AutomaticKeepAliveClientMixin {
  Mood? _mood;

  /// Screen: 'Series' or 'Movie'. Read: 'book' or 'manga'. Null = all.
  String? _format;

  List<(String, String)> get _segments => widget.realm == Realm.screen
      ? const [('all', 'All'), ('Series', 'Series'), ('Movie', 'Movies')]
      : const [('all', 'All'), ('book', 'Books'), ('manga', 'Manga')];

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = AppScope.of(context);
    final screen = widget.realm == Realm.screen;
    final worlds = screen
        ? const [World.tv]
        : [
            for (final w in widget.realm.worlds)
              if (_format == null || _format == w.id) w,
          ];
    final works = s.worksInAll(
      worlds,
      mood: _mood,
      format: screen ? _format : null,
    );
    final hidden = s.catalog.works
        .where((w) => w.world.realm == widget.realm && !s.visible(w))
        .length;
    final noun = screen ? 'title' : 'read';

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SegmentedButton<String>(
              segments: [
                for (final (v, l) in _segments)
                  ButtonSegment(value: v, label: Text(l)),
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
              itemCount: s.catalog.activeMoods.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final m = s.catalog.activeMoods[i];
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
                  ? 'Your comfort limits hide every $noun here.'
                  : 'No $noun matches ${_mood!.label} within your limits.',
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

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final picks = s.tonight;
    final moodLine = s.moods.isEmpty
        ? 'anything dark'
        : s.moods.map((m) => m.label).join(' + ');

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
                child: Row(
                  children: [
                    const Wordmark(),
                    const Spacer(),
                    _CountryButton(s.country),
                    IconButton(
                      tooltip: 'Settings',
                      icon: const Icon(Icons.tune_rounded),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Tonight.', style: t.displaySmall),
                    const SizedBox(height: 8),
                    Text(
                      s.gemsFirst
                          ? 'One watch, two reads and one play for $moodLine. Hidden gems first.'
                          : 'One watch, two reads and one play for $moodLine.',
                      style: t.bodyLarge?.copyWith(color: Palette.muted),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  itemCount: Mood.values.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final m = Mood.values[i];
                    return MoodChip(
                      m,
                      dense: true,
                      selected: s.moods.contains(m),
                      onTap: () => s.toggleMood(m),
                    );
                  },
                ),
              ),
            ),
            if (picks.isEmpty)
              SliverToBoxAdapter(
                child: EmptyNote(
                  icon: Icons.visibility_off_outlined,
                  title: 'Everything is filtered out',
                  body:
                      'Your comfort limits or “Hide mature content” leave nothing to show. '
                      'Loosen them in Settings.',
                  action: OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen(),
                      ),
                    ),
                    child: const Text('Open Settings'),
                  ),
                ),
              )
            else ...[
              // Rows sized by their content, not a fixed-ratio grid, so long
              // titles and large system fonts never overflow.
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                sliver: SliverList.list(
                  children: [
                    for (final pair in [
                      [World.tv, World.manga],
                      [World.book, World.game],
                    ]) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (i, w) in pair.indexed) ...[
                            if (i > 0) const SizedBox(width: 14),
                            Expanded(
                              child: picks[w] != null
                                  ? _PickCard(picks[w]!)
                                  : _MissingPick(w),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                  child: OutlinedButton.icon(
                    onPressed: s.shuffle,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                    icon: const Icon(Icons.shuffle_rounded, size: 20),
                    label: const Text(
                      'Shuffle tonight',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: _GemsRow()),
              if (picks[World.tv] case final anchor?)
                SliverToBoxAdapter(child: _Chain(anchor)),
              for (final m in s.moods) ...[
                SliverToBoxAdapter(
                  child: SectionLabel('${m.emoji}  ${m.label} — all worlds'),
                ),
                SliverToBoxAdapter(child: _MoodRow(m)),
              ],
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }
}

class _CountryButton extends StatelessWidget {
  const _CountryButton(this.country);
  final Country country;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) {
          final s = AppScope.of(ctx);
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final c in Country.values)
                  ListTile(
                    leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                    title: Text(c.label),
                    trailing: s.country == c
                        ? const Icon(Icons.check_rounded, color: Palette.blood)
                        : null,
                    onTap: () {
                      s.setCountry(c);
                      Navigator.pop(ctx);
                    },
                  ),
              ],
            ),
          );
        },
      ),
      child: Semantics(
        label: 'Country: ${country.label}. Change',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(country.flag, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 4),
            Text(
              country.code,
              style: const TextStyle(
                color: Palette.text,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Icon(
              Icons.expand_more_rounded,
              size: 18,
              color: Palette.muted,
            ),
          ],
        ),
      ),
    );
  }
}

/// One of the four picks: poster, title, heat and where to get it.
class _PickCard extends StatelessWidget {
  const _PickCard(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final offers = work.offersIn(s.country);
    final mine = offers
        .where((o) => s.services.contains(o.provider))
        .firstOrNull;
    final where = offers.isEmpty
        ? 'Not in ${s.country.label}'
        : 'on ${(mine ?? offers.first).provider}${mine != null ? ' ✓' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          work.world.verb.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: work.world.color),
        ),
        const SizedBox(height: 8),
        PosterTile(work, onTap: () => openWork(context, work)),
        const SizedBox(height: 10),
        Text(
          work.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            RatingBadge(work),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                where,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: offers.isEmpty ? Palette.faint : Palette.muted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MissingPick extends StatelessWidget {
  const _MissingPick(this.world);
  final World world;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 2 / 3,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Palette.line),
        ),
        padding: const EdgeInsets.all(14),
        alignment: Alignment.center,
        child: Text(
          'No ${world.label.toLowerCase()} fits your limits right now.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Palette.faint, fontSize: 13),
        ),
      ),
    );
  }
}

/// "Liked X? Then…" — the cross-media chain from tonight's TV pick.
class _Chain extends StatelessWidget {
  const _Chain(this.anchor);
  final Work anchor;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final chain = s.catalog
        .crossovers(anchor, s.visible)
        .where((w) => w.world != anchor.world)
        .take(4)
        .toList();
    if (chain.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel('Cross over from ${anchor.title}'),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: chain.length,
            separatorBuilder: (_, _) => const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: Palette.faint,
                  size: 18,
                ),
              ),
            ),
            itemBuilder: (_, i) => ChainLink(chain[i]),
          ),
        ),
      ],
    );
  }
}

class ChainLink extends StatelessWidget {
  const ChainLink(this.work, {super.key});
  final Work work;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => openWork(context, work),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Palette.line),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 60,
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: Poster(work, showMeta: false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${work.world.verb.toUpperCase()} · ${work.world.label.toUpperCase()}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      color: work.world.color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    work.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${work.year}',
                    style: const TextStyle(color: Palette.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoodRow extends StatelessWidget {
  const _MoodRow(this.mood);
  final Mood mood;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final works =
        s.catalog.works
            .where((w) => s.visible(w) && w.moods.contains(mood))
            .toList()
          ..sort((a, b) => b.rating.compareTo(a.rating));
    // Interleave worlds so the row reads TV, manga, book, game, TV, ...
    final byWorld = {
      for (final w in World.values)
        w: works.where((x) => x.world == w).toList(),
    };
    final mixed = <Work>[];
    for (var i = 0; mixed.length < works.length; i++) {
      for (final w in World.values) {
        if (i < byWorld[w]!.length) mixed.add(byWorld[w]![i]);
      }
    }
    return SizedBox(
      height: 190,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: mixed.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => PosterTile(
          mixed[i],
          width: 126,
          onTap: () => openWork(context, mixed[i]),
        ),
      ),
    );
  }
}

/// Little-known, highly rated titles across all worlds.
class _GemsRow extends StatelessWidget {
  const _GemsRow();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final gems = s.catalog.gems(s.visible).take(15).toList();
    if (gems.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('◆  Hidden gems — rated high, seen by few'),
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: gems.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => PosterTile(
              gems[i],
              width: 126,
              onTap: () => openWork(context, gems[i]),
            ),
          ),
        ),
      ],
    );
  }
}

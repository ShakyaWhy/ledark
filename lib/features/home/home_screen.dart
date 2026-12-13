import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';
import '../settings/settings_screen.dart';
import 'trailer_bouquet.dart';
import '../tonight/check_in.dart';
import '../atlas/dark_atlas.dart';
import '../banned/banned_screen.dart';
import '../deck/gem_deck.dart';
import '../descent/descent_screen.dart';
import '../duo/duo_screen.dart';

import '../tonight/reveal_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final picks = s.tonight;
    // One read per night: a book or a manga, alternating as you shuffle.
    final readOrder = s.shuffleSeed.isEven
        ? [World.book, World.manga]
        : [World.manga, World.book];
    final readPick = picks[readOrder[0]] ?? picks[readOrder[1]];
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
                          ? 'One to watch, one to read, for $moodLine. Hidden gems first.'
                          : 'One to watch, one to read, for $moodLine.',
                      style: t.bodyLarge?.copyWith(color: Palette.muted),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: _CheckInCard()),
            // The heart of LeDark: little-known, highly rated titles, ranked for you.
            const SliverToBoxAdapter(child: _GemsRow()),
            const SliverToBoxAdapter(child: _ExploreRow()),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  itemCount: s.catalog.activeMoods.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final m = s.catalog.activeMoods[i];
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
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: picks[World.tv] != null
                              ? _PickCard(picks[World.tv]!)
                              : const _MissingPick(World.tv),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: switch (readPick) {
                            final w? => _PickCard(w),
                            null => const _MissingPick(World.book),
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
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
              const SliverToBoxAdapter(child: TrailerBouquet()),
              const SliverToBoxAdapter(child: _WeeklyDrop()),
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
        const SizedBox(height: 8),
        WhyLine(s.why(work), maxLines: 2),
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
    // Ranked for you (mood, taste, services), not just by score; nothing you've seen.
    final gems = s
        .recommender()
        .rank(
          s.catalog.works.where(
            (w) =>
                w.isGem && s.visible(w) && s.fresh(w) && s.list[w.id] == null,
          ),
        )
        .take(15)
        .toList();
    if (gems.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 26, 20, 4),
          child: Text(
            '◆  Hidden gems',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text(
            'Rated high, seen by few. Picked for you.',
            style: TextStyle(color: Palette.muted, fontSize: 13.5),
          ),
        ),
        SizedBox(
          height: 318,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: gems.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) =>
                i == 0 ? const _DeckCta() : _GemCard(gems[i - 1]),
          ),
        ),
      ],
    );
  }
}

/// First card in the row: the way into the swipe deck.
class _DeckCta extends StatelessWidget {
  const _DeckCta();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => GemDeckScreen.open(context),
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF123A44), Color(0xFF0B0F14)],
              ),
              border: Border.all(color: GemTag.color.withValues(alpha: 0.6)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.swipe_rounded, color: GemTag.color, size: 30),
                Spacer(),
                Text(
                  'Swipe the gem deck',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Keep, skip or mark seen. It learns your taste.',
                  style: TextStyle(color: Palette.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A larger gem card: poster, title, and the real number that makes it a gem.
class _GemCard extends StatelessWidget {
  const _GemCard(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    final d = work.details;
    // Open Library counts are too sparse to quote; TMDB and AniList counts are.
    final count = d?.scoreCount != null && d!.source != 'openlibrary'
        ? '${d.score?.toStringAsFixed(1) ?? ''} by only ${_compact(d.scoreCount!)} on ${d.sourceLabel}'
        : work.world.label;
    return SizedBox(
      width: 160,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PosterTile(work, width: 160, onTap: () => openWork(context, work)),
          const SizedBox(height: 8),
          Text(
            work.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const Icon(
                Icons.star_rounded,
                size: 14,
                color: Color(0xFFF4C152),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  count,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Palette.muted, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _compact(int n) =>
      n >= 1000 ? '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}k' : '$n';
}

/// The way into tonight: check in, or see tonight's reveal again.
class _CheckInCard extends StatelessWidget {
  const _CheckInCard();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final done = s.checkedInTonight;
    final mood = s.checkInMood;
    final (line, c1, c2) = moodFeel[done ? mood! : Mood.darkAddictive]!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => done
              ? Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const RevealScreen()),
                )
              : CheckInFlow.open(context),
          child: Ink(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(colors: [c1, c2]),
              border: Border.all(color: Palette.blood.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        done
                            ? '${mood!.emoji}  TONIGHT: ${mood.label.toUpperCase()}'
                            : 'CHECK IN',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: Palette.blood),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        done ? 'Your reveal is ready' : "How's your night?",
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        done ? line : 'Two taps, one answer: what to watch, and what to read after.',
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: Palette.blood,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        done
                            ? Icons.play_arrow_rounded
                            : Icons.arrow_forward_rounded,
                        color: Colors.white,
                      ),
                    ),
                    if (done)
                      TextButton(
                        onPressed: () => CheckInFlow.open(context),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(
                          'Change',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeeklyDrop extends StatelessWidget {
  const _WeeklyDrop();

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final drop = s.weeklyDrop();
    if (drop.works.isEmpty) return const SizedBox.shrink();
    final m = drop.monday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(
          '🌑  This week in the dark · from ${m.day} ${_months[m.month - 1]}',
        ),
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: drop.works.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => PosterTile(
              drop.works[i],
              width: 126,
              onTap: () => openWork(context, drop.works[i]),
            ),
          ),
        ),
      ],
    );
  }
}

/// Ways in besides the feed: pick with someone, go deeper, go elsewhere.
class _ExploreRow extends StatelessWidget {
  const _ExploreRow();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 132,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        children: [
          _ExploreCard(
            icon: Icons.people_alt_rounded,
            title: 'Dark Night for Two',
            body: 'Swipe together. Only what you both can handle.',
            color: const Color(0xFFE5484D),
            onTap: () => DuoScreen.open(context),
          ),
          _ExploreCard(
            icon: Icons.stairs_rounded,
            title: 'The Descent',
            body: 'Ten levels, mild to extreme. How far down?',
            color: const Color(0xFF9B6BFF),
            onTap: () => DescentScreen.open(context),
          ),
          _ExploreCard(
            icon: Icons.public_rounded,
            title: 'Dark Atlas',
            body: 'Every country does darkness its own way.',
            color: const Color(0xFF3FB6C9),
            onTap: () => DarkAtlasScreen.open(context),
          ),
          _ExploreCard(
            icon: Icons.gavel_rounded,
            title: 'Banned Somewhere',
            body: 'Once too much for a government. Sourced.',
            color: const Color(0xFFF4A259),
            onTap: () => BannedScreen.open(context),
          ),
        ],
      ),
    );
  }
}

class _ExploreCard extends StatelessWidget {
  const _ExploreCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String body;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: color.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: color.withValues(alpha: 0.45)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: SizedBox(
            width: 200,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: color, size: 24),
                  const Spacer(),
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Palette.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/links.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../../widgets/reactions.dart';
import '../../widgets/trailer.dart';
import '../detail/detail_screen.dart';
import 'check_in.dart';

/// Titles that fit tonight's check-in, best first.
List<Work> revealCandidates(AppState s, {int n = 12}) {
  final length = NightLength.fromId(s.checkInTime);
  final mood = s.checkInMood;
  bool fits(Work w) => switch (length) {
    NightLength.movie => w.isMovie,
    NightLength.episode ||
    NightLength.binge => w.world == World.tv && !w.isMovie,
    NightLength.read => w.world != World.tv,
  };
  final r = s.recommender(moodsOverride: mood == null ? null : {mood});
  double extra(Work w) => switch (length) {
    // A binge wants something you can't put down.
    NightLength.binge => w.moods.contains(Mood.darkAddictive) ? 1.0 : 0,
    _ => 0,
  };
  final ranked = [
    for (final w in s.catalog.works.where(
      (w) => fits(w) && s.visible(w) && s.fresh(w),
    ))
      (w, r.score(w) + extra(w)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (w, _) in ranked.take(n)) w];
}

/// The other half of the night: watched this? read that (or the reverse).
Work? pairFor(AppState s, Work hero) {
  final otherRealm = hero.world.realm == Realm.screen
      ? Realm.read
      : Realm.screen;
  final related = hero.related.toSet();
  final r = s.recommender(moodsOverride: {...hero.moods, ?s.checkInMood});
  double bonus(Work w) =>
      (related.contains(w.id) ? 3 : 0) +
      w.tags
              .where(
                (t) => hero.tags.contains(t) && t != 'police' && t != 'romance',
              )
              .length *
          0.5;
  final ranked = [
    for (final w in s.catalog.works.where(
      (w) => w.world.realm == otherRealm && s.visible(w) && s.fresh(w),
    ))
      (w, r.score(w) + bonus(w)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return ranked.isEmpty ? null : ranked.first.$1;
}

/// One confident answer for tonight, with its pairing.
class RevealScreen extends StatefulWidget {
  const RevealScreen({super.key});

  @override
  State<RevealScreen> createState() => _RevealScreenState();
}

class _RevealScreenState extends State<RevealScreen> {
  int _index = 0;
  List<Work>? _candidates;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Freeze the list for this visit, so reacting doesn't reshuffle under you.
    _candidates ??= revealCandidates(AppScope.read(context));
  }

  void _another() {
    HapticFeedback.selectionClick();
    setState(() => _index = (_index + 1) % _candidates!.length);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final list = _candidates!;
    final mood = s.checkInMood ?? Mood.darkAddictive;
    final length = NightLength.fromId(s.checkInTime);
    final (_, c1, _) = moodFeel[mood]!;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.2),
            radius: 1.4,
            colors: [c1, Palette.bg],
          ),
        ),
        child: SafeArea(
          child: list.isEmpty
              ? EmptyNote(
                  icon: Icons.nights_stay_outlined,
                  title: 'Nothing left for this mood',
                  body: "You've seen or skipped everything that fits. Try another mood, or loosen your limits.",
                  action: OutlinedButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => const CheckInFlow(),
                      ),
                    ),
                    child: const Text('Check in again'),
                  ),
                )
              : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
                        child: Row(
                          children: [
                            const CloseButton(),
                            Expanded(
                              child: Text(
                                '${mood.emoji}  ${mood.label} · ${length.label}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Palette.muted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => Navigator.of(context)
                                  .pushReplacement(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const CheckInFlow(),
                                    ),
                                  ),
                              child: const Text('Change'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 500),
                        switchInCurve: Curves.easeOutCubic,
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0.12, 0),
                              end: Offset.zero,
                            ).animate(a),
                            child: child,
                          ),
                        ),
                        child: _Hero(
                          key: ValueKey(list[_index].id),
                          work: list[_index],
                          mood: mood,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: list.length > 1 ? _another : null,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(50),
                                ),
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 20,
                                ),
                                label: const Text(
                                  'Another one',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: () =>
                                    openWork(context, list[_index]),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(50),
                                ),
                                child: const Text('Open'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (pairFor(s, list[_index]) case final pair?)
                      SliverToBoxAdapter(
                        child: _Pair(hero: list[_index], pair: pair),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: 32)),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({super.key, required this.work, required this.mood});
  final Work work;
  final Mood mood;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final trailer = Trailer.of(work);
    final offers = work.offersIn(s.country);
    final mine = offers
        .where((o) => s.services.contains(o.provider))
        .firstOrNull;
    final where = mine ?? offers.firstOrNull;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Stagger(
            delay: 0,
            child: trailer != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: YouTubePlayer(trailer, muted: true),
                    ),
                  )
                : Center(
                    child: SizedBox(
                      height: 300,
                      child: AspectRatio(
                        aspectRatio: 2 / 3,
                        child: Poster(work, big: true),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 18),
          _Stagger(
            delay: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TONIGHT YOU ${work.world.verb.toUpperCase()}',
                  style: t.labelSmall?.copyWith(color: Palette.blood),
                ),
                const SizedBox(height: 6),
                Text(work.title, style: t.headlineMedium),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${work.format} · ${work.year} · ${work.by}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Palette.muted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    RatingBadge(work),
                    if (work.isGem) ...[
                      const SizedBox(width: 6),
                      const GemTag(small: true),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Stagger(
            delay: 300,
            child: WhyLine(s.why(work, moodsOverride: {mood})),
          ),
          const SizedBox(height: 10),
          _Stagger(
            delay: 380,
            child: Text(
              work.vibe,
              style: const TextStyle(
                fontSize: 16,
                fontStyle: FontStyle.italic,
                height: 1.4,
                color: Palette.text,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Stagger(
            delay: 460,
            child: where == null
                ? Text(
                    'Not available in ${s.country.label} right now',
                    style: const TextStyle(color: Palette.faint),
                  )
                : OutlinedButton.icon(
                    onPressed: () => openOffer(
                      where,
                      work,
                      s.country,
                      config: s.catalog.config,
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(
                      '${work.world.verb} on ${where.provider}${mine != null ? '  ✓ yours' : ''}'
                      '${where.price != null ? '  ·  ${where.price}' : ''}',
                    ),
                  ),
          ),
          const SizedBox(height: 12),
          _Stagger(delay: 540, child: ReactionBar(work, compact: true)),
        ],
      ),
    );
  }
}

/// "Then read" / "Then watch": the other half of the night.
class _Pair extends StatelessWidget {
  const _Pair({required this.hero, required this.pair});
  final Work hero;
  final Work pair;

  @override
  Widget build(BuildContext context) {
    return _Stagger(
      delay: 650,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'THEN ${pair.world.verb.toUpperCase()}',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: pair.world.color),
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => openWork(context, pair),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Palette.line),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 74,
                      child: AspectRatio(
                        aspectRatio: 2 / 3,
                        child: Poster(pair, showMeta: false),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${pair.world.label} · ${pair.year} · ${pair.by}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: pair.world.color,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            pair.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            pair.vibe,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Palette.muted,
                              fontSize: 13,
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
          ],
        ),
      ),
    );
  }
}

/// Fades and lifts its child in after [delay] ms: the reveal's rhythm.
class _Stagger extends StatelessWidget {
  const _Stagger({required this.delay, required this.child});
  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final total = 450 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/links.dart';
import '../../core/minds.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../core/warnings.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../../widgets/reactions.dart';
import '../../widgets/trailer.dart';
import '../banned/banned_screen.dart' show BanList;
import '../home/home_screen.dart' show ChainLink;
import '../minds/minds_screen.dart';

void openWork(BuildContext context, Work w) {
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => DetailScreen(w)));
}

class DetailScreen extends StatelessWidget {
  const DetailScreen(this.work, {super.key});
  final Work work;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    final w = work;
    final crossovers = s.catalog.crossovers(w, s.visible);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 420,
            pinned: true,
            stretch: true,
            backgroundColor: Palette.bg,
            leading: const _RoundBack(),
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(opacity: 0.55, child: Poster(w, showMeta: false)),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x66000000),
                          Color(0x00000000),
                          Palette.bg,
                        ],
                        stops: [0, 0.4, 1],
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, 0.35),
                    child: SizedBox(
                      width: 200,
                      child: AspectRatio(
                        aspectRatio: 2 / 3,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: w.world.color.withValues(alpha: 0.35),
                                blurRadius: 40,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Poster(w, big: true),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(w.title, style: t.headlineMedium),
                  const SizedBox(height: 6),
                  Text(
                    '${w.format} · ${w.year} · ${w.by}',
                    style: t.bodyMedium?.copyWith(color: Palette.muted),
                  ),
                  if (Minds.instance.shelfFor(w, s.catalog, s.visible)
                      case final shelf? when shelf.works.length > 1) ...[
                    const SizedBox(height: 10),
                    ActionChip(
                      avatar: const Icon(Icons.psychology_rounded, size: 18),
                      label: Text('More from ${shelf.mind.name}'),
                      onPressed: () =>
                          MindScreen.open(context, shelf.mind.name),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 18,
                        color: Color(0xFFF4C152),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        w.details?.score != null
                            ? '${w.details!.score!.toStringAsFixed(1)} / 10'
                            : w.ratingLabel,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      if (w.details?.score != null) ...[
                        const SizedBox(width: 4),
                        Text(
                          w.details!.sourceLabel,
                          style: const TextStyle(
                            color: Palette.faint,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(width: 12),
                      RatingBadge(w),
                    ],
                  ),
                  if (s.avoidedIn(w) case final hit when hit.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _AvoidBanner(hit.map((a) => a.label).join(', ')),
                  ],
                  const SizedBox(height: 12),
                  WhyLine(s.why(w)),
                  if (w.officialRatings.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Official ratings: ${[for (final c in Country.values)
                        if (w.officialRatings[c.code] case final r?) '${c.flag} $r'].join('  ·  ')}',
                      style: const TextStyle(
                        color: Palette.muted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  if (w.isGem) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const GemTag(),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            w.details?.scoreCount != null
                                ? 'Rated high, but only ${_compact(w.details!.scoreCount!)} ratings on ${w.details!.sourceLabel}.'
                                : 'Rated high, seen by few.',
                            style: const TextStyle(
                              color: Palette.muted,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  // v2 order: trailer, then where to get it, then the vibe.
                  if (Trailer.of(w) case final t?) ...[
                    const SizedBox(height: 18),
                    _InlineTrailer(t),
                  ],
                  const SizedBox(height: 12),
                  _ListButton(w),
                  const SizedBox(height: 10),
                  ReactionBar(w),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SectionLabel(
              '${w.world.verb} it in ${s.country.label}',
              trailing: Text(
                s.country.flag,
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
          SliverToBoxAdapter(child: _WhereToGet(w)),
          if (w.factList('bridge').isNotEmpty) ...[
            SliverToBoxAdapter(
              child: SectionLabel(
                w.world == World.tv
                    ? 'The story on the page'
                    : 'The story on screen',
              ),
            ),
            SliverToBoxAdapter(child: _Bridge(w)),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _VibeCard(w),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in w.moods)
                        MoodChip(m, dense: true, selected: s.moods.contains(m)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (w.details case final d?) ...[
            const SliverToBoxAdapter(child: SectionLabel('About')),
            SliverToBoxAdapter(child: _About(w, d)),
          ],
          const SliverToBoxAdapter(child: SectionLabel('LeDark content guide')),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Our editorial estimate, 1–10 per category. Not an official rating.',
                style: TextStyle(color: Palette.faint, fontSize: 12.5),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: MaturityBars(w),
            ),
          ),
          if (w.factList('bans').isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionLabel('Banned somewhere')),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: BanList(w),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SectionLabel('Trigger warnings')),
          SliverToBoxAdapter(child: _Triggers(w)),
          if (crossovers.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SectionLabel('Cross over')),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: crossovers.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => ChainLink(crossovers[i]),
                ),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 40),
              child: Text(
                'LeDark links out to official sources only. We never host video, chapters or books. '
                'Availability changes often: check the store before you pay.'
                '${_credits(w)}',
                style: t.bodySmall?.copyWith(
                  color: Palette.faint,
                  height: 1.45,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundBack extends StatelessWidget {
  const _RoundBack();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: IconButton.filled(
        style: IconButton.styleFrom(
          backgroundColor: Colors.black.withValues(alpha: 0.5),
        ),
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        tooltip: 'Back',
      ),
    );
  }
}

class _VibeCard extends StatelessWidget {
  const _VibeCard(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border(left: BorderSide(color: work.world.color, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'THE VIBE',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: Palette.muted),
              ),
              const Spacer(),
              const Icon(
                Icons.visibility_off_outlined,
                size: 13,
                color: Palette.faint,
              ),
              const SizedBox(width: 4),
              const Text(
                'No spoilers',
                style: TextStyle(fontSize: 11, color: Palette.faint),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            work.vibe,
            style: const TextStyle(
              fontSize: 18,
              height: 1.4,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _ListButton extends StatelessWidget {
  const _ListButton(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final status = s.statusOf(work);
    if (status == null) {
      return FilledButton.icon(
        onPressed: () => s.setStatus(work, ListStatus.want),
        icon: const Icon(Icons.bookmark_add_outlined),
        label: const Text('Add to My List'),
      );
    }
    return Row(
      children: [
        Expanded(
          child: SegmentedButton<ListStatus>(
            segments: [
              for (final st in ListStatus.values)
                ButtonSegment(
                  value: st,
                  label: Text(
                    st.activeLabel(work.world),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            selected: {status},
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: Palette.blood.withValues(alpha: 0.2),
              selectedForegroundColor: Palette.text,
              side: const BorderSide(color: Palette.line),
              textStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            onSelectionChanged: (v) => s.setStatus(work, v.first),
          ),
        ),
        IconButton(
          tooltip: 'Remove from My List',
          onPressed: () => s.setStatus(work, null),
          icon: const Icon(
            Icons.bookmark_remove_outlined,
            color: Palette.muted,
          ),
        ),
      ],
    );
  }
}

class _WhereToGet extends StatelessWidget {
  const _WhereToGet(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final offers = [...work.offersIn(s.country)]
      ..sort(
        (a, b) =>
            (s.services.contains(b.provider) ? 1 : 0) -
            (s.services.contains(a.provider) ? 1 : 0),
      );

    if (offers.isEmpty) {
      final elsewhere = Country.values
          .where((c) => work.offersIn(c).isNotEmpty)
          .map((c) => c.flag)
          .join('  ');
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Palette.line),
          ),
          child: Row(
            children: [
              const Icon(Icons.public_off_rounded, color: Palette.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Not available in ${s.country.label} right now',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (elsewhere.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Available in  $elsewhere',
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: Palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Palette.line),
        ),
        child: Column(
          children: [
            for (var i = 0; i < offers.length; i++) ...[
              if (i > 0) const Divider(indent: 68),
              _OfferTile(
                work,
                offers[i],
                mine: s.services.contains(offers[i].provider),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OfferTile extends StatelessWidget {
  const _OfferTile(this.work, this.offer, {required this.mine});
  final Work work;
  final Offer offer;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.read(context);
    final accessColor = switch (offer.access) {
      Access.free => const Color(0xFF5CCB8A),
      Access.sub => Palette.text,
      Access.buy => Palette.muted,
    };
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: CircleAvatar(
        backgroundColor: Palette.raised,
        foregroundColor: Palette.text,
        child: Text(
          offer.provider.characters.first,
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      title: Text(
        offer.provider,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Row(
        children: [
          Text(
            offer.access.label,
            style: TextStyle(color: accessColor, fontSize: 12.5),
          ),
          if (offer.price != null) ...[
            const SizedBox(width: 8),
            Text(
              offer.price!,
              style: const TextStyle(
                color: Palette.text,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          if (mine) ...[
            const SizedBox(width: 8),
            const Icon(
              Icons.check_circle_rounded,
              size: 13,
              color: Palette.blood,
            ),
            const SizedBox(width: 3),
            const Text(
              'You have it',
              style: TextStyle(
                color: Palette.blood,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
      trailing: switch (trialLink(
        s.catalog.config,
        offer.provider,
        s.country,
      )) {
        final trial? => TextButton(
          onPressed: () => openUrl(trial),
          child: const Text('Free trial'),
        ),
        null => const Icon(
          Icons.open_in_new_rounded,
          size: 20,
          color: Palette.muted,
        ),
      },
      onTap: () async {
        final ok = await openOffer(
          offer,
          work,
          s.country,
          config: s.catalog.config,
        );
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Couldn’t open ${offer.provider}.')),
          );
        }
      },
    );
  }
}

/// Story Bridge: the same story in another form, from AniList relations and
/// TMDB "based on" keywords. Titles we carry link through; others are listed.
class _Bridge extends StatelessWidget {
  const _Bridge(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final items = work.factList('bridge');
    final inside = <(Map<String, dynamic>, Work)>[
      for (final x in items)
        if (x['to'] is String)
          if (s.catalog.byId(x['to'] as String) case final w?) (x, w),
    ];
    final outside = [
      for (final x in items)
        if (x['to'] is! String || s.catalog.byId(x['to'] as String) == null) x,
    ];
    final thisYear = DateTime.now().year;
    final sources = {for (final x in items) x['src'] as String? ?? ''}
      ..remove('');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (x, w) in inside) ...[
            Text(
              x['kind'] == 'source'
                  ? 'Based on the ${(x['fmt'] as String? ?? w.format).toLowerCase()}'
                  : 'Adapted as ${(x['fmt'] as String? ?? w.format).toLowerCase()}',
              style: const TextStyle(color: Palette.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            SizedBox(height: 112, child: ChainLink(w)),
            const SizedBox(height: 14),
          ],
          for (final x in outside)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(
                    work.world == World.tv
                        ? Icons.menu_book_rounded
                        : Icons.live_tv_rounded,
                    size: 18,
                    color: Palette.muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${x['title']}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(
                            text:
                                '  ${x['fmt'] ?? ''}'
                                '${x['year'] is int ? ' · ${x['year']}' : ''}',
                            style: const TextStyle(color: Palette.muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (work.world != World.tv &&
                      (x['year'] is! int || (x['year'] as int) > thisYear))
                    const _Pill('Coming · read it first'),
                ],
              ),
            ),
          if (sources.isNotEmpty)
            Text(
              'Source: ${sources.join(', ')}.',
              style: const TextStyle(color: Palette.faint, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Palette.blood.withValues(alpha: 0.7)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Palette.blood,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AvoidBanner extends StatelessWidget {
  const _AvoidBanner(this.what);
  final String what;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x22E5484D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x66E5484D)),
      ),
      child: Row(
        children: [
          const Icon(Icons.block_rounded, size: 18, color: Palette.blood),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Contains $what, which you asked to avoid.',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Triggers extends StatefulWidget {
  const _Triggers(this.work);
  final Work work;

  @override
  State<_Triggers> createState() => _TriggersState();
}

class _TriggersState extends State<_Triggers> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final w = widget.work;
    final ours = {for (final t in w.triggers) t.toLowerCase()};
    final synced = <String>{
      for (final h in avoidHits(w))
        if (h.source != 'LeDark' && !ours.contains(h.term.toLowerCase()))
          h.term,
    }.toList();
    final count = w.triggers.length + synced.length;
    if (count == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Text('None listed.', style: TextStyle(color: Palette.muted)),
      );
    }
    if (!s.triggersOn && !_revealed) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: OutlinedButton.icon(
          onPressed: () => setState(() => _revealed = true),
          icon: const Icon(Icons.warning_amber_rounded, size: 18),
          label: Text('Show $count warnings for this title'),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _chips(w.triggers),
          if (synced.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Also tagged on ${w.details?.sourceLabel ?? 'the source'}',
              style: const TextStyle(color: Palette.faint, fontSize: 12),
            ),
            const SizedBox(height: 6),
            _chips(synced),
          ],
        ],
      ),
    );
  }

  Widget _chips(List<String> terms) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final tw in terms)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0x1AF4A259),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0x55F4A259)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 14,
                  color: Color(0xFFF4A259),
                ),
                const SizedBox(width: 6),
                Text(
                  tw,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

String _credits(Work w) {
  final d = w.details;
  if (d == null) return '';
  return switch (d.source) {
    'tmdb' =>
      '\n\nDetails and images from TMDB. This product uses the TMDB API but is not endorsed or '
          'certified by TMDB. Where-to-watch data by JustWatch.',
    'anilist' => '\n\nManga details from AniList.',
    'openlibrary' => '\n\nBook details from Open Library.',
    'rawg' => '\n\nGame details from RAWG (rawg.io). Prices from Steam.',
    _ => '',
  };
}

/// Facts from the source API, plus the official synopsis behind a spoiler tap.
class _About extends StatefulWidget {
  const _About(this.work, this.details);
  final Work work;
  final WorkDetails details;

  @override
  State<_About> createState() => _AboutState();
}

class _AboutState extends State<_About> {
  bool _showSynopsis = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.details;
    final w = widget.work;
    final peopleLabel = switch (w.world) {
      World.tv => 'Creators & cast',
      World.manga => 'Made by',
      World.book => 'Author',
    };
    final rows = <(String, String)>[
      if (d.status != null) ('Status', _status(d.status!)),
      if (d.genres.isNotEmpty) ('Genres', d.genres.join(', ')),
      if (d.people.isNotEmpty) (peopleLabel, d.people.take(6).join(', ')),
      if (d.extra['platforms'] case final List p when p.isNotEmpty)
        ('Platforms', p.join(', ')),
      if (d.extra['esrb'] case final String esrb) ('ESRB', esrb),
      if (d.extra['networks'] case final List n when n.isNotEmpty)
        ('Network', n.join(', ')),
      if (d.extra['adaptations'] case final List a when a.isNotEmpty)
        ('Adapted as', a.join(', ')),
      if (d.extra['playtime_hours'] case final num h)
        ('Average playtime', '$h hours'),
    ];
    final overview = d.overview?.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: Palette.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(value, style: const TextStyle(height: 1.35)),
                  ),
                ],
              ),
            ),
          if (overview != null && overview.isNotEmpty) ...[
            const SizedBox(height: 6),
            if (_showSynopsis)
              Text(
                overview,
                style: const TextStyle(color: Palette.muted, height: 1.5),
              )
            else
              OutlinedButton.icon(
                onPressed: () => setState(() => _showSynopsis = true),
                icon: const Icon(Icons.visibility_outlined, size: 18),
                label: const Text('Official synopsis — may contain spoilers'),
              ),
          ],
        ],
      ),
    );
  }

  static String _status(String s) => s
      .replaceAll('RELEASING', 'Ongoing')
      .replaceAll('FINISHED', 'Finished')
      .replaceAll('HIATUS', 'On hiatus')
      .replaceAll('NOT_YET_RELEASED', 'Not yet released')
      .replaceAll('CANCELLED', 'Cancelled');
}

String _compact(int n) =>
    n >= 1000 ? '${(n / 1000).toStringAsFixed(n >= 10000 ? 0 : 1)}k' : '$n';

/// HD thumbnail that turns into the YouTube player when tapped.
class _InlineTrailer extends StatefulWidget {
  const _InlineTrailer(this.trailer);
  final Trailer trailer;

  @override
  State<_InlineTrailer> createState() => _InlineTrailerState();
}

class _InlineTrailerState extends State<_InlineTrailer> {
  bool _playing = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.trailer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_playing)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(aspectRatio: 16 / 9, child: YouTubePlayer(t)),
          )
        else
          Semantics(
            button: true,
            label: 'Play trailer',
            child: GestureDetector(
              onTap: () => setState(() => _playing = true),
              child: TrailerThumb(t),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                [
                  t.name ?? 'Trailer',
                  if (t.quality.isNotEmpty) t.quality,
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Palette.muted, fontSize: 12.5),
              ),
            ),
            TextButton.icon(
              onPressed: () => openUrl(t.watchUrl),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text('YouTube'),
            ),
          ],
        ),
      ],
    );
  }
}

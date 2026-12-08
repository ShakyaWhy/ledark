import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/links.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../home/home_screen.dart' show ChainLink;

void openWork(BuildContext context, Work w) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DetailScreen(w)));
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
                        colors: [Color(0x66000000), Color(0x00000000), Palette.bg],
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
                              BoxShadow(color: w.world.color.withValues(alpha: 0.35), blurRadius: 40, spreadRadius: 2),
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
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 18, color: Color(0xFFF4C152)),
                      const SizedBox(width: 4),
                      Text(w.ratingLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(width: 12),
                      HeatPill(w),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final m in w.moods) MoodChip(m, dense: true, selected: s.moods.contains(m))],
                  ),
                  const SizedBox(height: 22),
                  _VibeCard(w),
                  const SizedBox(height: 16),
                  _ListButton(w),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SectionLabel(
              '${w.world.verb} it in ${s.country.label}',
              trailing: Text(s.country.flag, style: const TextStyle(fontSize: 16)),
            ),
          ),
          SliverToBoxAdapter(child: _WhereToGet(w)),
          const SliverToBoxAdapter(child: SectionLabel('Maturity')),
          SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: MaturityBars(w)),
          ),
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
                'Availability changes often: check the store before you pay.',
                style: t.bodySmall?.copyWith(color: Palette.faint, height: 1.45),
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
        style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.5)),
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
              Text('THE VIBE', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Palette.muted)),
              const Spacer(),
              const Icon(Icons.visibility_off_outlined, size: 13, color: Palette.faint),
              const SizedBox(width: 4),
              const Text('No spoilers', style: TextStyle(fontSize: 11, color: Palette.faint)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            work.vibe,
            style: const TextStyle(fontSize: 18, height: 1.4, fontStyle: FontStyle.italic, fontWeight: FontWeight.w500),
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
                ButtonSegment(value: st, label: Text(st.activeLabel(work.world), maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            selected: {status},
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: Palette.blood.withValues(alpha: 0.2),
              selectedForegroundColor: Palette.text,
              side: const BorderSide(color: Palette.line),
              textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
            onSelectionChanged: (v) => s.setStatus(work, v.first),
          ),
        ),
        IconButton(
          tooltip: 'Remove from My List',
          onPressed: () => s.setStatus(work, null),
          icon: const Icon(Icons.bookmark_remove_outlined, color: Palette.muted),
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
      ..sort((a, b) => (s.services.contains(b.provider) ? 1 : 0) - (s.services.contains(a.provider) ? 1 : 0));

    if (offers.isEmpty) {
      final elsewhere = Country.values.where((c) => work.offersIn(c).isNotEmpty).map((c) => c.flag).join('  ');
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
                    Text('Not available in ${s.country.label} right now',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (elsewhere.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Available in  $elsewhere', style: const TextStyle(color: Palette.muted, fontSize: 13)),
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
              _OfferTile(work, offers[i], mine: s.services.contains(offers[i].provider)),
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
        child: Text(offer.provider.characters.first, style: const TextStyle(fontWeight: FontWeight.w900)),
      ),
      title: Text(offer.provider, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Row(
        children: [
          Text(offer.access.label, style: TextStyle(color: accessColor, fontSize: 12.5)),
          if (mine) ...[
            const SizedBox(width: 8),
            const Icon(Icons.check_circle_rounded, size: 13, color: Palette.blood),
            const SizedBox(width: 3),
            const Text('You have it', style: TextStyle(color: Palette.blood, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ],
        ],
      ),
      trailing: const Icon(Icons.open_in_new_rounded, size: 20, color: Palette.muted),
      onTap: () async {
        final ok = await openProvider(offer.provider, work, s.country);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Couldn’t open ${offer.provider}.')),
          );
        }
      },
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
    if (w.triggers.isEmpty) {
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
          label: Text('Show ${w.triggers.length} warnings for this title'),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tw in w.triggers)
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
                  const Icon(Icons.warning_amber_rounded, size: 14, color: Color(0xFFF4A259)),
                  const SizedBox(width: 6),
                  Text(tw, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

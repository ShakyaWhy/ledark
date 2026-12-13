import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/insights.dart';
import '../../core/models.dart';
import '../../core/taste.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../search/search_screen.dart' show WorkRow;
import 'gem_deck.dart';

const _countryNames = {
  'US': '🇺🇸 United States',
  'GB': '🇬🇧 United Kingdom',
  'IN': '🇮🇳 India',
  'KR': '🇰🇷 Korea',
  'JP': '🇯🇵 Japan',
  'ES': '🇪🇸 Spain',
  'FR': '🇫🇷 France',
  'AR': '🇦🇷 Argentina',
  'MX': '🇲🇽 Mexico',
  'BR': '🇧🇷 Brazil',
  'DE': '🇩🇪 Germany',
  'IT': '🇮🇹 Italy',
  'SE': '🇸🇪 Sweden',
  'DK': '🇩🇰 Denmark',
  'CN': '🇨🇳 China',
  'HK': '🇭🇰 Hong Kong',
  'TH': '🇹🇭 Thailand',
  'AU': '🇦🇺 Australia',
  'CA': '🇨🇦 Canada',
  'RU': '🇷🇺 Russia',
  'ID': '🇮🇩 Indonesia',
  'TW': '🇹🇼 Taiwan',
};

// Checked for colour-blind separation and contrast on the dark surface.
const _lovedColor = Palette.blood;
const _passedColor = Color(0xFF3987E5);

/// What LeDark has learned about you, from your reactions only.
class TasteDnaScreen extends StatelessWidget {
  const TasteDnaScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const TasteDnaScreen()));

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final visible = s.catalog.works.where(s.visible).toList();
    final i = TasteInsights.from(
      reactions: s.reactions,
      byId: s.catalog.byId,
      visible: visible,
      moodsChosen: s.moods,
      countryName: (c) => _countryNames[c] ?? c,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Your dark DNA')),
      body: i.judged < TasteInsights.minReactions
          ? EmptyNote(
              icon: Icons.fingerprint_rounded,
              title: 'Still getting to know you',
              body:
                  'Mark a few titles Loved or Not for me and your insights appear here. '
                  '${i.judged} of ${TasteInsights.minReactions} so far. It stays on this phone.',
              action: FilledButton(
                onPressed: () => GemDeckScreen.open(context),
                child: const Text('Swipe the gem deck'),
              ),
            )
          : _Insights(i, next: _next(s, visible)),
    );
  }

  /// The best fits for this taste alone, whatever tonight's mood is.
  static List<Work> _next(AppState s, List<Work> visible) => s
      .recommender(moodsOverride: const {})
      .rank(
        visible.where(
          (w) => !s.reactions.containsKey(w.id) && s.taste.fit(w) > 0,
        ),
      )
      .take(3)
      .toList();
}

class _Insights extends StatelessWidget {
  const _Insights(this.i, {required this.next});
  final TasteInsights i;
  final List<Work> next;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    List<Leaning<K>> judged<K>(List<Leaning<K>> ls, [int min = 1]) =>
        ls.where((l) => l.judged >= min).toList();
    final likedTags = i.tags.where((l) => l.isLike).take(6).toList();
    final offTags = i.tags.reversed.where((l) => l.isDislike).take(4).toList();
    final countries = judged(i.countries, 2).take(6).toList();
    final decades = judged(i.decades);

    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(i.headline, style: t.headlineSmall),
              const SizedBox(height: 8),
              Text(
                '${i.confidence} Only on this phone.',
                style: t.bodyMedium?.copyWith(color: Palette.muted),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _Stat('Loved', '${i.lovedCount}'),
                  _Stat('Passed on', '${i.skippedCount}'),
                  _Stat('Only seen', '${i.seenCount}'),
                  _Stat('Love rate', '${i.lovePercent}%'),
                ],
              ),
            ],
          ),
        ),
        if (i.findings.isNotEmpty) ...[
          const SectionLabel('What stands out'),
          for (final f in i.findings) _FindingCard(f),
        ],
        const SectionLabel('Your moods'),
        const _Legend(),
        _Bars(judged(i.moods), icon: (m) => m.emoji),
        if (likedTags.isNotEmpty) ...[
          const SectionLabel('Story elements you love'),
          _Bars(likedTags),
        ],
        if (offTags.isNotEmpty) ...[
          const SectionLabel('Story elements you pass on'),
          _Bars(offTags),
        ],
        const SectionLabel('How intense you like it'),
        for (final b in i.bars) _Intensity(b),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            'Averages on our editorial 1–10 guide.',
            style: TextStyle(color: Palette.faint, fontSize: 12),
          ),
        ),
        const SectionLabel('Watch or read'),
        _Bars(judged(i.formats)),
        if (countries.isNotEmpty) ...[
          const SectionLabel('Where your stories come from'),
          _Bars(countries),
        ],
        if (decades.length > 1) ...[
          const SectionLabel('By decade'),
          _Bars(decades),
        ],
        if (i.unexplored.isNotEmpty) ...[
          const SectionLabel('Not explored yet'),
          for (final u in i.unexplored)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                '${u.mood.emoji}  ${u.mood.label}: ${u.waiting} titles waiting',
                style: const TextStyle(color: Palette.muted),
              ),
            ),
        ],
        if (next.isNotEmpty) ...[
          const SectionLabel('Best fits for this taste'),
          for (final w in next)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WorkRow(w),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, top: 2),
                    child: Text(
                      s.why(w, moodsOverride: const {}),
                      style: const TextStyle(
                        color: Palette.muted,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: OutlinedButton.icon(
            onPressed: () => GemDeckScreen.open(context),
            icon: const Icon(Icons.diamond_outlined, size: 18),
            label: const Text('Teach it more: swipe the gem deck'),
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: Theme.of(context).textTheme.headlineSmall),
        Text(
          label,
          style: const TextStyle(color: Palette.muted, fontSize: 12.5),
        ),
      ],
    ),
  );
}

class _FindingCard extends StatelessWidget {
  const _FindingCard(this.f);
  final Finding f;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Palette.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Palette.line),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(f.emoji, style: const TextStyle(fontSize: 20)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                f.title,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 3),
              Text(
                f.evidence,
                style: const TextStyle(color: Palette.muted, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: Palette.muted, fontSize: 12)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          item(_lovedColor, 'Loved'),
          item(_passedColor, 'Passed on'),
          const Text(
            'Tap a row for the titles',
            style: TextStyle(color: Palette.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// One row per group: titles loved and passed on, on a scale shared by the
/// section. Tapping a row lists the titles behind it.
class _Bars<K> extends StatelessWidget {
  const _Bars(this.rows, {this.icon});
  final List<Leaning<K>> rows;
  final String Function(K)? icon;

  @override
  Widget build(BuildContext context) {
    final most = rows.fold(1, (a, l) => l.judged > a ? l.judged : a);
    return Column(
      children: [
        for (final l in rows)
          Semantics(
            button: true,
            label:
                '${l.label}: ${l.loved.length} loved, ${l.skipped.length} passed on',
            excludeSemantics: true,
            onTap: () => _showEvidence(context, l),
            child: InkWell(
              onTap: () => _showEvidence(context, l),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${icon == null ? '' : '${icon!(l.key)}  '}${l.label}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'loved ${l.loved.length} of ${l.judged}',
                          style: const TextStyle(
                            color: Palette.muted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (l.loved.isNotEmpty)
                          _segment(
                            l.loved.length,
                            _lovedColor,
                            end: l.skipped.isEmpty,
                          ),
                        if (l.loved.isNotEmpty && l.skipped.isNotEmpty)
                          const SizedBox(width: 2),
                        if (l.skipped.isNotEmpty)
                          _segment(l.skipped.length, _passedColor, end: true),
                        if (most > l.judged) Spacer(flex: most - l.judged),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _segment(int n, Color c, {required bool end}) => Expanded(
    flex: n,
    child: Container(
      height: 10,
      decoration: BoxDecoration(
        color: c,
        borderRadius: end
            ? const BorderRadius.horizontal(right: Radius.circular(4))
            : null,
      ),
    ),
  );
}

void _showEvidence(BuildContext context, Leaning<Object?> l) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (ctx, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(l.label, style: Theme.of(ctx).textTheme.titleLarge),
          ),
          for (final (r, works) in [
            (Reaction.loved, l.loved),
            (Reaction.nope, l.skipped),
            (Reaction.seen, l.seen),
          ])
            if (works.isNotEmpty) ...[
              SectionLabel('${r.label} · ${works.length}'),
              for (final w in works)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: WorkRow(w),
                ),
            ],
        ],
      ),
    ),
  );
}

/// One content bar: the average in loved titles against passed-on ones.
class _Intensity extends StatelessWidget {
  const _Intensity(this.split);
  final BarSplit split;

  @override
  Widget build(BuildContext context) {
    Widget line(String who, double v, Color c) => Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Text(
              who,
              style: const TextStyle(color: Palette.muted, fontSize: 12.5),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: v / 10,
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: Text(v.toStringAsFixed(1), textAlign: TextAlign.right),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            split.bar.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (split.loved case final v?) line('Loved', v, _lovedColor),
          if (split.skipped case final v?) line('Passed on', v, _passedColor),
        ],
      ),
    );
  }
}

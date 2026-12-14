import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/insights.dart';
import '../../core/models.dart';
import '../../core/taste.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';
import '../search/search_screen.dart' show WorkRow;
import '../tonight/check_in.dart' show moodFeel;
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
          ? _Starting(i.judged)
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

/// Before there is enough to go on: how far along you are, and what counts.
class _Starting extends StatelessWidget {
  const _Starting(this.judged);
  final int judged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    const needed = TasteInsights.minReactions;
    final left = needed - judged;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      children: [
        Row(
          children: [
            for (var i = 0; i < needed; i++)
              Expanded(
                child: Container(
                  height: 6,
                  margin: EdgeInsets.only(right: i == needed - 1 ? 0 : 6),
                  decoration: BoxDecoration(
                    color: i < judged ? _lovedColor : Palette.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          left == 1
              ? 'One more reaction and we can read you.'
              : '$left reactions and we can read you.',
          style: t.headlineMedium,
        ),
        const SizedBox(height: 12),
        Text(
          'Open any title and tap “Loved it” or “Not for me”. '
          'Saving to My List doesn’t count: it only means you want to get to it.',
          style: t.bodyLarge?.copyWith(color: Palette.muted),
        ),
        const SizedBox(height: 24),
        for (final (icon, text) in const [
          (Icons.favorite_rounded, 'The moods and stories you fall for'),
          (Icons.local_fire_department_rounded, 'How intense you like it'),
          (Icons.auto_awesome_rounded, 'What to watch or read next, and why'),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              children: [
                Icon(icon, color: Palette.blood, size: 20),
                const SizedBox(width: 12),
                Expanded(child: Text(text)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => GemDeckScreen.open(context),
          child: const Text('Find titles in the gem deck'),
        ),
        const SizedBox(height: 14),
        const Text(
          'It all stays on this phone.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Palette.faint, fontSize: 12.5),
        ),
      ],
    );
  }
}

class _Insights extends StatefulWidget {
  const _Insights(this.i, {required this.next});
  final TasteInsights i;
  final List<Work> next;

  @override
  State<_Insights> createState() => _InsightsState();
}

class _InsightsState extends State<_Insights> {
  static const _firstFindings = 3;
  bool _allFindings = false;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final i = widget.i;
    final hidden = i.findings.length - _firstFindings;

    return ListView(
      padding: const EdgeInsets.only(bottom: 40),
      children: [
        _Portrait(i),
        if (i.findings.isNotEmpty) ...[
          const _Heading('What stands out'),
          for (final f
              in _allFindings ? i.findings : i.findings.take(_firstFindings))
            _FindingCard(f),
          if (hidden > 0 && !_allFindings)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _allFindings = true),
                child: Text('Show $hidden more'),
              ),
            ),
        ],
        const _Heading(
          'How intense you like it',
          sub: 'Averages on our editorial 1–10 guide.',
        ),
        _IntensityCard(i.bars),
        const _Heading(
          'The full picture',
          sub: 'Tap a row for the titles behind it.',
        ),
        _Breakdown(i),
        if (widget.next.isNotEmpty) ...[
          const _Heading('Best fits for this taste'),
          for (final w in widget.next)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  WorkRow(w),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, top: 4),
                    child: WhyLine(
                      s.why(w, moodsOverride: const {}),
                      maxLines: 2,
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (i.unexplored.isNotEmpty) ...[
          const _Heading('Not explored yet'),
          _Panel(
            child: Column(
              children: [
                for (final u in i.unexplored)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Text(
                          u.mood.emoji,
                          style: const TextStyle(fontSize: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            u.mood.label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${u.waiting} titles',
                          style: const TextStyle(color: Palette.muted),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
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

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.sub});
  final String text;
  final String? sub;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: Theme.of(context).textTheme.titleLarge),
        if (sub != null) ...[
          const SizedBox(height: 3),
          Text(
            sub!,
            style: const TextStyle(color: Palette.muted, fontSize: 13),
          ),
        ],
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Palette.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Palette.line),
    ),
    child: child,
  );
}

/// The answer first: who you are in one line, the titles that say so, and
/// how often something lands. Coloured by your strongest mood.
class _Portrait extends StatelessWidget {
  const _Portrait(this.i);
  final TasteInsights i;

  static const _faces = 3;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (like, off) = (i.topMood, i.offMood);
    final (_, c1, c2) = moodFeel[like?.key ?? Mood.darkAddictive]!;
    // The latest loves from that mood, or the latest loves of all.
    final loved =
        like?.loved ??
        [
          for (final (w, r) in i.history)
            if (r == Reaction.loved) w,
        ];
    // Ones with real artwork first: drawn covers are cramped at this size.
    final faces = [
      for (final w in loved.reversed)
        if (w.details?.poster != null) w,
      for (final w in loved.reversed)
        if (w.details?.poster == null) w,
    ].take(_faces).toList();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (like == null)
            Text(i.headline, style: t.headlineMedium)
          else ...[
            const Text('You fall for', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 2),
            Text('${like.label}.', style: t.displaySmall),
            if (off != null) ...[
              const SizedBox(height: 8),
              Text(
                'And tend to pass on ${off.label}.',
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ],
          if (faces.isNotEmpty) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                for (var n = 0; n < _faces; n++) ...[
                  if (n > 0) const SizedBox(width: 10),
                  Expanded(
                    child: n < faces.length
                        ? Semantics(
                            button: true,
                            label: '${faces[n].title}, which you loved',
                            excludeSemantics: true,
                            child: GestureDetector(
                              onTap: () => openWork(context, faces[n]),
                              child: AspectRatio(
                                aspectRatio: 2 / 3,
                                child: Poster(faces[n], showMeta: false),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${i.lovePercent}%',
                style: const TextStyle(
                  fontSize: 40,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  height: 1,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 3),
                  child: Text('of what you judged, you loved'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Split(i.lovedCount, i.skippedCount),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _Key(_lovedColor, '${i.lovedCount} loved'),
              _Key(_passedColor, '${i.skippedCount} passed on'),
              if (i.seenCount > 0)
                Text(
                  '${i.seenCount} only seen, not counted',
                  style: const TextStyle(fontSize: 12.5),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            '${i.confidence} Only on this phone.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontSize: 12.5)),
    ],
  );
}

/// Loved against passed on, as one bar. [room] leaves the rest of a shared
/// scale empty.
class _Split extends StatelessWidget {
  const _Split(this.loved, this.passed, {this.room = 0});
  final int loved;
  final int passed;
  final int room;

  @override
  Widget build(BuildContext context) {
    Widget part(int n, Color c) => Expanded(
      flex: n,
      child: Container(
        height: 8,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
    return Row(
      children: [
        if (loved > 0) part(loved, _lovedColor),
        if (loved > 0 && passed > 0) const SizedBox(width: 2),
        if (passed > 0) part(passed, _passedColor),
        if (room > 0) Spacer(flex: room),
      ],
    );
  }
}

/// One observation: said in a line, then shown with its own numbers.
class _FindingCard extends StatelessWidget {
  const _FindingCard(this.f);
  final Finding f;

  @override
  Widget build(BuildContext context) {
    final note = f.meters.isEmpty ? f.evidence : f.note;
    return Semantics(
      label: '${f.title}. ${f.evidence}',
      excludeSemantics: true,
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(f.emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    f.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16.5,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
            for (final m in f.meters) ...[
              const SizedBox(height: 14),
              _Meter(m),
            ],
            if (note != null) ...[
              const SizedBox(height: 12),
              Text(
                note,
                style: const TextStyle(
                  color: Palette.muted,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter(this.m);
  final FindingMeter m;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(child: Text(m.label, style: const TextStyle(fontSize: 13))),
          const SizedBox(width: 8),
          Text(
            m.shown,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      const SizedBox(height: 6),
      LinearProgressIndicator(
        value: m.share,
        minHeight: 8,
        borderRadius: BorderRadius.circular(4),
        backgroundColor: Palette.line,
        color: m.passed ? _passedColor : _lovedColor,
      ),
    ],
  );
}

/// Violence, sex and gore on one 1–10 scale: where your loves sit, and where
/// the ones you passed on do.
class _IntensityCard extends StatelessWidget {
  const _IntensityCard(this.bars);
  final List<BarSplit> bars;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(color: Palette.muted, fontSize: 12);
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _Key(_lovedColor, 'Loved'),
              _Key(_passedColor, 'Passed on'),
            ],
          ),
          const SizedBox(height: 16),
          for (final b in bars)
            Semantics(
              label: [
                b.bar.label,
                if (b.loved case final v?) 'loved ${v.toStringAsFixed(1)}',
                if (b.skipped case final v?)
                  'passed on ${v.toStringAsFixed(1)}',
              ].join(', '),
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            b.bar.label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        for (final (v, c) in [
                          (b.loved, _lovedColor),
                          (b.skipped, _passedColor),
                        ])
                          if (v != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: _Key(c, v.toStringAsFixed(1)),
                            ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 18,
                      width: double.infinity,
                      child: CustomPaint(painter: _Dumbbell(b)),
                    ),
                  ],
                ),
              ),
            ),
          const Row(
            children: [
              Text('1 · mild', style: small),
              Spacer(),
              Text('10 · extreme', style: small),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dumbbell extends CustomPainter {
  const _Dumbbell(this.split);
  final BarSplit split;

  static const _r = 6.0;

  @override
  void paint(Canvas c, Size z) {
    final y = z.height / 2;
    double x(double v) => _r + (v - 1) / 9 * (z.width - 2 * _r);
    Paint line(Color color, double w) => Paint()
      ..color = color
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    c.drawLine(Offset(x(1), y), Offset(x(10), y), line(Palette.line, 2));
    final (a, b) = (split.loved, split.skipped);
    if (a != null && b != null) {
      c.drawLine(Offset(x(a), y), Offset(x(b), y), line(Palette.faint, 3));
    }
    for (final (v, color) in [(b, _passedColor), (a, _lovedColor)]) {
      if (v == null) continue;
      c
        ..drawCircle(Offset(x(v), y), _r + 2, Paint()..color = Palette.surface)
        ..drawCircle(Offset(x(v), y), _r, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Dumbbell old) => old.split != split;
}

/// Every split of your history, one at a time instead of one after another.
class _Breakdown extends StatefulWidget {
  const _Breakdown(this.i);
  final TasteInsights i;

  @override
  State<_Breakdown> createState() => _BreakdownState();
}

class _BreakdownState extends State<_Breakdown> {
  static const _firstRows = 6;
  String _tab = 'Moods';
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final i = widget.i;
    List<Leaning<Object?>> judged(List<Leaning<Object?>> ls, [int min = 1]) =>
        ls.where((l) => l.judged >= min).toList();
    // Story elements are many: only the ones that say something either way.
    final tabs = <String, List<Leaning<Object?>>>{
      'Moods': judged(i.moods),
      'Story': [
        ...i.tags.where((l) => l.isLike).take(6),
        ...i.tags.where((l) => l.isDislike).toList().reversed.take(4),
      ],
      'Watch or read': judged(i.formats),
      'Countries': judged(i.countries, 2),
      'Decades': judged(i.decades),
    }..removeWhere((_, rows) => rows.isEmpty);
    if (tabs.isEmpty) return const SizedBox.shrink();
    final tab = tabs.containsKey(_tab) ? _tab : tabs.keys.first;
    final rows = tabs[tab]!;
    // Story keeps its passed-on half in view: it's already short.
    final short = !_all && tab != 'Story' && rows.length > _firstRows;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final name in tabs.keys)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(name),
                    selected: name == tab,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _tab = name;
                      _all = false;
                    }),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  _Key(_lovedColor, 'Loved'),
                  _Key(_passedColor, 'Passed on'),
                ],
              ),
              const SizedBox(height: 8),
              _Bars(
                short ? rows.take(_firstRows).toList() : rows,
                most: rows.fold(1, (a, l) => l.judged > a ? l.judged : a),
              ),
              if (short)
                Center(
                  child: TextButton(
                    onPressed: () => setState(() => _all = true),
                    child: Text('Show all ${rows.length}'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One row per group: titles loved and passed on, on a scale shared by the
/// section. Tapping a row lists the titles behind it.
class _Bars extends StatelessWidget {
  const _Bars(this.rows, {required this.most});
  final List<Leaning<Object?>> rows;

  /// The largest group in the section, which fills the width.
  final int most;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final l in rows)
        Semantics(
          button: true,
          label:
              '${l.label}: ${l.loved.length} loved, ${l.skipped.length} passed on',
          excludeSemantics: true,
          onTap: () => _showEvidence(context, l),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _showEvidence(context, l),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(switch (l.key) {
                          final Mood m => '${m.emoji}  ${l.label}',
                          _ => l.label,
                        }, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'loved ${l.loved.length} of ${l.judged}',
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 12.5,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: Palette.faint,
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  _Split(
                    l.loved.length,
                    l.skipped.length,
                    room: most - l.judged,
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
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

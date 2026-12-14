import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/insights.dart';
import '../../core/models.dart';
import '../../core/taste.dart';
import '../../core/theme.dart';
import '../../widgets/poster.dart' show GemTag;
import '../atlas/dark_atlas.dart';
import '../banned/banned_screen.dart';
import '../deck/gem_deck.dart';
import '../deck/taste_dna.dart';
import '../descent/descent_screen.dart';
import '../duo/duo_screen.dart';

/// The app's other modes, each its own way to find something. Drawn as a grid
/// of scenes, all in view, so none of them passes for one more row of titles.
class WaysIn extends StatelessWidget {
  const WaysIn({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final gems = s.catalog.works
        .where(
          (w) =>
              w.isGem &&
              s.visible(w) &&
              s.reactionTo(w) == null &&
              s.list[w.id] == null,
        )
        .length;
    final banned = s.catalog.works
        .where((w) => w.factList('bans').isNotEmpty && s.visible(w))
        .length;
    final judged = s.reactions.entries
        .where((e) => e.value != Reaction.seen && s.catalog.byId(e.key) != null)
        .length;
    const needed = TasteInsights.minReactions;

    final tiles = [
      _WayTile(
        how: 'SWIPE',
        title: 'Gem deck',
        body: 'One hidden gem at a time. Save it or skip it.',
        status: gems == 0 ? 'All swiped for now' : '$gems gems to go',
        color: GemTag.color,
        art: _CardsArt.new,
        onTap: () => GemDeckScreen.open(context),
      ),
      _WayTile(
        how: 'WITH SOMEONE',
        title: 'Dark Night for Two',
        body: 'You both swipe. See only what you both want.',
        status: 'Two phones, no account',
        color: const Color(0xFFF0626B),
        art: _PhonesArt.new,
        onTap: () => DuoScreen.open(context),
      ),
      _WayTile(
        how: 'GO DEEPER',
        title: 'The Descent',
        body: 'Level by level, from mild to extreme.',
        status: _level(s),
        color: const Color(0xFFA77DFF),
        art: _StairsArt.new,
        onTap: () => DescentScreen.open(context),
      ),
      _WayTile(
        how: 'TRAVEL',
        title: 'Dark Atlas',
        body: 'Pick a country, see how dark it gets.',
        status: _passport(s),
        color: const Color(0xFF4FC3A1),
        art: _GlobeArt.new,
        onTap: () => DarkAtlasScreen.open(context),
      ),
      _WayTile(
        how: 'CASE FILES',
        title: 'Banned Somewhere',
        body: 'Too much for a government. With sources.',
        status: '$banned ${banned == 1 ? 'title' : 'titles'} on file',
        color: const Color(0xFFF4A259),
        art: _FileArt.new,
        onTap: () => BannedScreen.open(context),
      ),
      _WayTile(
        how: 'ABOUT YOU',
        title: 'Your dark DNA',
        body: 'What you love, what you avoid, and why.',
        status: judged < needed
            ? '$judged of $needed reactions to start'
            : 'Read from $judged reactions',
        color: const Color(0xFFE58AC0),
        art: _HelixArt.new,
        onTap: () => TasteDnaScreen.open(context),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Six ways into the dark',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 4, 4, 14),
            child: Text(
              'Each one finds you something differently.',
              style: TextStyle(color: Palette.muted, fontSize: 13.5),
            ),
          ),
          // Rows as tall as their taller tile, so large text never overflows.
          for (var i = 0; i < tiles.length; i += 2)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tiles[i]),
                    const SizedBox(width: 12),
                    Expanded(child: tiles[i + 1]),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Where the Descent would open: the first level not seen or loved yet.
  static String _level(AppState s) {
    final ladder = descentFor(
      s,
      s.moods.firstOrNull ?? Mood.values.first,
      const {World.tv, World.manga, World.book},
    );
    if (ladder.isEmpty) return 'Pick a mood to start';
    final at = ladder.indexWhere((w) => !_done(s.reactionTo(w)));
    return at < 0
        ? 'You reached the bottom'
        : 'You’re on level ${at + 1} of ${ladder.length}';
  }

  static String _passport(AppState s) {
    final atlas = atlasOf(s);
    final stamped = atlas.values
        .where((ws) => ws.any((w) => _done(s.reactionTo(w))))
        .length;
    return stamped == 0
        ? '${atlas.length} countries'
        : '$stamped of ${atlas.length} countries stamped';
  }

  static bool _done(Reaction? r) => r == Reaction.seen || r == Reaction.loved;
}

class _WayTile extends StatelessWidget {
  const _WayTile({
    required this.how,
    required this.title,
    required this.body,
    required this.status,
    required this.color,
    required this.art,
    required this.onTap,
  });

  /// What you do there, in a word or two.
  final String how;
  final String title;
  final String body;

  /// Where you stand, from real numbers.
  final String status;
  final Color color;
  final CustomPainter Function(Color) art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = Color.alphaBlend(color.withValues(alpha: 0.22), Palette.bg);
    return Semantics(
      button: true,
      label: '$title. $body $status.',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Palette.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: color.withValues(alpha: 0.4)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Ink(
                height: 88,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [tint, Palette.surface],
                  ),
                ),
                child: CustomPaint(painter: art(color)),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 12, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        how,
                        style: TextStyle(
                          color: color,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 10),
                      Text(
                        status,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- The scenes ------------------------------------------------------------

abstract class _Art extends CustomPainter {
  const _Art(this.color);
  final Color color;

  Paint fill([double a = 1]) => Paint()..color = color.withValues(alpha: a);
  Paint line(double width, [double a = 1]) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color.withValues(alpha: a);

  /// A card centred on the canvas origin.
  void card(Canvas c, double w, double h, {double outline = 1}) {
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      const Radius.circular(7),
    );
    c
      ..drawRRect(r, Paint()..color = Palette.raised)
      ..drawRRect(r, line(1.6, outline));
  }

  @override
  bool shouldRepaint(_Art old) => old.color != color;
}

/// A fanned deck with a gem on top and a way to swipe on each side.
class _CardsArt extends _Art {
  const _CardsArt(super.color);

  @override
  void paint(Canvas c, Size z) {
    c
      ..save()
      ..translate(z.width / 2, z.height / 2 + 4);
    for (final (a, x, o) in [(-0.24, -15.0, 0.35), (0.24, 15.0, 0.35)]) {
      c
        ..save()
        ..translate(x, 3)
        ..rotate(a);
      card(c, 40, 56, outline: o);
      c.restore();
    }
    card(c, 42, 60);
    c.drawPath(
      Path()
        ..moveTo(0, -11)
        ..lineTo(9, 0)
        ..lineTo(0, 11)
        ..lineTo(-9, 0)
        ..close(),
      fill(),
    );
    for (final d in [-1.0, 1.0]) {
      c.drawPath(
        Path()
          ..moveTo(d * 50, -6)
          ..lineTo(d * 56, 0)
          ..lineTo(d * 50, 6),
        line(2.2, 0.8),
      );
    }
    c.restore();
  }
}

/// Two phones leaning together, with a match between them.
class _PhonesArt extends _Art {
  const _PhonesArt(super.color);

  @override
  void paint(Canvas c, Size z) {
    c
      ..save()
      ..translate(z.width / 2, z.height / 2 + 4);
    for (final d in [-1.0, 1.0]) {
      c
        ..save()
        ..translate(d * 27, 0)
        ..rotate(d * 0.16);
      card(c, 36, 60, outline: 0.75);
      c
        ..drawLine(const Offset(-4, 24), const Offset(4, 24), line(1.6, 0.6))
        ..restore();
    }
    c
      ..drawCircle(Offset.zero, 16, Paint()..color = Palette.bg)
      ..drawCircle(Offset.zero, 13.5, fill())
      ..drawPath(
        Path()
          ..moveTo(0, 7)
          ..cubicTo(-12, -1, -7, -9, 0, -3.5)
          ..cubicTo(7, -9, 12, -1, 0, 7),
        Paint()..color = Palette.bg,
      )
      ..restore();
  }
}

/// Steps going down, brighter the deeper they get.
class _StairsArt extends _Art {
  const _StairsArt(super.color);

  @override
  void paint(Canvas c, Size z) {
    const steps = 6, w = 20.0, drop = 10.0, first = 20.0;
    final left = (z.width - steps * w) / 2;
    final tread = Path()..moveTo(left, first);
    for (var i = 0; i < steps; i++) {
      final (x, y) = (left + i * w, first + i * drop);
      c.drawRect(Rect.fromLTRB(x, y, x + w, z.height), fill(0.06 + i * 0.07));
      tread.lineTo(x + w, y);
      if (i < steps - 1) tread.lineTo(x + w, y + drop);
    }
    c.drawPath(tread, line(2.4));
    // Someone at the top, about to start.
    c.drawCircle(Offset(left + w / 2, 11), 5, Paint()..color = Palette.text);
  }
}

/// A globe with a few places marked on it.
class _GlobeArt extends _Art {
  const _GlobeArt(super.color);

  @override
  void paint(Canvas c, Size z) {
    const r = 33.0;
    final m = Offset(z.width / 2, z.height / 2 + 4);
    c
      ..drawCircle(m, r, Paint()..color = Palette.raised)
      ..drawCircle(m, r, line(1.6));
    for (final w in [r * 0.8, r * 1.5]) {
      c.drawOval(
        Rect.fromCenter(center: m, width: w, height: r * 2),
        line(1, 0.45),
      );
    }
    for (final dy in [-15.0, 0.0, 15.0]) {
      final x = sqrt(r * r - dy * dy);
      c.drawLine(m + Offset(-x, dy), m + Offset(x, dy), line(1, 0.45));
    }
    for (final (x, y, big) in [(-12.0, -10.0, true), (14.0, 4.0, false)]) {
      final at = m + Offset(x, y);
      final s = big ? 6.0 : 4.5;
      c
        ..drawCircle(at, s + 2, Paint()..color = Palette.raised)
        ..drawCircle(at, s, fill());
    }
  }
}

/// A file with lines blacked out, stamped across.
class _FileArt extends _Art {
  const _FileArt(super.color);

  @override
  void paint(Canvas c, Size z) {
    c
      ..save()
      ..translate(z.width / 2, z.height / 2 + 4);
    card(c, 62, 68, outline: 0.5);
    for (final (y, a, b) in [
      (-22.0, -22.0, 8.0),
      (-11.0, -22.0, 22.0),
      (11.0, -22.0, 22.0),
      (22.0, -22.0, 2.0),
    ]) {
      c.drawLine(
        Offset(a, y),
        Offset(b, y),
        line(5, 0.28)..strokeCap = StrokeCap.butt,
      );
    }
    c.rotate(-0.2);
    final text = TextPainter(
      text: TextSpan(
        text: 'BANNED',
        style: TextStyle(
          color: color,
          fontSize: 17,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final stamp = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: text.width + 16,
        height: text.height + 6,
      ),
      const Radius.circular(5),
    );
    c
      ..drawRRect(stamp, Paint()..color = Palette.bg)
      ..drawRRect(stamp, line(2.2));
    text.paint(c, Offset(-text.width / 2 + 1, -text.height / 2));
    c.restore();
    text.dispose();
  }
}

/// A double helix.
class _HelixArt extends _Art {
  const _HelixArt(super.color);

  @override
  void paint(Canvas c, Size z) {
    const half = 58.0, amp = 22.0;
    final m = Offset(z.width / 2, z.height / 2 + 4);
    double y(double x, double phase) => amp * sin(x / half * pi * 1.5 + phase);
    for (var x = -half + 5; x < half; x += 9.6) {
      c.drawLine(
        m + Offset(x, y(x, 0)),
        m + Offset(x, y(x, pi)),
        line(1.4, 0.35),
      );
    }
    for (final (phase, a) in [(pi, 0.5), (0.0, 1.0)]) {
      final p = Path()..moveTo(m.dx - half, m.dy + y(-half, phase));
      for (var x = -half; x <= half; x += 2) {
        p.lineTo(m.dx + x, m.dy + y(x, phase));
      }
      c.drawPath(p, line(2.8, a));
    }
  }
}

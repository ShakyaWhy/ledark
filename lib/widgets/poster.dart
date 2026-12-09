import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';

/// A generated cover for a work. LeDark ships no studio artwork: each cover
/// is drawn from the title, its world colour and a seeded pattern.
class Poster extends StatelessWidget {
  const Poster(this.work, {super.key, this.big = false, this.showMeta = true});

  final Work work;
  final bool big;
  final bool showMeta;

  @override
  Widget build(BuildContext context) {
    final seed = work.id.codeUnits.fold<int>(
      7,
      (a, c) => (a * 31 + c) & 0x7fffffff,
    );
    final rnd = Random(seed);
    final hsl = HSLColor.fromColor(work.world.color);
    final hue = (hsl.hue + rnd.nextDouble() * 50 - 25) % 360;
    final top = HSLColor.fromAHSL(
      1,
      hue,
      0.55,
      0.30 + rnd.nextDouble() * 0.08,
    ).toColor();
    final mid = HSLColor.fromAHSL(1, (hue + 20) % 360, 0.45, 0.14).toColor();
    final radius = BorderRadius.circular(big ? 22 : 14);
    final t = Theme.of(context).textTheme;

    const shade = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Color(0xCC000000)],
          stops: [0.45, 1],
        ),
      ),
    );

    final generated = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(rnd.nextDouble() * 2 - 1, -1),
          end: const Alignment(0, 1),
          colors: [top, mid, Palette.bg],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _Pattern(seed, work.world.color)),
          shade,
          _overlay(t, withTitle: true),
        ],
      ),
    );

    // Real artwork when the backend has it; the generated cover shows while it
    // loads, offline, or if the image fails. Game art is a screenshot with no
    // title on it, so games keep the title text on top.
    final art = work.details?.poster;
    return ClipRRect(
      borderRadius: radius,
      child: art == null
          ? generated
          : Image.network(
              art,
              fit: BoxFit.cover,
              cacheWidth: big ? 700 : 360,
              errorBuilder: (_, _, _) => generated,
              frameBuilder: (_, image, frame, _) => frame == null
                  ? generated
                  : Stack(
                      fit: StackFit.expand,
                      children: [image, _overlay(t, withTitle: false)],
                    ),
            ),
    );
  }

  Widget _overlay(TextTheme t, {required bool withTitle}) {
    return Padding(
      padding: EdgeInsets.all(big ? 20 : 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showMeta)
            // Wraps instead of overflowing when both tags don't fit.
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                WorldTag(work.world, small: !big),
                if (work.isGem) GemTag(small: !big),
              ],
            ),
          const Spacer(),
          if (withTitle)
            Text(
              work.title.toUpperCase(),
              maxLines: big ? 3 : 3,
              overflow: TextOverflow.ellipsis,
              style: (big ? t.headlineMedium : t.titleSmall)?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                height: 0.98,
                letterSpacing: big ? -0.6 : -0.2,
              ),
            ),
          if (showMeta && withTitle) ...[
            SizedBox(height: big ? 8 : 4),
            Text(
              '${work.format} · ${work.year}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: (big ? t.bodyMedium : t.labelSmall)?.copyWith(
                color: Colors.white70,
                letterSpacing: 0.2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pattern extends CustomPainter {
  _Pattern(this.seed, this.tint);
  final int seed;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(seed);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 1.2;
    final w = size.width, h = size.height;
    switch (seed % 4) {
      case 0: // rings
        final c = Offset(
          w * (0.5 + rnd.nextDouble() * 0.5),
          h * rnd.nextDouble() * 0.5,
        );
        for (var r = 12.0; r < h * 1.4; r += 10 + rnd.nextDouble() * 6) {
          canvas.drawCircle(c, r, p);
        }
      case 1: // slashes
        for (var x = -h; x < w; x += 9 + rnd.nextDouble() * 8) {
          canvas.drawLine(Offset(x, h), Offset(x + h, 0), p);
        }
      case 2: // moon
        final fill = Paint()..color = tint.withValues(alpha: 0.22);
        final c = Offset(
          w * (0.55 + rnd.nextDouble() * 0.3),
          h * (0.2 + rnd.nextDouble() * 0.15),
        );
        canvas.drawCircle(c, w * 0.32, fill);
        canvas.drawCircle(
          c,
          w * 0.32,
          p..color = Colors.white.withValues(alpha: 0.12),
        );
      default: // grid of dots
        final dot = Paint()..color = Colors.white.withValues(alpha: 0.10);
        final step = 12.0 + rnd.nextInt(6);
        for (var y = step; y < h * 0.7; y += step) {
          for (var x = step; x < w; x += step) {
            canvas.drawCircle(Offset(x, y), 1.1, dot);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_Pattern old) => old.seed != seed;
}

class WorldTag extends StatelessWidget {
  const WorldTag(this.world, {super.key, this.small = false});
  final World world;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 6 : 9,
        vertical: small ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: world.color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(world.icon, size: small ? 11 : 14, color: world.color),
          SizedBox(width: small ? 4 : 6),
          Text(
            world.label.toUpperCase(),
            style: TextStyle(
              fontSize: small ? 8.5 : 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// A tappable poster with a fixed 2:3 shape.
class PosterTile extends StatelessWidget {
  const PosterTile(
    this.work, {
    super.key,
    required this.onTap,
    this.width,
    this.showMeta = true,
  });
  final Work work;
  final VoidCallback onTap;
  final double? width;

  /// Off for small tiles, where the world and gem tags don't fit.
  final bool showMeta;

  @override
  Widget build(BuildContext context) {
    final tile = AspectRatio(
      aspectRatio: 2 / 3,
      child: Material(
        color: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Poster(work, showMeta: showMeta),
            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(onTap: onTap),
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      button: true,
      label: '${work.title}, ${work.world.label}, ${work.year}',
      child: width == null ? tile : SizedBox(width: width, child: tile),
    );
  }
}

/// Marks a little-known, highly rated title.
class GemTag extends StatelessWidget {
  const GemTag({super.key, this.small = false});
  final bool small;

  static const color = Color(0xFF7FD6E8);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Hidden gem',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: small ? 5 : 8,
          vertical: small ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.8)),
        ),
        child: Text(
          small ? '◆ GEM' : '◆ HIDDEN GEM',
          style: TextStyle(
            fontSize: small ? 8.5 : 10.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
            color: color,
          ),
        ),
      ),
    );
  }
}

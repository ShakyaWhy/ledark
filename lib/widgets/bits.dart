import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/theme.dart';

/// The LeDark logo: the Eclipse mark and the name. [size] is the name's size.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 26, this.showMark = true});
  final double size;
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'LeDark',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showMark) ...[
            EclipseMark(size: size * 1.2),
            SizedBox(width: size * 0.36),
          ],
          Text.rich(
            const TextSpan(
              children: [
                TextSpan(
                  text: 'Le',
                  style: TextStyle(fontStyle: FontStyle.italic),
                ),
                TextSpan(
                  text: 'Dark',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            style: TextStyle(
              fontFamily: Palette.display,
              color: Palette.text,
              fontSize: size,
              letterSpacing: size * -0.03,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// A moon in its own shadow with one ember left in it. [size] is its height.
/// Same numbers as tool/brand.py, which draws the icons and logo files.
class EclipseMark extends StatelessWidget {
  const EclipseMark({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size / 2 * (1 + _EclipsePainter.right), size),
    painter: const _EclipsePainter(),
  );
}

class _EclipsePainter extends CustomPainter {
  const _EclipsePainter();
  static const _shadowX = 0.52, _shadowR = 0.86;
  static const _dot = Offset(0.503, -0.501), _dotR = 0.11;
  static const right = 0.613;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    final c = Offset(r, r);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: r)),
        Path()..addOval(
          Rect.fromCircle(
            center: c + Offset(_shadowX * r, 0),
            radius: _shadowR * r,
          ),
        ),
      ),
      Paint()..color = Palette.text,
    );
    canvas.drawCircle(c + _dot * r, _dotR * r, Paint()..color = Palette.blood);
  }

  @override
  bool shouldRepaint(_EclipsePainter old) => false;
}

class MoodChip extends StatelessWidget {
  const MoodChip(
    this.mood, {
    super.key,
    this.selected = false,
    this.onTap,
    this.dense = false,
  });
  final Mood mood;
  final bool selected;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final chip = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 10 : 14,
        vertical: dense ? 6 : 10,
      ),
      decoration: BoxDecoration(
        color: selected
            ? Palette.blood.withValues(alpha: 0.16)
            : Palette.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: selected ? Palette.blood : Palette.line,
          width: selected ? 1.4 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(mood.emoji, style: TextStyle(fontSize: dense ? 12 : 15)),
          SizedBox(width: dense ? 5 : 7),
          Text(
            mood.label,
            style: TextStyle(
              fontSize: dense ? 12 : 14,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? Palette.text : Palette.muted,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: chip,
      ),
    );
  }
}

/// Five-bar maturity readout, each 1-10.
class MaturityBars extends StatelessWidget {
  const MaturityBars(this.work, {super.key});
  final Work work;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final b in Bar.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Semantics(
              label: '${b.label} ${work.level(b)} out of 10',
              excludeSemantics: true,
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(
                      b.label,
                      style: const TextStyle(
                        color: Palette.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Expanded(child: _Segments(work.level(b))),
                  SizedBox(
                    width: 34,
                    child: Text(
                      '${work.level(b)}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Palette.level(work.level(b)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Segments extends StatelessWidget {
  const _Segments(this.value);
  final int value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= 10; i++)
          Expanded(
            child: Container(
              height: 10,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: i <= value ? Palette.level(value) : Palette.raised,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    );
  }
}

/// Compact peak-level pill, e.g. "18+ · 9".
class HeatPill extends StatelessWidget {
  const HeatPill(this.work, {super.key});
  final Work work;

  @override
  Widget build(BuildContext context) {
    final c = Palette.level(work.peak);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: c.withValues(alpha: 0.5)),
      ),
      child: Text(
        'HEAT ${work.peak}',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
          color: c,
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: Palette.muted),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: Palette.faint),
          const SizedBox(height: 14),
          Text(title, style: t.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            body,
            style: t.bodyMedium?.copyWith(color: Palette.muted),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

/// TV & movies: the official age rating from TMDB, for the user's country or
/// the US rating marked "US". Other worlds still show LeDark's editorial heat.
class RatingBadge extends StatelessWidget {
  const RatingBadge(this.work, {super.key});
  final Work work;

  @override
  Widget build(BuildContext context) {
    if (work.world != World.tv) return HeatPill(work);
    final country = AppScope.of(context).country;
    final r = work.officialRating(country);
    if (r == null) return const SizedBox.shrink();
    return CertBadge(
      r.label,
      country: r.country == country.code ? null : r.country,
    );
  }
}

class CertBadge extends StatelessWidget {
  const CertBadge(this.label, {super.key, this.country});
  final String label;

  /// Set when the rating is from another country than the user's.
  final String? country;

  static const _adult = {
    'TV-MA',
    'R',
    'NC-17',
    'A',
    '18',
    '18+',
    '18A',
    'R18+',
    'X',
    'R21',
  };

  @override
  Widget build(BuildContext context) {
    final c = _adult.contains(label) ? Palette.blood : Palette.muted;
    return Semantics(
      label: 'Rated $label${country != null ? ' in $country' : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: c, width: 1.4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
                color: c,
              ),
            ),
            if (country != null) ...[
              const SizedBox(width: 4),
              Text(
                country!,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Palette.faint,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Why this" — one line on why a title was picked for you.
class WhyLine extends StatelessWidget {
  const WhyLine(this.text, {super.key, this.maxLines = 3});
  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 15,
            color: Palette.blood,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Palette.text,
              fontSize: 13,
              height: 1.35,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ],
    );
  }
}

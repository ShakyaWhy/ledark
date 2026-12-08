import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../../widgets/trailer.dart';
import '../detail/detail_screen.dart';

/// Five movie trailers picked for tonight, ranked like everything else
/// (mood, taste, gems, your services), HD uploads first, nothing you've seen.
List<Work> trailerBouquet(AppState s, {int size = 5}) {
  final pool = s.catalog.works.where(
    (w) => w.isMovie && s.visible(w) && s.fresh(w) && Trailer.of(w) != null,
  );
  final r = s.recommender(
    moodsOverride: s.checkedInTonight ? {s.checkInMood!} : null,
  );
  final ranked = [
    for (final w in pool) (w, r.score(w) + (Trailer.of(w)!.isHd ? 0.5 : 0)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (w, _) in ranked.take(size)) w];
}

class TrailerBouquet extends StatelessWidget {
  const TrailerBouquet({super.key});

  @override
  Widget build(BuildContext context) {
    final picks = trailerBouquet(AppScope.of(context));
    if (picks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionLabel('▶  Trailer bouquet — 5 for tonight'),
        // A new set of picks (moods changed) restarts the stack.
        _SwipeStack(key: ValueKey(picks.map((w) => w.id).join()), works: picks),
      ],
    );
  }
}

class _SwipeStack extends StatefulWidget {
  const _SwipeStack({super.key, required this.works});
  final List<Work> works;

  @override
  State<_SwipeStack> createState() => _SwipeStackState();
}

class _SwipeStackState extends State<_SwipeStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this);
  int _index = 0;
  double _dx = 0; // drag offset of the top card
  double _width = 1;

  int get _n => widget.works.length;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  /// Animates the top card's offset to [target], then runs [then].
  Future<void> _animateTo(
    double target, {
    VoidCallback? then,
    Curve curve = Curves.easeOutCubic,
  }) async {
    final from = _dx;
    _anim.duration = Duration(
      milliseconds: (180 + (target - from).abs() / _width * 220).round(),
    );
    final tween = Tween(
      begin: from,
      end: target,
    ).chain(CurveTween(curve: curve));
    void tick() => setState(() => _dx = tween.evaluate(_anim));
    _anim.addListener(tick);
    await _anim.forward(from: 0);
    _anim.removeListener(tick);
    then?.call();
  }

  void _next() {
    HapticFeedback.selectionClick();
    _animateTo(
      -_width * 1.4,
      then: () => setState(() {
        _index = (_index + 1) % _n;
        _dx = 0;
      }),
    );
  }

  void _previous() {
    HapticFeedback.selectionClick();
    // Bring the previous card in from the left.
    setState(() {
      _index = (_index - 1 + _n) % _n;
      _dx = -_width * 1.4;
    });
    _animateTo(0);
  }

  void _onEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (_dx < -_width * 0.25 || v < -700) {
      _next();
    } else if (_dx > _width * 0.25 || v > 700) {
      _previous();
    } else {
      _animateTo(0, curve: Curves.elasticOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        _width = box.maxWidth;
        final progress = (_dx.abs() / (_width * 0.6)).clamp(0.0, 1.0);
        final top = widget.works[_index];
        final behind = widget.works[(_index + 1) % _n];
        final behind2 = widget.works[(_index + 2) % _n];
        return Column(
          children: [
            SizedBox(
              height: _cardHeight(_width - 40) + 30,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Third card peeks out a little; second grows into place as you drag.
                  _layer(behind2, depth: 2 - progress),
                  _layer(behind, depth: 1 - progress),
                  Positioned(
                    left: 20,
                    right: 20,
                    top: 0,
                    child: GestureDetector(
                      onHorizontalDragUpdate: (d) =>
                          setState(() => _dx += d.delta.dx),
                      onHorizontalDragEnd: _onEnd,
                      onTap: () => TrailerPage.open(context, top),
                      child: Transform.translate(
                        offset: Offset(_dx, 0),
                        child: Transform.rotate(
                          angle: _dx / _width * 0.18,
                          alignment: Alignment.bottomCenter,
                          child: _TrailerCard(top),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Row(
                children: [
                  for (var i = 0; i < _n; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: i == _index ? 18 : 6,
                      height: 6,
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        color: i == _index ? Palette.blood : Palette.line,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  const Spacer(),
                  Semantics(
                    button: true,
                    label: 'Next trailer',
                    child: TextButton.icon(
                      onPressed: _next,
                      icon: const Icon(
                        Icons.swipe_left_rounded,
                        size: 18,
                        color: Palette.muted,
                      ),
                      label: Text(
                        '${_index + 1} of $_n · swipe left',
                        style: const TextStyle(color: Palette.muted),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// A card behind the top one: smaller and lower the deeper it sits.
  Widget _layer(Work w, {required double depth}) {
    final d = depth.clamp(0.0, 2.0);
    return Positioned(
      left: 20,
      right: 20,
      top: 14.0 * d,
      child: IgnorePointer(
        // Scaled from the bottom so each card behind peeks out underneath.
        child: Transform.scale(
          scale: 1 - 0.05 * d,
          alignment: Alignment.bottomCenter,
          child: Opacity(opacity: max(0, 1 - 0.35 * d), child: _TrailerCard(w)),
        ),
      ),
    );
  }

  static double _cardHeight(double w) => w * 9 / 16 + 112;
}

class _TrailerCard extends StatelessWidget {
  const _TrailerCard(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    final t = Trailer.of(work)!;
    return Container(
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Palette.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x88000000),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TrailerThumb(t, radius: 14),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        work.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 19,
                        ),
                      ),
                    ),
                    RatingBadge(work),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${work.year} · ${work.by}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Palette.muted, fontSize: 13),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 26,
                  child: Row(
                    children: [
                      if (work.isGem) ...[
                        const GemTag(small: true),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          work.moods
                              .take(2)
                              .map((m) => '${m.emoji} ${m.label}')
                              .join('   '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Palette.muted,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Details',
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: Palette.muted,
                        ),
                        onPressed: () => openWork(context, work),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

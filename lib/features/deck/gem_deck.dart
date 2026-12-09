import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/taste.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';

/// Hidden gems you haven't reacted to, best for you first.
List<Work> deckFor(AppState s) => s.recommender().rank(
  s.catalog.works.where(
    (w) =>
        w.isGem &&
        s.visible(w) &&
        s.reactionTo(w) == null &&
        s.list[w.id] == null,
  ),
);

enum _Swipe { keep, nope, seen }

/// Swipe right to keep, left for not for me, up for seen it.
class GemDeckScreen extends StatefulWidget {
  const GemDeckScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const GemDeckScreen()));

  @override
  State<GemDeckScreen> createState() => _GemDeckScreenState();
}

class _GemDeckScreenState extends State<GemDeckScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this);
  List<Work>? _deck;
  int _index = 0;
  Offset _drag = Offset.zero;
  Size _size = const Size(1, 1);
  (Work, _Swipe)? _last;

  /// The swipe demo: which gesture it is showing, or null when idle.
  _Swipe? _coach;
  bool _coaching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_deck == null) {
      final s = AppScope.read(context);
      _deck = deckFor(s);
      if (!s.deckCoached && _deck!.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _demo();
        });
      }
    }
  }

  /// Moves the top card right, left and up in turn, naming what each
  /// swipe does. Any tap stops it.
  Future<void> _demo() async {
    if (_coaching || _deck!.length <= _index) return;
    setState(() => _coaching = true);
    AppScope.read(context).markDeckCoached();
    final w = _size.width, h = _size.height;
    try {
      for (final (step, to) in [
        (_Swipe.keep, Offset(w * 0.36, 0)),
        (_Swipe.nope, Offset(-w * 0.36, 0)),
        (_Swipe.seen, Offset(0, -h * 0.2)),
      ]) {
        if (!_coaching) break;
        setState(() => _coach = step);
        await _glide(to, 650, Curves.easeOutCubic);
        await Future<void>.delayed(const Duration(milliseconds: 1300));
        if (!_coaching) break;
        await _glide(Offset.zero, 420, Curves.easeInOutCubic);
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    } on TickerCanceled {
      // Stopped by a tap.
    }
    if (mounted) _stopDemo();
  }

  void _stopDemo() {
    if (!_coaching) return;
    _anim.stop();
    setState(() {
      _coaching = false;
      _coach = null;
      _drag = Offset.zero;
    });
  }

  Future<void> _glide(Offset to, int ms, Curve curve) async {
    final t = Tween(begin: _drag, end: to).chain(CurveTween(curve: curve));
    _anim.duration = Duration(milliseconds: ms);
    void tick() => setState(() => _drag = t.evaluate(_anim));
    _anim.addListener(tick);
    try {
      await _anim.forward(from: 0).orCancel;
    } finally {
      _anim.removeListener(tick);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _fly(Offset to) async {
    final from = _drag;
    _anim.duration = const Duration(milliseconds: 260);
    final t = Tween(
      begin: from,
      end: to,
    ).chain(CurveTween(curve: Curves.easeOutCubic));
    void tick() => setState(() => _drag = t.evaluate(_anim));
    _anim.addListener(tick);
    await _anim.forward(from: 0);
    _anim.removeListener(tick);
  }

  Future<void> _decide(_Swipe d) async {
    final deck = _deck!;
    if (_index >= deck.length) return;
    _stopDemo();
    final w = deck[_index];
    HapticFeedback.mediumImpact();
    await _fly(switch (d) {
      _Swipe.keep => Offset(_size.width * 1.5, _drag.dy),
      _Swipe.nope => Offset(-_size.width * 1.5, _drag.dy),
      _Swipe.seen => Offset(_drag.dx, -_size.height * 1.2),
    });
    if (!mounted) return;
    final s = AppScope.read(context);
    switch (d) {
      case _Swipe.keep:
        await s.setStatus(w, ListStatus.want);
      case _Swipe.nope:
        await s.react(w, Reaction.nope);
      case _Swipe.seen:
        await s.react(w, Reaction.seen);
    }
    setState(() {
      _last = (w, d);
      _index++;
      _drag = Offset.zero;
    });
  }

  Future<void> _undo() async {
    final last = _last;
    if (last == null) return;
    final s = AppScope.read(context);
    final (w, d) = last;
    if (d == _Swipe.keep) {
      await s.setStatus(w, null);
    } else {
      await s.react(w, null);
    }
    setState(() {
      _index = max(0, _index - 1);
      _last = null;
    });
  }

  void _onEnd(DragEndDetails e) {
    final v = e.velocity.pixelsPerSecond;
    if (_drag.dy < -_size.height * 0.18 || v.dy < -900) {
      _decide(_Swipe.seen);
    } else if (_drag.dx > _size.width * 0.25 || v.dx > 800) {
      _decide(_Swipe.keep);
    } else if (_drag.dx < -_size.width * 0.25 || v.dx < -800) {
      _decide(_Swipe.nope);
    } else {
      _fly(Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deck = _deck!;
    final left = deck.length - _index;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gem deck'),
        actions: [
          if (left > 0)
            IconButton(
              tooltip: 'How to swipe',
              onPressed: _coaching ? _stopDemo : _demo,
              icon: const Icon(Icons.help_outline_rounded),
            ),
          if (_last != null)
            TextButton.icon(
              onPressed: _undo,
              icon: const Icon(Icons.undo_rounded, size: 18),
              label: const Text('Undo'),
            ),
        ],
      ),
      body: SafeArea(
        child: left <= 0
            ? EmptyNote(
                icon: Icons.diamond_outlined,
                title: 'Deck cleared',
                body: 'You have been through every gem we have for you. New ones arrive with each catalogue update.',
                action: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to tonight'),
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      '$left gems left · tap a card for details',
                      style: const TextStyle(
                        color: Palette.muted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        _size = box.biggest;
                        final progress = (_drag.distance / (_size.width * 0.5))
                            .clamp(0.0, 1.0);
                        return Stack(
                          children: [
                            if (_index + 1 < deck.length)
                              Positioned.fill(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    8,
                                    20,
                                    8,
                                  ),
                                  child: Transform.scale(
                                    scale: 0.94 + 0.06 * progress,
                                    child: Opacity(
                                      opacity: 0.6 + 0.4 * progress,
                                      child: IgnorePointer(
                                        child: _GemCard(deck[_index + 1]),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Positioned.fill(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  8,
                                  20,
                                  8,
                                ),
                                child: GestureDetector(
                                  onPanUpdate: (d) =>
                                      setState(() => _drag += d.delta),
                                  onPanEnd: _onEnd,
                                  onTap: () => openWork(context, deck[_index]),
                                  child: Transform.translate(
                                    offset: _drag,
                                    child: Transform.rotate(
                                      angle: _drag.dx / _size.width * 0.25,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          _GemCard(deck[_index]),
                                          _Stamp(
                                            'KEEP',
                                            const Color(0xFF5CCB8A),
                                            (_drag.dx / 120).clamp(0.0, 1.0),
                                            Alignment.topLeft,
                                            -0.3,
                                          ),
                                          _Stamp(
                                            'NOPE',
                                            Palette.blood,
                                            (-_drag.dx / 120).clamp(0.0, 1.0),
                                            Alignment.topRight,
                                            0.3,
                                          ),
                                          _Stamp(
                                            'SEEN IT',
                                            const Color(0xFF7FD6E8),
                                            (-_drag.dy / 120).clamp(0.0, 1.0),
                                            Alignment.bottomCenter,
                                            0,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (_coaching)
                              Positioned.fill(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: _stopDemo,
                                  child: _CoachLayer(_coach, _drag),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _RoundAction(
                          Icons.close_rounded,
                          'Not for me',
                          Palette.blood,
                          () => _decide(_Swipe.nope),
                        ),
                        _RoundAction(
                          Icons.visibility_outlined,
                          'Seen it',
                          const Color(0xFF7FD6E8),
                          () => _decide(_Swipe.seen),
                          small: true,
                        ),
                        _RoundAction(
                          Icons.bookmark_add_rounded,
                          'Keep',
                          const Color(0xFF5CCB8A),
                          () => _decide(_Swipe.keep),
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

class _GemCard extends StatelessWidget {
  const _GemCard(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Palette.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Poster(work, big: true)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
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
                          fontSize: 20,
                        ),
                      ),
                    ),
                    RatingBadge(work),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${work.format} · ${work.year} · ${work.by}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Palette.muted, fontSize: 13),
                ),
                const SizedBox(height: 8),
                WhyLine(s.why(work), maxLines: 2),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp(this.text, this.color, this.opacity, this.alignment, this.angle);
  final String text;
  final Color color;
  final double opacity;
  final Alignment alignment;
  final double angle;

  @override
  Widget build(BuildContext context) {
    if (opacity <= 0) return const SizedBox.shrink();
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Opacity(
          opacity: opacity,
          child: Transform.rotate(
            angle: angle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                border: Border.all(color: color, width: 4),
                borderRadius: BorderRadius.circular(10),
                color: Colors.black.withValues(alpha: 0.35),
              ),
              child: Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction(
    this.icon,
    this.label,
    this.color,
    this.onTap, {
    this.small = false,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final d = small ? 54.0 : 66.0;
    final circle = Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Palette.surface,
        shape: CircleBorder(
          side: BorderSide(color: color.withValues(alpha: 0.6), width: 1.5),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: d,
            height: d,
            child: Icon(icon, color: color, size: small ? 24 : 30),
          ),
        ),
      ),
    );
    return SizedBox(
      width: 96,
      height: 66 + 26,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          circle,
          const SizedBox(height: 6),
          ExcludeSemantics(
            child: Text(
              label,
              style: const TextStyle(color: Palette.muted, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dims the deck, follows the card with a finger, and says what the
/// current swipe does.
class _CoachLayer extends StatelessWidget {
  const _CoachLayer(this.step, this.drag);
  final _Swipe? step;
  final Offset drag;

  @override
  Widget build(BuildContext context) {
    final (IconData arrow, String head, String body, Color color) =
        switch (step) {
          _Swipe.keep => (
            Icons.arrow_forward_rounded,
            'Swipe right to keep',
            'It goes to My List for later.',
            const Color(0xFF5CCB8A),
          ),
          _Swipe.nope => (
            Icons.arrow_back_rounded,
            'Swipe left if it’s not for you',
            'You’ll see fewer picks like it.',
            Palette.blood,
          ),
          _Swipe.seen => (
            Icons.arrow_upward_rounded,
            'Swipe up if you’ve seen it',
            'We skip it and learn your taste.',
            const Color(0xFF7FD6E8),
          ),
          null => (
            Icons.swipe_rounded,
            'Swipe the card',
            '',
            Palette.muted,
          ),
        };
    return Stack(
      children: [
        // The finger rides along with the card.
        Center(
          child: Transform.translate(
            offset: drag + const Offset(0, 40),
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.touch_app_rounded,
                color: Colors.white,
                size: 40,
              ),
            ),
          ),
        ),
        Align(
          // Up-swipes stamp the card's foot, so that caption goes on top.
          alignment: Alignment(0, step == _Swipe.seen ? -0.55 : 0.62),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Container(
              key: ValueKey(step),
              margin: const EdgeInsets.symmetric(horizontal: 36),
              padding: const EdgeInsets.fromLTRB(16, 12, 18, 12),
              decoration: BoxDecoration(
                color: const Color(0xEE0B0B0F),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: color.withValues(alpha: 0.8)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(arrow, color: color, size: 28),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          head,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        if (body.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            body,
                            style: const TextStyle(
                              color: Colors.white,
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
          ),
        ),
        const Align(
          alignment: Alignment(0, 0.95),
          child: Text(
            'Tap anywhere to skip',
            style: TextStyle(color: Palette.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

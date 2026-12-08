import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/taste.dart';
import '../core/theme.dart';
import '../features/detail/detail_screen.dart';
import 'poster.dart';

/// Loved / Seen / Not for me. Every tap teaches the app your taste.
class ReactionBar extends StatelessWidget {
  const ReactionBar(this.work, {super.key, this.compact = false});
  final Work work;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final current = s.reactionTo(work);
    return Row(
      children: [
        for (final r in Reaction.values) ...[
          if (r != Reaction.values.first) const SizedBox(width: 8),
          Expanded(
            child: _ReactionButton(
              reaction: r,
              selected: current == r,
              compact: compact,
              onTap: () async {
                HapticFeedback.lightImpact();
                final next = current == r ? null : r;
                await s.react(work, next);
                if (next == Reaction.loved && context.mounted) {
                  await showAfterglow(context, work);
                }
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _ReactionButton extends StatelessWidget {
  const _ReactionButton({
    required this.reaction,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });
  final Reaction reaction;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = switch (reaction) {
      Reaction.loved => Palette.blood,
      Reaction.seen => const Color(0xFF7FD6E8),
      Reaction.nope => Palette.muted,
    };
    return Semantics(
      button: true,
      selected: selected,
      label: reaction.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(vertical: compact ? 8 : 11),
          decoration: BoxDecoration(
            color: selected ? c.withValues(alpha: 0.18) : Palette.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? c : Palette.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                reaction.emoji,
                style: TextStyle(fontSize: compact ? 15 : 18, color: c),
              ),
              const SizedBox(height: 2),
              Text(
                reaction.label,
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Palette.text : Palette.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a loved title leads to: the other realm first (watched it? read
/// this), ranked by your taste with the loved title's moods as the mood.
List<Work> afterglowFor(AppState s, Work loved, {int n = 3}) {
  final curated = {for (final id in loved.related) id};
  final pool = s.catalog.works.where(
    (w) =>
        w.id != loved.id &&
        s.visible(w) &&
        s.fresh(w) &&
        (curated.contains(w.id) ||
            w.moods.any(loved.moods.contains) ||
            w.tags.any((t) => loved.tags.contains(t) && t != 'police')),
  );
  final r = s.recommender(moodsOverride: loved.moods.toSet());
  double bonus(Work w) =>
      (curated.contains(w.id) ? 3 : 0) +
      (w.world.realm != loved.world.realm ? 2 : 0);
  final ranked = [for (final w in pool) (w, r.score(w) + bonus(w))]
    ..sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (w, _) in ranked.take(n)) w];
}

Future<void> showAfterglow(BuildContext context, Work loved) {
  final s = AppScope.read(context);
  final next = afterglowFor(s, loved);
  if (next.isEmpty) return Future.value();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'AFTERGLOW',
              style: Theme.of(ctx).textTheme.labelSmall
                  ?.copyWith(color: Palette.blood),
            ),
            const SizedBox(height: 6),
            Text(
              'You loved ${loved.title}. Where it leads:',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            for (final w in next)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.pop(ctx);
                    openWork(context, w);
                  },
                  child: Row(
                    children: [
                      SizedBox(
                        width: 52,
                        child: AspectRatio(
                          aspectRatio: 2 / 3,
                          child: Poster(w, showMeta: false),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${w.world.verb.toUpperCase()} · ${w.world.label.toUpperCase()}',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                color: w.world.color,
                              ),
                            ),
                            Text(
                              w.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              w.vibe,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Palette.muted,
                                fontSize: 12.5,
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
    ),
  );
}

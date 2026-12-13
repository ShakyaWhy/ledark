import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/taste.dart';
import '../../core/theme.dart';
import '../../widgets/poster.dart';
import '../detail/detail_screen.dart';

/// The Descent: ten steps from the mildest to the most intense title in a
/// mood, ordered by LeDark's violence / sex / gore bars. Mark a level seen to
/// unlock the next; "not for me" swaps it for the next closest title.
class DescentScreen extends StatefulWidget {
  const DescentScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const DescentScreen()));

  @override
  State<DescentScreen> createState() => _DescentScreenState();
}

const _levels = 10;

int intensity(Work w) => Bar.values.fold(0, (a, b) => a + w.level(b));

/// The ladder for [mood] in [worlds]: up to ten titles spread evenly from
/// mildest to most intense. Titles marked "not for me" drop out.
List<Work> descentFor(AppState s, Mood mood, Set<World> worlds) {
  final pool =
      s.catalog.works
          .where(
            (w) =>
                worlds.contains(w.world) &&
                w.moods.contains(mood) &&
                s.visible(w) &&
                s.reactionTo(w) != Reaction.nope,
          )
          .toList()
        ..sort((a, b) {
          final c = intensity(a).compareTo(intensity(b));
          return c != 0 ? c : a.peak.compareTo(b.peak);
        });
  if (pool.length <= _levels) return pool;
  return [
    for (var i = 0; i < _levels; i++)
      pool[(i * (pool.length - 1) / (_levels - 1)).round()],
  ];
}

class _DescentScreenState extends State<DescentScreen> {
  Mood? _mood;
  Set<World> _worlds = {World.tv, World.manga, World.book};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mood ??= AppScope.read(context).moods.firstOrNull ?? Mood.values.first;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final mood = _mood!;
    final ladder = descentFor(s, mood, _worlds);
    bool done(Work w) {
      final r = s.reactionTo(w);
      return r == Reaction.seen || r == Reaction.loved;
    }

    var current = ladder.indexWhere((w) => !done(w));
    if (current < 0) current = ladder.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('The Descent'),
        actions: [
          if (ladder.isNotEmpty)
            IconButton(
              tooltip: 'Share your level',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(
                    text:
                        'I’m on level ${current.clamp(1, ladder.length)} of ${ladder.length} '
                        'of the ${mood.label} Descent on LeDark. How far down can you go?',
                  ),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied. Paste it anywhere.')),
                );
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              'From the mildest to the most extreme, by our violence, sex and gore scores. See a level to unlock the next.',
              style: TextStyle(color: Palette.muted, height: 1.4),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final m in s.catalog.activeMoods)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${m.emoji} ${m.label}'),
                      selected: m == mood,
                      onSelected: (_) => setState(() => _mood = m),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'all', label: Text('Everything')),
                ButtonSegment(value: 'screen', label: Text('Watch')),
                ButtonSegment(value: 'read', label: Text('Read')),
              ],
              selected: {
                _worlds.length == 3
                    ? 'all'
                    : _worlds.contains(World.tv)
                    ? 'screen'
                    : 'read',
              },
              onSelectionChanged: (v) => setState(
                () => _worlds = switch (v.first) {
                  'screen' => {World.tv},
                  'read' => {World.manga, World.book},
                  _ => {World.tv, World.manga, World.book},
                },
              ),
            ),
          ),
          if (ladder.length < 3)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Text(
                'Not enough titles here within your comfort limits. Try another mood or “Everything”.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.muted),
              ),
            )
          else ...[
            if (current >= ladder.length)
              const _Bottom()
            else
              _Current(ladder[current], current + 1, ladder.length),
            for (var i = 0; i < ladder.length; i++)
              _Rung(
                work: ladder[i],
                level: i + 1,
                state: i < current
                    ? _RungState.done
                    : i == current
                    ? _RungState.current
                    : _RungState.locked,
              ),
          ],
        ],
      ),
    );
  }
}

class _Current extends StatelessWidget {
  const _Current(this.work, this.level, this.of);
  final Work work;
  final int level;
  final int of;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Palette.blood.withValues(alpha: 0.6)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PosterTile(
            work,
            width: 96,
            showMeta: false,
            onTap: () => openWork(context, work),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LEVEL $level OF $of',
                  style: const TextStyle(
                    color: Palette.blood,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  work.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                  ),
                ),
                Text(
                  '${work.format} · ${work.year}',
                  style: const TextStyle(color: Palette.muted, fontSize: 13),
                ),
                const SizedBox(height: 6),
                _Scores(work),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: () => s.react(work, Reaction.seen),
                      child: const Text('Done it'),
                    ),
                    TextButton(
                      onPressed: () => s.react(work, Reaction.nope),
                      child: const Text('Swap it'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Bottom extends StatelessWidget {
  const _Bottom();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: Text(
        'You reached the bottom. Few people do.',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
    );
  }
}

enum _RungState { done, current, locked }

class _Rung extends StatelessWidget {
  const _Rung({required this.work, required this.level, required this.state});
  final Work work;
  final int level;
  final _RungState state;

  @override
  Widget build(BuildContext context) {
    final locked = state == _RungState.locked;
    final color = switch (state) {
      _RungState.done => const Color(0xFF5CCB8A),
      _RungState.current => Palette.blood,
      _RungState.locked => Palette.faint,
    };
    return InkWell(
      onTap: locked ? null : () => openWork(context, work),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(
                '$level',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                ),
              ),
            ),
            SizedBox(
              width: 40,
              height: 60,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: locked
                    ? ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                        child: Poster(work, showMeta: false),
                      )
                    : Poster(work, showMeta: false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    locked ? 'Locked' : work.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: locked ? Palette.faint : null,
                    ),
                  ),
                  const SizedBox(height: 3),
                  _Scores(work),
                ],
              ),
            ),
            Icon(
              switch (state) {
                _RungState.done => Icons.check_circle_rounded,
                _RungState.current => Icons.arrow_back_rounded,
                _RungState.locked => Icons.lock_outline_rounded,
              },
              color: color,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _Scores extends StatelessWidget {
  const _Scores(this.work);
  final Work work;

  @override
  Widget build(BuildContext context) {
    return Text(
      [for (final b in Bar.values) '${b.label} ${work.level(b)}'].join(' · '),
      style: const TextStyle(color: Palette.muted, fontSize: 12),
    );
  }
}

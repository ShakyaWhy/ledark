import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import 'reveal_screen.dart';

/// Each mood's atmosphere: a line and two colours for its card.
const moodFeel = <Mood, (String, Color, Color)>{
  Mood.darkAddictive: (
    "Can't stop now. One more episode.",
    Color(0xFF3A0D14),
    Color(0xFF0E0A10),
  ),
  Mood.mindBending: (
    'Twists, puzzles, unreliable everything.',
    Color(0xFF14204A),
    Color(0xFF0A0C18),
  ),
  Mood.slowCrime: (
    'Smoke, patience, and a case that bites.',
    Color(0xFF3B2A12),
    Color(0xFF0F0C08),
  ),
  Mood.horror: (
    "Lights off. Something's coming.",
    Color(0xFF4A0A0A),
    Color(0xFF080506),
  ),
  Mood.darkRomance: (
    "Love that probably isn't good for you.",
    Color(0xFF4A1030),
    Color(0xFF10070C),
  ),
  Mood.darkFantasy: (
    'Swords, gods and grim kingdoms.',
    Color(0xFF16352A),
    Color(0xFF070F0C),
  ),
  Mood.wickedComedy: (
    'Laugh, then feel slightly bad about it.',
    Color(0xFF3F3410),
    Color(0xFF0F0D06),
  ),
  Mood.raunchyComedy: (
    'Filthy jokes, worse decisions.',
    Color(0xFF4A2112),
    Color(0xFF110906),
  ),
  Mood.nonsenseComedy: (
    'Idiots with a plan. The plan is bad.',
    Color(0xFF2C3D12),
    Color(0xFF0B0F06),
  ),
  Mood.raunchyAnimation: (
    'Cartoons that were never for kids.',
    Color(0xFF12394A),
    Color(0xFF060D11),
  ),
  Mood.darkThriller: (
    'Nobody supernatural. Just people.',
    Color(0xFF232A33),
    Color(0xFF08090C),
  ),
  Mood.darkestTwist: (
    "You'll wish you hadn't worked it out.",
    Color(0xFF321045),
    Color(0xFF0C0710),
  ),
};

/// How long tonight is. Decides what the reveal can be.
enum NightLength {
  episode('episode', 'One episode', 'About an hour', Icons.tv_rounded),
  movie('movie', 'A movie', 'Two hours, one story', Icons.movie_rounded),
  binge('binge', 'A binge', 'Clear the night', Icons.nights_stay_rounded),
  read(
    'read',
    'Something to read',
    'A book or a manga',
    Icons.menu_book_rounded,
  );

  const NightLength(this.id, this.label, this.hint, this.icon);
  final String id;
  final String label;
  final String hint;
  final IconData icon;

  static NightLength fromId(String? id) => NightLength.values.firstWhere(
    (n) => n.id == id,
    orElse: () => NightLength.movie,
  );
}

/// "How's your night?" then "How long have you got?" — one question per screen.
class CheckInFlow extends StatefulWidget {
  const CheckInFlow({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, _, _) => const CheckInFlow(),
      transitionsBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ),
  );

  @override
  State<CheckInFlow> createState() => _CheckInFlowState();
}

class _CheckInFlowState extends State<CheckInFlow> {
  Mood? _mood;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 400),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0.08, 0),
              end: Offset.zero,
            ).animate(a),
            child: child,
          ),
        ),
        child: _mood == null
            ? _MoodStep(
                key: const ValueKey('mood'),
                onPick: (m) => setState(() => _mood = m),
              )
            : _LengthStep(
                key: const ValueKey('length'),
                mood: _mood!,
                onBack: () => setState(() => _mood = null),
                onPick: (n) async {
                  final s = AppScope.read(context);
                  await s.checkIn(_mood!, n.id);
                  if (!context.mounted) return;
                  Navigator.of(context).pushReplacement(
                    PageRouteBuilder<void>(
                      transitionDuration: const Duration(milliseconds: 600),
                      pageBuilder: (_, _, _) => const RevealScreen(),
                      transitionsBuilder: (_, a, _, child) =>
                          FadeTransition(opacity: a, child: child),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _MoodStep extends StatelessWidget {
  const _MoodStep({super.key, required this.onPick});
  final ValueChanged<Mood> onPick;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final moods = AppScope.of(context).catalog.activeMoods;
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
              child: Row(children: [const CloseButton(), const Spacer()]),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TONIGHT',
                    style: t.labelSmall?.copyWith(color: Palette.blood),
                  ),
                  const SizedBox(height: 10),
                  Text("How's your night?", style: t.displaySmall),
                  const SizedBox(height: 8),
                  Text(
                    'Pick the one that feels right.',
                    style: t.bodyLarge?.copyWith(color: Palette.muted),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            sliver: SliverList.separated(
              itemCount: moods.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _MoodCard(
                moods[i],
                onTap: () {
                  HapticFeedback.selectionClick();
                  onPick(moods[i]);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoodCard extends StatelessWidget {
  const _MoodCard(this.mood, {required this.onTap});
  final Mood mood;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (line, c1, c2) = moodFeel[mood]!;
    return Semantics(
      button: true,
      label: '${mood.label}. $line',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            height: 92,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                colors: [c1, c2],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                const SizedBox(width: 20),
                Text(mood.emoji, style: const TextStyle(fontSize: 34)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mood.label,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        line,
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Palette.faint),
                const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LengthStep extends StatelessWidget {
  const _LengthStep({
    super.key,
    required this.mood,
    required this.onPick,
    required this.onBack,
  });
  final Mood mood;
  final ValueChanged<NightLength> onPick;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final (_, c1, _) = moodFeel[mood]!;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -1.1),
          radius: 1.3,
          colors: [c1, Palette.bg],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: 'Back',
              ),
              const SizedBox(height: 8),
              Text(
                '${mood.emoji}  ${mood.label.toUpperCase()}',
                style: t.labelSmall?.copyWith(color: Palette.blood),
              ),
              const SizedBox(height: 10),
              Text('How long have you got?', style: t.displaySmall),
              const SizedBox(height: 28),
              for (final n in NightLength.values) ...[
                Semantics(
                  button: true,
                  label: '${n.label}, ${n.hint}',
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onPick(n);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: Palette.surface.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: Palette.line),
                      ),
                      child: Row(
                        children: [
                          Icon(n.icon, color: Palette.text),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  n.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  n.hint,
                                  style: const TextStyle(
                                    color: Palette.muted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: Palette.faint,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

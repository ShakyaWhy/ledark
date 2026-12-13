import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';

/// Country + services, moods, then comfort limits. About 90 seconds.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final _pages = PageController();
  int _step = 0;
  static const _steps = 3;

  void _next() {
    if (_step == _steps - 1) {
      AppScope.read(context).finishOnboarding();
      return;
    }
    setState(() => _step++);
    _pages.animateToPage(
      _step,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _back() {
    if (_step == 0) return;
    setState(() => _step--);
    _pages.animateToPage(
      _step,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final canGo = switch (_step) {
      1 => s.moods.isNotEmpty,
      _ => true,
    };
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _step == 0 ? null : _back,
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Back',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      children: [
                        for (var i = 0; i < _steps; i++)
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              height: 4,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: i <= _step
                                    ? Palette.blood
                                    : Palette.raised,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                physics: const NeverScrollableScrollPhysics(),
                children: const [_CountryStep(), _MoodStep(), _ComfortStep()],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: FilledButton(
                onPressed: canGo ? _next : null,
                child: Text(
                  _step == _steps - 1 ? 'Show me tonight’s picks' : 'Continue',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader(this.kicker, this.title, this.body);
  final String kicker;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            kicker.toUpperCase(),
            style: t.labelSmall?.copyWith(color: Palette.blood),
          ),
          const SizedBox(height: 10),
          Text(title, style: t.headlineMedium),
          const SizedBox(height: 8),
          Text(
            body,
            style: t.bodyMedium?.copyWith(color: Palette.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _CountryStep extends StatelessWidget {
  const _CountryStep();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 12),
      children: [
        const _StepHeader(
          'Step 1 of 3',
          'Where are you watching from?',
          'We show where to get each title in your country, and hide what isn’t there.',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.15,
            children: [
              for (final c in Country.values)
                _CountryCard(
                  c,
                  selected: s.country == c,
                  onTap: () => s.setCountry(c, applyStrictDefault: true),
                ),
            ],
          ),
        ),
        if (s.country.strict)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.shield_outlined,
                  size: 18,
                  color: Palette.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'In ${s.country.label}, the most intense titles start hidden. You can change this in Settings.',
                    style: const TextStyle(color: Palette.muted, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        const SectionLabel('Your services (optional)'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final svc in allServices)
                FilterChip(
                  label: Text(svc),
                  selected: s.services.contains(svc),
                  onSelected: (_) => s.toggleService(svc),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CountryCard extends StatelessWidget {
  const _CountryCard(this.c, {required this.selected, required this.onTap});
  final Country c;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: c.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: selected
                ? Palette.blood.withValues(alpha: 0.14)
                : Palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? Palette.blood : Palette.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(c.flag, style: const TextStyle(fontSize: 28)),
              const SizedBox(height: 6),
              Text(
                c.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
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

class _MoodStep extends StatelessWidget {
  const _MoodStep();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListView(
      children: [
        _StepHeader(
          'Step 2 of 3',
          'What are you in the mood for?',
          'Pick up to three. Moods, not genres: we match across all four worlds. (${s.moods.length}/3)',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 10,
            runSpacing: 12,
            children: [
              for (final m in s.catalog.activeMoods)
                MoodChip(
                  m,
                  selected: s.moods.contains(m),
                  onTap: () => s.toggleMood(m),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ComfortStep extends StatelessWidget {
  const _ComfortStep();

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: const [
        _StepHeader(
          'Step 3 of 3',
          'How far do you want to go?',
          'Set your limits. Anything rated above them stays out of your picks. 10 means no limit.',
        ),
        ComfortSliders(),
      ],
    );
  }
}

/// Shared by onboarding and settings.
class ComfortSliders extends StatelessWidget {
  const ComfortSliders({super.key});

  static const _hints = {
    Bar.violence: 'Fights, shootings, war',
    Bar.gore: 'Blood, injury, body horror',
    Bar.sex: 'Sex scenes and explicit content',
  };

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Column(
      children: [
        for (final b in AppState.comfortBars)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            b.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            _hints[b]!,
                            style: const TextStyle(
                              color: Palette.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      s.comfort[b] == 10 ? 'No limit' : 'Up to ${s.comfort[b]}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Palette.level(s.comfort[b]!),
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: s.comfort[b]!.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  label: '${s.comfort[b]}',
                  onChanged: (v) => s.setComfort(b, v.round()),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

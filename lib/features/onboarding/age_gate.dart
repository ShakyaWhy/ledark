import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';

class AgeGate extends StatefulWidget {
  const AgeGate({super.key});

  @override
  State<AgeGate> createState() => _AgeGateState();
}

class _AgeGateState extends State<AgeGate> {
  DateTime? _dob;

  Future<void> _pick() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 25, now.month, 1),
      firstDate: DateTime(now.year - 110),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Your date of birth',
    );
    if (d != null) setState(() => _dob = d);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final dob = _dob;
    final invited = AppScope.of(context).invite != null;
    return Scaffold(
      body: Stack(
        children: [
          const _Glow(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Wordmark(size: 30),
                  const Spacer(flex: 2),
                  Container(
                    width: 88,
                    height: 88,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Palette.blood, width: 3),
                    ),
                    child: const Text(
                      '18+',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    invited
                        ? 'You’re invited to a dark night.'
                        : 'What to watch, read and play tonight.',
                    style: t.displaySmall,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    invited
                        ? 'Confirm your age, then join and start swiping. For grown-ups only.'
                        : 'One mood. Four worlds. TV, manga, books and games with dark, bold and intense themes. '
                              'For grown-ups only.',
                    style: t.bodyLarge?.copyWith(
                      color: Palette.muted,
                      height: 1.45,
                    ),
                  ),
                  const Spacer(flex: 3),
                  OutlinedButton.icon(
                    onPressed: _pick,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                    ),
                    icon: const Icon(Icons.cake_outlined, size: 20),
                    label: Text(
                      dob == null
                          ? 'Enter your date of birth'
                          : '${dob.day.toString().padLeft(2, '0')} / ${dob.month.toString().padLeft(2, '0')} / ${dob.year}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: dob == null
                        ? null
                        : () => AppScope.read(context).submitBirthDate(dob),
                    child: const Text('I am 18 or older — enter'),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Text(
                      'We keep only the yes/no result on this phone, never your birth date.',
                      textAlign: TextAlign.center,
                      style: t.bodySmall?.copyWith(color: Palette.faint),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Wordmark(size: 30),
              const SizedBox(height: 32),
              Text('LeDark is for adults only.', style: t.headlineMedium),
              const SizedBox(height: 12),
              Text(
                'Everything here is picked for mature audiences, so we can’t let you in. '
                'Come back when you’re 18.',
                style: t.bodyLarge?.copyWith(
                  color: Palette.muted,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Soft red glow in the corner of full-screen pages.
class _Glow extends StatelessWidget {
  const _Glow();

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: -180,
      right: -160,
      child: IgnorePointer(
        child: Container(
          width: 460,
          height: 460,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [Color(0x55E5383B), Color(0x00E5383B)],
            ),
          ),
        ),
      ),
    );
  }
}

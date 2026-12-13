import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/models.dart';
import '../../core/theme.dart';
import '../../widgets/avoid_picker.dart';
import '../../widgets/bits.dart';
import '../onboarding/onboarding_flow.dart' show ComfortSliders;
import 'pin_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          const SectionLabel('Region'),
          _Group(
            children: [
              ListTile(
                leading: Text(
                  s.country.flag,
                  style: const TextStyle(fontSize: 22),
                ),
                title: const Text('Country'),
                subtitle: Text(s.country.label),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _pickCountry(context),
              ),
              const Divider(indent: 16),
              ListTile(
                leading: const Icon(Icons.subscriptions_outlined),
                title: const Text('Your services'),
                subtitle: Text(
                  s.services.isEmpty
                      ? 'None chosen'
                      : (s.services.toList()..sort()).join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _pickServices(context),
              ),
            ],
          ),
          const SectionLabel('Moods (up to 3)'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 10,
              children: [
                for (final m in s.catalog.activeMoods)
                  MoodChip(
                    m,
                    dense: true,
                    selected: s.moods.contains(m),
                    onTap: () => s.toggleMood(m),
                  ),
              ],
            ),
          ),
          const SectionLabel('Discovery'),
          _Group(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.notifications_none_rounded),
                title: const Text('Weekly gems reminder'),
                subtitle: const Text(
                  'Monday evening: the 4 new hidden gems for the week',
                ),
                value: s.weeklyReminder,
                onChanged: (v) async {
                  final ok = await s.setWeeklyReminder(v);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Notifications are off for LeDark in your phone settings.',
                        ),
                      ),
                    );
                  }
                },
              ),
              const Divider(indent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.diamond_outlined),
                title: const Text('Hidden gems first'),
                subtitle: const Text(
                  'Favour little-known, highly rated titles over the ones everyone has already seen',
                ),
                value: s.gemsFirst,
                onChanged: s.setGemsFirst,
              ),
            ],
          ),
          const SectionLabel('Relevance'),
          _Group(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.visibility_off_outlined),
                title: const Text("Hide what I've seen"),
                subtitle: const Text(
                  'Titles you marked Seen or Loved stay out of picks',
                ),
                value: s.hideSeen,
                onChanged: s.setHideSeen,
              ),
              const Divider(indent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.subscriptions_outlined),
                title: const Text('My services first'),
                subtitle: const Text(
                  'Rank what you can watch right now higher',
                ),
                value: s.servicesFirst,
                onChanged: s.setServicesFirst,
              ),
              const Divider(indent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.public_rounded),
                title: Text("Only what's on in ${s.country.label}"),
                subtitle: const Text(
                  'Hide TV & movies with nowhere to watch in your country',
                ),
                value: s.onlyAvailable,
                onChanged: s.setOnlyAvailable,
              ),
            ],
          ),
          const SectionLabel('Help the catalogue grow'),
          _Group(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.search_off_rounded),
                title: const Text('Share searches that find nothing'),
                subtitle: const Text(
                  'Only the words you typed, with no account or device ID, so we know what to add next',
                ),
                value: s.shareMisses,
                onChanged: s.setShareMisses,
              ),
            ],
          ),
          const SectionLabel('Comfort limits'),
          const ComfortSliders(),
          const SectionLabel('Dark, but not that'),
          const AvoidPicker(),
          const SectionLabel('Safety'),
          _Group(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.warning_amber_rounded),
                title: const Text('Trigger warnings'),
                subtitle: const Text('Show them on every title page'),
                value: s.triggersOn,
                onChanged: s.setTriggersOn,
              ),
              const Divider(indent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.visibility_off_outlined),
                title: const Text('Hide mature content'),
                subtitle: const Text(
                  'Hides anything rated 8 or more on any bar. For shared phones.',
                ),
                value: s.hideMature,
                onChanged: (v) async {
                  // Turning protection off needs the PIN, if there is one.
                  if (!v &&
                      s.pinEnabled &&
                      !await PinScreen.ask(context, PinMode.verify)) {
                    return;
                  }
                  await s.setHideMature(v);
                },
              ),
              const Divider(indent: 16),
              SwitchListTile(
                secondary: const Icon(Icons.lock_outline_rounded),
                title: const Text('PIN lock'),
                subtitle: const Text('Ask for a PIN when LeDark opens'),
                value: s.pinEnabled,
                onChanged: (v) async {
                  if (v) {
                    if (await PinScreen.ask(context, PinMode.create) &&
                        context.mounted) {
                      _toast(
                        context,
                        'PIN set. LeDark will ask for it when it opens.',
                      );
                    }
                  } else if (await PinScreen.ask(context, PinMode.verify)) {
                    await s.removePin();
                  }
                },
              ),
              if (s.pinEnabled) ...[
                const Divider(indent: 16),
                ListTile(
                  leading: const Icon(Icons.password_rounded),
                  title: const Text('Change PIN'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    if (!await PinScreen.ask(context, PinMode.verify) ||
                        !context.mounted) {
                      return;
                    }
                    if (await PinScreen.ask(context, PinMode.create) &&
                        context.mounted) {
                      _toast(context, 'PIN changed.');
                    }
                  },
                ),
              ],
            ],
          ),
          const SectionLabel('About'),
          _Group(
            children: [
              const ListTile(
                leading: Icon(Icons.privacy_tip_outlined),
                title: Text('Your data stays on this phone'),
                subtitle: Text(
                  'No account. Country, moods, limits, PIN (hashed), My List and your reactions are stored only on this device. '
                  'We never store your birth date. Two exceptions: searches that find nothing, if you allow it above, '
                  'and Dark Night for Two, which keeps the first name you type, your services and your swipes on our server for 24 hours.',
                ),
              ),
              const Divider(indent: 16),
              const ListTile(
                leading: Icon(Icons.link_rounded),
                title: Text('Link-out only'),
                subtitle: Text(
                  'LeDark points you to official services. It never hosts video, chapters or books.',
                ),
              ),
              const Divider(indent: 16),
              ListTile(
                leading: const Icon(
                  Icons.restart_alt_rounded,
                  color: Palette.blood,
                ),
                title: const Text(
                  'Reset LeDark',
                  style: TextStyle(color: Palette.blood),
                ),
                subtitle: const Text('Clear preferences, PIN and My List'),
                onTap: () => _reset(context),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Center(
              child: Text(
                'LeDark 1.0.0 · 18+',
                style: TextStyle(color: Palette.faint, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static void _toast(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _pickCountry(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    builder: (ctx) {
      final s = AppScope.of(ctx);
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in Country.values)
              ListTile(
                leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                title: Text(c.label),
                trailing: s.country == c
                    ? const Icon(Icons.check_rounded, color: Palette.blood)
                    : null,
                onTap: () {
                  s.setCountry(c);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      );
    },
  );

  Future<void> _pickServices(BuildContext context) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) {
          final s = AppScope.of(ctx);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your services',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'These show first, marked “You have it”.',
                    style: TextStyle(color: Palette.muted),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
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
                ],
              ),
            ),
          );
        },
      );

  Future<void> _reset(BuildContext context) async {
    final s = AppScope.read(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset LeDark?'),
        content: const Text(
          'This clears your preferences, PIN and My List on this phone. It can’t be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset', style: TextStyle(color: Palette.blood)),
          ),
        ],
      ),
    );
    if (yes != true) return;
    if (s.pinEnabled &&
        context.mounted &&
        !await PinScreen.ask(context, PinMode.verify)) {
      return;
    }
    if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    await s.reset();
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Palette.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

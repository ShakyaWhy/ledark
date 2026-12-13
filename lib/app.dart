import 'package:material_ui/material_ui.dart';

import 'core/app_state.dart';
import 'core/invite.dart';
import 'core/theme.dart';
import 'features/browse/browse_screen.dart';
import 'features/duo/duo_screen.dart';
import 'features/home/home_screen.dart';
import 'features/list/my_list_screen.dart';
import 'features/minds/minds_screen.dart';
import 'features/onboarding/age_gate.dart';
import 'features/onboarding/onboarding_flow.dart';
import 'features/search/search_screen.dart';
import 'features/settings/pin_screen.dart';

class LeDarkApp extends StatefulWidget {
  const LeDarkApp({super.key, required this.state});
  final AppState state;

  @override
  State<LeDarkApp> createState() => _LeDarkAppState();
}

class _LeDarkAppState extends State<LeDarkApp> {
  late final AppLifecycleListener _life;
  final _nav = GlobalKey<NavigatorState>();
  DateTime? _hiddenAt;
  bool _wasOnboarded = false;

  /// Coming back after this long asks for the PIN again.
  static const _relockAfter = Duration(seconds: 30);

  @override
  void initState() {
    super.initState();
    _wasOnboarded = widget.state.onboarded;
    widget.state.addListener(_onState);
    _watchInvites();
    _life = AppLifecycleListener(
      onHide: () => _hiddenAt = DateTime.now(),
      onShow: () {
        final at = _hiddenAt;
        if (at != null && DateTime.now().difference(at) > _relockAfter) {
          widget.state.lock();
        }
      },
    );
  }

  /// Someone's invite link opened the app, or led to installing it.
  Future<void> _watchInvites() async {
    final s = widget.state;
    final firstRun = !s.ageVerified && !s.onboarded;
    await Invite.listen((code) {
      // Back to the first page, where the gate shows the invite.
      _nav.currentState?.popUntil((r) => r.isFirst);
      s.setInvite(code);
    });
    if (!firstRun || s.invite != null) return;
    final code = await Invite.fromFirstRunClipboard();
    if (code != null && s.invite == null) await s.setInvite(code);
  }

  /// After a reset, drop any pages left on top of the gate.
  void _onState() {
    final now = widget.state.onboarded;
    if (_wasOnboarded && !now) _nav.currentState?.popUntil((r) => r.isFirst);
    _wasOnboarded = now;
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: MaterialApp(
        title: 'LeDark',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        darkTheme: buildTheme(),
        themeMode: ThemeMode.dark,
        navigatorKey: _nav,
        home: const _Gate(),
        // The PIN lock sits above every page, not just the first one.
        builder: (context, child) => Stack(
          children: [
            child!,
            if (AppScope.of(context).locked && AppScope.of(context).onboarded)
              // Its own navigator (for the "Forgot PIN?" dialog), cut off
              // from the app's HeroController: sharing it with the root
              // navigator broke every page push after unlocking.
              HeroControllerScope.none(
                child: Navigator(
                  onGenerateRoute: (_) => MaterialPageRoute<void>(
                    builder: (_) => const PinScreen.unlock(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Age check, then any invite, then onboarding, then PIN, then the app.
/// An invited newcomer goes straight to the night and sets up afterwards.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final Widget child;
    if (s.ageBlocked) {
      child = const BlockedScreen();
    } else if (!s.ageVerified) {
      child = const AgeGate();
    } else if (s.invite case final code?) {
      child = DuoInviteScreen(code, key: ValueKey(code));
    } else if (!s.onboarded) {
      child = const OnboardingFlow();
    } else {
      child = const Shell();
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: child,
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  static const _pages = [
    HomeScreen(),
    BrowseScreen(),
    MindsScreen(),
    SearchScreen(),
    MyListScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final listCount = AppScope.of(context).list.length;
    return Scaffold(
      body: IndexedStack(index: _tab, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        height: 68,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.nightlight_outlined),
            selectedIcon: Icon(Icons.nightlight_round),
            label: 'Tonight',
          ),
          const NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Discover',
          ),
          const NavigationDestination(
            icon: Icon(Icons.psychology_outlined),
            selectedIcon: Icon(Icons.psychology_rounded),
            label: 'Dark Minds',
            tooltip: 'Dark Minds at Work',
          ),
          const NavigationDestination(
            icon: Icon(Icons.search_rounded),
            label: 'Search',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: listCount > 0,
              label: Text('$listCount'),
              child: const Icon(Icons.bookmark_border_rounded),
            ),
            selectedIcon: const Icon(Icons.bookmark_rounded),
            label: 'My List',
          ),
        ],
      ),
    );
  }
}
